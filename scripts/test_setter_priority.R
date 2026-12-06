#!/usr/bin/env Rscript

# The site load runs before the outputs (2026-12-06).
#
# Shiny 1.14's browser refuses a whole flush ("Shiny server has sent a value for
# the output 'X', but the output is in an unexpected state of: 'invalidated'")
# when an observer at priority 0 sets a reactive value that an output reads
# beside the observer's own trigger, and the output was reported hidden in the
# same client message: the output ran first, the setter invalidated it again,
# and its first value still went out. On a phone that left Water Chemistry on
# the site just left. Here observeEvent(input$site, ...) calls load_site(),
# which sets rv$data, rv$siteCode, rv$pal and rv$env, and hillPlot, seasonPlot
# and trendPlot read those beside input$site. At priority 0 Shiny runs a plot or
# the load first by chance, so every observer that calls load_site() and whose
# trigger an output reads beside those values runs at a priority above 0.
# A static check over server.R; it fails on main 7bacf9d.
# Run from the repository root:
#   Rscript --vanilla scripts/test_setter_priority.R

args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", args[grepl("^--file=", args)])
root <- if (length(file_arg)) normalizePath(file.path(dirname(file_arg), "..")) else
  normalizePath(".")
setwd(root)

passed <- 0L
check <- function(ok, label) {
  if (!isTRUE(ok)) stop(sprintf("FAIL: %s", label), call. = FALSE)
  passed <<- passed + 1L
  cat(sprintf("PASS %02d: %s\n", passed, label))
}

dep <- function(e) paste(deparse(e, width.cutoff = 500L), collapse = " ")
head_name <- function(e) if (is.call(e) && is.name(e[[1]])) as.character(e[[1]]) else ""
find_calls <- function(e, pred) {
  out <- list()
  walk <- function(x) {
    if (!is.call(x)) return(invisible())
    if (pred(x)) out[[length(out) + 1L]] <<- x
    for (i in seq_along(x)[-1L]) if (!identical(x[[i]], quote(expr = ))) walk(x[[i]])
  }
  walk(e)
  out
}
calls_in <- function(exprs, pred) unlist(lapply(exprs, find_calls, pred), recursive = FALSE)
is_assign <- function(x) head_name(x) %in% c("<-", "=") && length(x) == 3L

srv <- parse("server.R", keep.source = FALSE)

# load_site() and the reactive values it sets
load_defs <- calls_in(srv, function(x) is_assign(x) && identical(x[[2]], as.name("load_site")) &&
  head_name(x[[3]]) == "function")
check(length(load_defs) == 1L, sprintf("server.R defines load_site() once (found %d)", length(load_defs)))
sets <- unique(vapply(find_calls(load_defs[[1]][[3]], function(x) is_assign(x) &&
  grepl("^rv\\$[A-Za-z0-9_.]+$", dep(x[[2]]))), function(x) dep(x[[2]]), character(1)))
check(all(c("rv$data", "rv$siteCode") %in% sets),
      sprintf("load_site() sets %s", paste(sort(sets), collapse = ", ")))

# The outputs that read a value load_site() sets, and the inputs each one reads.
outputs <- calls_in(srv, function(x) is_assign(x) && grepl("^output\\$", dep(x[[2]])))
output_name <- function(o) sub("^output\\$", "", dep(o[[2]]))
reads_set <- function(o) any(vapply(sets, function(s) grepl(s, dep(o[[3]]), fixed = TRUE), logical(1)))
readers <- Filter(reads_set, outputs)
input_reads <- function(e) unique(regmatches(dep(e), gregexpr("input\\$[A-Za-z0-9_.]+", dep(e)))[[1]])

# Every observer that calls load_site(), with its trigger and priority.
observers <- calls_in(srv, function(x) head_name(x) == "observeEvent")
observers <- lapply(observers, function(o) match.call(shiny::observeEvent, o))
loaders <- Filter(function(m) length(find_calls(m$handlerExpr, function(x) head_name(x) == "load_site")) > 0L,
                  observers)
check(length(loaders) >= 1L, sprintf("server.R has %d observers that call load_site()", length(loaders)))

site_loaders <- Filter(function(m) identical(dep(m$eventExpr), "input$site"), loaders)
check(length(site_loaders) == 1L,
      sprintf("server.R has one observeEvent(input$site, ...) that calls load_site() (found %d)", length(site_loaders)))
site_readers <- sort(vapply(Filter(function(o) "input$site" %in% input_reads(o[[3]]), readers), output_name,
                            character(1)))
check(length(site_readers) > 0L,
      sprintf("outputs read input$site beside a value load_site() sets: %s", paste(site_readers, collapse = ", ")))

priority_of <- function(m) if (is.null(m$priority)) 0 else if (is.numeric(m$priority)) m$priority else NA_real_
for (m in loaders) {
  trig <- input_reads(m$eventExpr)
  both <- sort(vapply(Filter(function(o) length(intersect(trig, input_reads(o[[3]]))) > 0L, readers),
                      output_name, character(1)))
  if (!length(both)) next
  p <- priority_of(m)
  check(length(p) == 1L && isTRUE(p > 0),
        sprintf("observeEvent(%s) calls load_site() before %s run (priority %s, needs above 0)",
                dep(m$eventExpr), paste(both, collapse = ", "),
                if (is.null(m$priority)) "0 by default" else dep(m$priority)))
}

cat(sprintf("\nAll %d setter-priority checks passed.\n", passed))
