#!/usr/bin/env Rscript
# Regression test for the boot skip and the deep-link / remembered-site restore
# (2026-10-18 audit item 17). shiny::testServer drives the real server function;
# the browser is simulated by setting inputs in the orders a client can deliver
# them (MockShinySession never applies updateSelectInput, so each test sets the
# cascade inputs itself, exactly as the browser would after the update).
#
#   Rscript --vanilla scripts/test_server_restore.R

Sys.setenv(GBT_LIVE = "0")
suppressMessages(suppressWarnings(source("global.R")))
server_fn <- source("server.R")$value
stopifnot(is.function(server_fn))

assert <- function(ok, msg) {
  if (!isTRUE(ok)) stop(msg, call. = FALSE)
}

# Count completed loads per site. load_site_env() is called only from load_site(),
# after the bundle has loaded, so wrapping it here (test only, never app code)
# counts real loads without touching the app.
loads <- character(0)
real_load_site_env <- load_site_env
assign("load_site_env", function(site, ...) {
  loads <<- c(loads, site)
  real_load_site_env(site, ...)
}, envir = globalenv())

run_case <- function(label, steps) {
  loads <<- character(0)
  out <- NULL
  suppressWarnings(suppressMessages(shiny::testServer(server_fn, {
    steps(session)
    out <<- list(site = rv$siteCode, loads = loads)
  })))
  cat(sprintf("  %-52s siteCode=%s loads=[%s]\n", label,
              if (is.null(out$site)) "NULL" else out$site, paste(out$loads, collapse = ",")))
  out
}

cat("Server boot / restore cases:\n")

# (i) boot cascade only: the national picker stays the front door.
r1 <- run_case("(i) boot cascade only", function(session) {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
})
assert(is.null(r1$site) && !length(r1$loads), "(i) the boot cascade alone must not load a site")

# (ii) restore arrives before the cascade, then the cascade lands on the restore.
r2 <- run_case("(ii) restore CPER before cascade", function(session) {
  session$setInputs(restore_site = "CPER")
  session$setInputs(stateSel = "CO")
  session$setInputs(site = "CPER")
})
assert(identical(r2$site, "CPER") && identical(r2$loads, "CPER"),
       "(ii) a restore that arrives first must load CPER once")

# (iii) the boot cascade lands first, then the restore moves the cascade.
r3 <- run_case("(iii) cascade SRER, then restore CPER", function(session) {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
  session$setInputs(restore_site = "CPER")
  session$setInputs(stateSel = "CO")
  session$setInputs(site = "CPER")
})
assert(identical(r3$site, "CPER") && identical(r3$loads, "CPER"),
       "(iii) a restore after the boot cascade must load CPER once")

# (iv) restore names the site the cascade already selected: no input change fires,
# so the restore observer must load it directly, once.
r4 <- run_case("(iv) cascade SRER, then restore SRER", function(session) {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
  session$setInputs(restore_site = "SRER")
})
assert(identical(r4$site, "SRER") && identical(r4$loads, "SRER"),
       "(iv) restoring the already-selected site must load it exactly once")

# (v) after the boot skip, the popup Explore on the selected site loads it.
r5 <- run_case("(v) boot cascade, then Explore SRER", function(session) {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
  session$setInputs(siteExplore = "SRER")
})
assert(identical(r5$site, "SRER") && identical(r5$loads, "SRER"),
       "(v) Explore on the already-selected site must load it exactly once")

# (vi) a comparison turns off (2026-12-06). "(no comparison)" has a value of its
# own, COMPARE_NONE (global.R), and compare_site() reads it, "" (Backspace) and
# anything that is not a bundled site as no comparison. Each leaves no compare
# data, so the Diversity and Seasonality charts draw the loaded site alone, and
# none of them is announced as a comparison. The compare picker's refills
# (MockShinySession does not apply them, so they are recorded here) keep
# "(no comparison)" first, start on it, keep a compared site across a site
# switch and drop it when the switch goes to that site. "../precomputed" names
# an .rds outside data/sites/ that load_site_bundle() would read.
none_value <- unname(COMPARE_NONE)
refills <- list(); toasts <- character(0)
assign("updateSelectInput", function(session, inputId, ...) {
  if (identical(inputId, "compareSite")) refills[[length(refills) + 1L]] <<- list(...)
  shiny::updateSelectInput(session, inputId, ...)
}, envir = globalenv())
assign("showNotification", function(ui, ...) {
  toasts <<- c(toasts, paste(as.character(ui), collapse = ""))
  invisible()
}, envir = globalenv())
toasts_now <- function() length(toasts)
cmp <- list()
suppressWarnings(suppressMessages(shiny::testServer(server_fn, {
  cmp$start <<- refills[[length(refills)]]
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
  session$setInputs(siteExplore = "SRER")
  t0 <- toasts_now()
  session$setInputs(compareSite = "HARV")
  cmp$on <<- identical(compareSel(), "HARV") && !is.null(compareData()) &&
    toasts_now() == t0 + 1L && grepl("Comparing SRER vs HARV", toasts[length(toasts)], fixed = TRUE)
  off <- function(v) {
    session$setInputs(compareSite = "HARV"); t1 <- toasts_now()
    session$setInputs(compareSite = v)
    is.null(compareSel()) && is.null(tryCatch(compareData(), error = function(e) "error")) &&
      toasts_now() == t1
  }
  cmp$none <<- off(none_value)
  cmp$empty <<- off("")
  cmp$unknown <<- off("ZZZZ")
  cmp$outside <<- off("../precomputed")
  session$setInputs(compareSite = "HARV")
  session$setInputs(stateSel = "NM")
  session$setInputs(site = "JORN")
  cmp$keep <<- refills[[length(refills)]]
  session$setInputs(stateSel = "MA")
  session$setInputs(site = "HARV")
  cmp$drop <<- refills[[length(refills)]]
})))
rm("updateSelectInput", "showNotification", envir = globalenv())
first_is_none <- function(r) {
  ch <- r$choices
  length(ch) > 1L && identical(unname(ch[1]), none_value) && identical(names(ch)[1], names(COMPARE_NONE))
}
cmp$refill <- first_is_none(cmp$start) && identical(cmp$start$selected, none_value) &&
  first_is_none(cmp$keep) && identical(cmp$keep$selected, "HARV") && !("JORN" %in% cmp$keep$choices) &&
  first_is_none(cmp$drop) && identical(cmp$drop$selected, none_value) && !("HARV" %in% cmp$drop$choices)
yn <- function(x) if (isTRUE(x)) "yes" else "no"
cat(sprintf("  %-52s %s\n", "(vi) compare HARV, then turn it off",
            sprintf("on %s; off by \"%s\" %s, by \"\" %s, unknown %s, outside %s; refills %s",
                    yn(cmp$on), none_value, yn(cmp$none), yn(cmp$empty), yn(cmp$unknown),
                    yn(cmp$outside), yn(cmp$refill))))
assert(isTRUE(cmp$on) && isTRUE(cmp$none) && isTRUE(cmp$empty) && isTRUE(cmp$unknown) &&
         isTRUE(cmp$outside) && isTRUE(cmp$refill),
       paste("(vi) compare on HARV loads its data and says so; \"(no comparison)\", \"\", an unknown site",
             "and a path outside data/sites/ each leave no compare data and no toast; the refills keep",
             "\"(no comparison)\" first, start on it, keep HARV across a switch to JORN and drop it on a switch to HARV"))

# (vii) the "(no comparison)" entry (2026-12-06). On main 0b3f55c the select was
# built by selectInput() with choices = NULL, marked nonempty, and selectize did
# not list the entry; PR #40 listed it with allowEmptyOption and the value "".
# Measured on 945de93 at 1440 and 390 px, Shiny's selectize-plugin-a11y.js gave
# that entry no role or id when the list opened from an unfocused field (0 of 6)
# and never pointed aria-activedescendant or its live region at it (0 of 18),
# because it skips an option whose data-value is "". So the entry has a value of
# its own. This takes COMPARE_NONE and compare_site() from global.R, renders the
# control from ui.R's own call, and reads server.R's refills and every read of
# input$compareSite:
#   constant    one definition of each, one non-empty value labelled "(no comparison)"
#   no literal  neither the value nor the label is written again in ui.R or server.R
#   build       selectizeInput(), not marked nonempty, no allowEmptyOption, the
#               placeholder is the label, the entry is the first option, selected
#   refill      .siteChoices() puts COMPARE_NONE first; every refill uses it and
#               selects COMPARE_NONE or a value compare_site() checked
#   readers     every input$compareSite in server.R is inside compare_site(), and
#               compare_site() returns NULL for the value, "", NULL, NA, two
#               values, an unknown site and the excluded site
# The browser measurement is in docs/BUILD-TEST-HANDOFF.md (2026-12-06).
str_lits <- function(e) {
  if (is.character(e)) return(e)
  if (!is.call(e)) return(character(0))
  out <- if (!is.null(names(e))) names(e)[nzchar(names(e))] else character(0)
  for (i in seq_along(e)) if (!identical(e[[i]], quote(expr = ))) out <- c(out, str_lits(e[[i]]))
  out
}
calls_where <- function(e, pred) {
  if (!is.call(e)) return(list())
  out <- if (isTRUE(tryCatch(pred(e), error = function(err) FALSE))) list(e) else list()
  for (i in seq_along(e)) if (!identical(e[[i]], quote(expr = ))) out <- c(out, calls_where(e[[i]], pred))
  out
}
fn_of <- function(e) if (is.call(e) && is.name(e[[1]])) as.character(e[[1]]) else ""
attempt <- function(expr) tryCatch(isTRUE(expr), error = function(e) FALSE)
global_exprs <- as.list(parse("global.R", keep.source = FALSE))
ui_exprs <- as.list(parse("ui.R", keep.source = FALSE))
server_exprs <- as.list(parse("server.R", keep.source = FALSE))
cmp_defs <- Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) &&
                     as.character(e[[2]]) %in% c("COMPARE_NONE", "compare_site"), global_exprs)
cmp_env <- new.env(parent = globalenv())
for (e in cmp_defs) try(eval(e, cmp_env), silent = TRUE)
none <- cmp_env$COMPARE_NONE
const_ok <- length(cmp_defs) == 2L &&
  setequal(vapply(cmp_defs, function(e) as.character(e[[2]]), ""), c("COMPARE_NONE", "compare_site")) &&
  is.character(none) && length(none) == 1L && identical(names(none), "(no comparison)") &&
  !is.na(none) && nzchar(none) && !(unname(none) %in% available_sites())
literal_ok <- const_ok &&
  all(vapply(list(ui_exprs, server_exprs), function(x) {
    "COMPARE_NONE" %in% unlist(lapply(x, all.names)) &&
      !any(c(unname(none), names(none)) %in% unlist(lapply(x, str_lits)))
  }, logical(1)))
compare_ui <- unlist(lapply(ui_exprs, calls_where, function(e) {
  length(e) >= 2L && identical(e[[2]], "compareSite")
}), recursive = FALSE)
compare_html <- if (const_ok && length(compare_ui) == 1L)
  tryCatch(paste(as.character(eval(compare_ui[[1]], cmp_env)), collapse = ""), error = function(e) "") else ""
compare_cfg <- regmatches(compare_html, regexpr('<script type="application/json" data-for="compareSite"[^>]*>[^<]*</script>',
                                                compare_html))
compare_opts <- if (length(compare_cfg) == 1L)
  jsonlite::fromJSON(sub("^<script[^>]*>(.*)</script>$", "\\1", compare_cfg)) else list()
compare_first <- regmatches(compare_html, regexpr("<option[^>]*>[^<]*</option>", compare_html))
build_ok <- const_ok && length(compare_ui) == 1L && identical(fn_of(compare_ui[[1]]), "selectizeInput") &&
  length(compare_cfg) == 1L && !grepl("data-nonempty", compare_html, fixed = TRUE) &&
  is.null(compare_opts$allowEmptyOption) && identical(compare_opts$placeholder, names(none)) &&
  identical(compare_first, sprintf('<option value="%s" selected>%s</option>',
                                   htmltools::htmlEscape(unname(none), attribute = TRUE),
                                   htmltools::htmlEscape(names(none))))
choices_def <- unlist(lapply(server_exprs, calls_where, function(e) {
  identical(e[[1]], as.name("<-")) && identical(e[[2]], as.name(".siteChoices"))
}), recursive = FALSE)
refills_src <- unlist(lapply(server_exprs, calls_where, function(e) {
  fn_of(e) %in% c("updateSelectInput", "updateSelectizeInput") &&
    (identical(e$inputId, "compareSite") || (length(e) >= 3L && identical(e[[3]], "compareSite")))
}), recursive = FALSE)
keep_def <- unlist(lapply(server_exprs, calls_where, function(e) {
  identical(e[[1]], as.name("<-")) && identical(e[[2]], as.name("keep"))
}), recursive = FALSE)
selected_ok <- function(sel) {
  if (is.null(sel)) return(FALSE)
  if (identical(sel, as.name("keep")))
    return(length(keep_def) == 1L && all(c("compare_site", "COMPARE_NONE") %in% all.names(keep_def[[1]][[3]])) &&
             !("" %in% str_lits(keep_def[[1]][[3]])))
  "COMPARE_NONE" %in% all.names(sel) && !("" %in% str_lits(sel))
}
refill_ok <- const_ok && length(choices_def) == 1L && length(refills_src) >= 1L && attempt({
  fdef <- choices_def[[1]][[3]]; body_last <- body(eval(fdef))
  last <- if (is.call(body_last) && identical(body_last[[1]], as.name("{"))) body_last[[length(body_last)]] else body_last
  identical(fn_of(last), "c") && length(last) >= 3L && identical(last[[2]], as.name("COMPARE_NONE")) &&
    (is.null(names(last)) || !nzchar(names(last)[2])) &&
    all(vapply(refills_src, function(r) {
      is.call(r$choices) && identical(fn_of(r$choices), ".siteChoices") && is.null(r$options) &&
        !isTRUE(r$server) && selected_ok(r$selected)
    }, logical(1)))
})
compare_reads <- function(e, parent = "") {
  if (!is.call(e)) return(NULL)
  if ((identical(e[[1]], as.name("$")) || identical(e[[1]], as.name("[["))) &&
      identical(e[[2]], as.name("input")) &&
      (identical(e[[3]], as.name("compareSite")) || identical(e[[3]], "compareSite"))) return(parent)
  out <- NULL
  for (i in seq_along(e)[-1L]) {
    if (!identical(e[[i]], quote(expr = ))) out <- c(out, compare_reads(e[[i]], fn_of(e)))
  }
  out
}
reads <- unlist(lapply(server_exprs, compare_reads))
f <- cmp_env$compare_site
sites <- available_sites()
readers_ok <- const_ok && length(reads) >= 1L && all(reads == "compare_site") && is.function(f) &&
  attempt(is.null(f("")) && is.null(f(unname(none))) && is.null(f(none)) && is.null(f(NULL)) &&
            is.null(f(NA_character_)) && is.null(f(c("HARV", "SRER"))) && is.null(f("ZZZZ")) &&
            is.null(f("../precomputed")) && identical(f("HARV"), "HARV") &&
            is.null(f("SRER", setdiff(sites, "SRER"))) && identical(f("HARV", setdiff(sites, "SRER")), "HARV"))
cat(sprintf("  %-52s %s\n", "(vii) the \"(no comparison)\" entry",
            sprintf("value %s, settings %s [constant %s, no literal %s, build %s, refill %s, readers %s]",
                    if (const_ok) sprintf('"%s"', unname(none)) else "missing",
                    if (length(compare_cfg)) sub("^<script[^>]*>(.*)</script>$", "\\1", compare_cfg) else "none",
                    yn(const_ok), yn(literal_ok), yn(build_ok), yn(refill_ok), yn(readers_ok))))
assert(const_ok && literal_ok && build_ok && refill_ok && readers_ok,
       paste("(vii) \"(no comparison)\" has one value, COMPARE_NONE in global.R; ui.R builds it first with",
             "selectizeInput() and the placeholder, server.R's refills keep it first, and every",
             "input$compareSite goes through compare_site()"))

# (viii) a date window with sampled traps and no ground beetle record (DSNY
# 2013-01-01 to 2013-12-31: 68 plot-bouts, 3,766 trap-nights, no carabid). On
# 945de93 output$heroStats was NULL there, so the band, "change site" and the
# report and data links were not on the page while the monthly chart said to
# widen the window "via change site". The band draws with its controls, and one
# line in place of the tiles says what the window holds.
hero <- list()
suppressWarnings(suppressMessages(shiny::testServer(server_fn, {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")                  # the boot skip: no load
  session$setInputs(stateSel = "FL")
  session$setInputs(site = "DSNY")
  session$setInputs(dateRange = as.Date(c("2013-01-01", "2013-12-31")))
  session$setInputs(loadBtn = 1)
  hero$site <<- rv$siteCode
  hero$catch <<- sum(rv$data$record_type == "catch")
  hero$html <<- tryCatch(paste(as.character(output$heroStats$html), collapse = ""), error = function(e) "")
})))
hero_has <- function(x) grepl(x, hero$html %||% "", fixed = TRUE)
hero$controls <- all(vapply(c('id="changeSite"', 'id="reportPdf"', 'id="reportCsv"'), hero_has, logical(1)))
hero$line <- hero_has("This date window holds 68 sampled trap bouts (3,766 trap-nights) and no ground beetle record.")
cat(sprintf("  %-52s site %s, catch rows %s; band and controls %s, the line %s\n",
            "(viii) DSNY 2013, a window with no beetle", hero$site %||% "NULL", hero$catch %||% "NA",
            yn(hero$controls), yn(hero$line)))
assert(identical(hero$site, "DSNY") && identical(hero$catch, 0L) && isTRUE(hero$controls) && isTRUE(hero$line),
       "(viii) DSNY 2013: the band draws with change site, the PDF and the data links, and says the window holds 68 sampled trap bouts and no beetle")

# (ix) a listed species with no rate (DSNY 2013-08-01 to 2014-12-31). The one
# Stenocrepis mexicana in that window came from a plot-bout whose traps stayed
# open 28 days (DSNY_009, 2014-08-06), so its catch and trap-nights are left
# out of every rate and community_table() gives it NA, as the search index does
# for 8 species-sites over the full record. Its bar printed "NA /100TN" and its
# hover "NA per 100 trap-nights" on 945de93. They say "no rate" (rate_text() in
# R/helpers.R); 0 would read as a measured rate.
bar <- list()
suppressWarnings(suppressMessages(shiny::testServer(server_fn, {
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")                  # the boot skip: no load
  session$setInputs(stateSel = "FL")
  session$setInputs(site = "DSNY")
  session$setInputs(dateRange = as.Date(c("2013-08-01", "2014-12-31")))
  session$setInputs(loadBtn = 1)
  w <- tryCatch(jsonlite::fromJSON(output$commBar, simplifyVector = FALSE), error = function(e) NULL)
  t1 <- if (is.null(w)) NULL else Filter(function(t) identical(t$type, "bar"), w$x$data)[[1]]
  bar$names <<- unlist(t1$customdata); bar$text <<- unlist(t1$text); bar$hover <<- unlist(t1$hovertemplate)
  bar$cards <<- tryCatch(paste(as.character(output$meetBeetles$html), collapse = ""), error = function(e) "")
})))
i_sm <- match("Stenocrepis mexicana", bar$names)
bar$ok <- !is.na(i_sm) && identical(bar$text[i_sm], "no rate") &&
  grepl("<br>no rate: its catch here is left out of every rate<br>", bar$hover[i_sm], fixed = TRUE) &&
  !any(grepl("NA", bar$text, fixed = TRUE)) && !any(grepl("NA per", bar$hover, fixed = TRUE)) &&
  !grepl("NA per", bar$cards, fixed = TRUE) && sum(bar$text == "no rate") == 1L
cat(sprintf("  %-52s Stenocrepis mexicana's label %s; %d bars, %d say no rate\n",
            "(ix) DSNY 2013-08 to 2014-12, a species with no rate",
            if (is.na(i_sm)) "missing" else sprintf('"%s"', bar$text[i_sm]), length(bar$text), sum(bar$text == "no rate")))
assert(isTRUE(bar$ok),
       "(ix) DSNY 2013-08 to 2014-12: Stenocrepis mexicana's bar and hover say no rate, and no bar, hover or card prints NA")

# (x) the "All sites" entry of the Biogeography range picker (2026-12-09). On
# dc4c7bd the picker was built by selectInput() with choices = NULL and filled
# with c("All sites" = "", ...). Measured at 1440 px (mouse) and 390 px (taps),
# selectize left the entry out of its list (0 of 18 opens) and Shiny's
# selectize-plugin-a11y.js never named it, so once a species was picked no pick
# and no ArrowUp and Enter could map every site again, Backspace put the species
# back on blur, and the map kept the species' range until a reload. The entry
# has a value of its own, RANGE_ALL (global.R), and range_species() reads it,
# "" (Backspace) and anything that is not a mapped species as all sites: every
# site, one dot size, and the gold ring follows a site load. With a species
# picked a site load adds no ring (the range map has none). MockShinySession
# applies neither updateSelectInput nor leafletProxy, so the fill and the ring
# calls are recorded here.
range_value <- if (exists("RANGE_ALL")) unname(RANGE_ALL) else "(all)"
sp_test <- "Harpalus pensylvanicus"
n_sites <- sum(!is.na(SITE_INDEX$lat))
fills <- list(); rings <- 0L
assign("updateSelectInput", function(session, inputId, ...) {
  if (identical(inputId, "rangeSpecies")) fills[[length(fills) + 1L]] <<- list(...)
  shiny::updateSelectInput(session, inputId, ...)
}, envir = globalenv())
assign("leafletProxy", function(mapId, ...) {
  if (identical(mapId, "map")) rings <<- rings + 1L
  leaflet::leafletProxy(mapId, ...)
}, envir = globalenv())
# The filled circle markers output$map draws (the ring is not filled): how many
# and how many dot sizes.
dots <- function(json) {
  w <- tryCatch(jsonlite::fromJSON(json, simplifyVector = FALSE), error = function(e) NULL)
  cm <- Filter(function(k) identical(k$method, "addCircleMarkers") && !identical(k$args[[6]]$fill, FALSE),
               if (is.null(w)) list() else w$x$calls)
  list(n = sum(vapply(cm, function(k) length(unlist(k$args[[1]])), 1L)),
       sizes = length(unique(unlist(lapply(cm, function(k) k$args[[3]])))))
}
rg <- list()
suppressWarnings(suppressMessages(shiny::testServer(server_fn, {
  rg$fill <<- if (length(fills)) fills[[length(fills)]] else NULL
  session$setInputs(stateSel = "AZ")
  session$setInputs(site = "SRER")
  session$setInputs(siteExplore = "SRER")
  rg$start <<- dots(output$map)
  session$setInputs(rangeSpecies = range_value); rg$entry <<- dots(output$map)
  back <- function(v) {
    session$setInputs(rangeSpecies = sp_test); on <- dots(output$map)
    session$setInputs(rangeSpecies = v)
    list(on = on, off = dots(output$map))
  }
  rg$value <<- back(range_value); rg$empty <<- back(""); rg$unknown <<- back("Not a beetle")
  session$setInputs(rangeSpecies = sp_test); r0 <- rings
  session$setInputs(stateSel = "NM")
  session$setInputs(site = "JORN")
  rg$ring_species <<- rings - r0
  session$setInputs(rangeSpecies = range_value); r1 <- rings
  session$setInputs(stateSel = "MA")
  session$setInputs(site = "HARV")
  rg$ring_all <<- rings - r1; rg$site <<- rv$siteCode
})))
rm("updateSelectInput", "leafletProxy", envir = globalenv())
all_sites <- function(d) is.list(d) && identical(d$n, n_sites) && identical(d$sizes, 1L)
one_range <- function(d) is.list(d) && d$n > 0L && d$n < n_sites && d$sizes > 1L
rg$map <- all_sites(rg$start) && all_sites(rg$entry) &&
  all(vapply(rg[c("value", "empty", "unknown")], function(b) one_range(b$on) && all_sites(b$off), logical(1)))
rg$ring <- identical(rg$ring_species, 0L) && identical(rg$ring_all, 1L) && identical(rg$site, "HARV")
# The static half, in case (vii)'s style:
#   constant    one definition of each, one non-empty value labelled "All sites"
#               that is no species' name
#   no literal  neither the value nor the label is written again in ui.R or server.R
#   build       selectizeInput(), not marked nonempty, no allowEmptyOption, the
#               placeholder is the label, the entry is the first option, selected
#   refill      every update of rangeSpecies puts RANGE_ALL first and selects it,
#               and the list stays on the client (no server = TRUE), as on dc4c7bd
#   readers     every input$rangeSpecies in server.R is inside range_species(),
#               which returns NULL for the value, "", NULL, NA, two values and an
#               unknown species, and the species otherwise
rng_defs <- Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) &&
                     as.character(e[[2]]) %in% c("RANGE_ALL", "range_species"), global_exprs)
rng_env <- new.env(parent = globalenv())
for (e in rng_defs) try(eval(e, rng_env), silent = TRUE)
all_entry <- rng_env$RANGE_ALL
species_names <- unique(SPECIES_SITES$scientificName)
rconst_ok <- length(rng_defs) == 2L &&
  setequal(vapply(rng_defs, function(e) as.character(e[[2]]), ""), c("RANGE_ALL", "range_species")) &&
  is.character(all_entry) && length(all_entry) == 1L && identical(names(all_entry), "All sites") &&
  !is.na(all_entry) && nzchar(all_entry) && !(unname(all_entry) %in% species_names)
rliteral_ok <- rconst_ok &&
  all(vapply(list(ui_exprs, server_exprs), function(x) {
    "RANGE_ALL" %in% unlist(lapply(x, all.names)) &&
      !any(c(unname(all_entry), names(all_entry)) %in% unlist(lapply(x, str_lits)))
  }, logical(1)))
range_ui <- unlist(lapply(ui_exprs, calls_where, function(e) {
  length(e) >= 2L && identical(e[[2]], "rangeSpecies")
}), recursive = FALSE)
range_html <- if (rconst_ok && length(range_ui) == 1L)
  tryCatch(paste(as.character(eval(range_ui[[1]], rng_env)), collapse = ""), error = function(e) "") else ""
range_cfg <- regmatches(range_html, regexpr('<script type="application/json" data-for="rangeSpecies"[^>]*>[^<]*</script>',
                                            range_html))
range_opts <- if (length(range_cfg) == 1L)
  jsonlite::fromJSON(sub("^<script[^>]*>(.*)</script>$", "\\1", range_cfg)) else list()
range_first <- regmatches(range_html, regexpr("<option[^>]*>[^<]*</option>", range_html))
rbuild_ok <- rconst_ok && length(range_ui) == 1L && identical(fn_of(range_ui[[1]]), "selectizeInput") &&
  length(range_cfg) == 1L && !grepl("data-nonempty", range_html, fixed = TRUE) &&
  is.null(range_opts$allowEmptyOption) && identical(range_opts$placeholder, names(all_entry)) &&
  identical(range_first, sprintf('<option value="%s" selected>%s</option>',
                                 htmltools::htmlEscape(unname(all_entry), attribute = TRUE),
                                 htmltools::htmlEscape(names(all_entry))))
range_fills <- unlist(lapply(server_exprs, calls_where, function(e) {
  fn_of(e) %in% c("updateSelectInput", "updateSelectizeInput") &&
    (identical(e$inputId, "rangeSpecies") || (length(e) >= 3L && identical(e[[3]], "rangeSpecies")))
}), recursive = FALSE)
rrefill_ok <- rconst_ok && length(range_fills) >= 1L &&
  all(vapply(range_fills, function(r) attempt({
    ch <- r$choices
    is.call(ch) && identical(fn_of(ch), "c") && length(ch) >= 3L && identical(ch[[2]], as.name("RANGE_ALL")) &&
      (is.null(names(ch)) || !nzchar(names(ch)[2])) && !is.null(r$selected) &&
      "RANGE_ALL" %in% all.names(r$selected) && !("" %in% str_lits(r$selected)) &&
      is.null(r$options) && !isTRUE(r$server)
  }), logical(1))) &&
  attempt(identical(unname(rg$fill$choices[1]), unname(all_entry)) &&
            identical(names(rg$fill$choices)[1], names(all_entry)) &&
            identical(unname(rg$fill$selected), unname(all_entry)) &&
            length(rg$fill$choices) == length(species_names) + 1L)
range_reads <- function(e, parent = "") {
  if (!is.call(e)) return(NULL)
  if ((identical(e[[1]], as.name("$")) || identical(e[[1]], as.name("[["))) &&
      identical(e[[2]], as.name("input")) &&
      (identical(e[[3]], as.name("rangeSpecies")) || identical(e[[3]], "rangeSpecies"))) return(parent)
  out <- NULL
  for (i in seq_along(e)[-1L]) {
    if (!identical(e[[i]], quote(expr = ))) out <- c(out, range_reads(e[[i]], fn_of(e)))
  }
  out
}
rreads <- unlist(lapply(server_exprs, range_reads))
g <- rng_env$range_species
sp_known <- species_names[1]
rreaders_ok <- rconst_ok && length(rreads) >= 1L && all(rreads == "range_species") && is.function(g) &&
  attempt(is.null(g("")) && is.null(g(unname(all_entry))) && is.null(g(all_entry)) && is.null(g(NULL)) &&
            is.null(g(NA_character_)) && is.null(g(c(sp_known, sp_known))) && is.null(g("Not a beetle")) &&
            identical(g(sp_known), sp_known))
cat(sprintf("  %-52s %s\n", "(x) the range picker's \"All sites\" entry",
            sprintf("value %s; map %s, ring %s [constant %s, no literal %s, build %s, refill %s, readers %s]",
                    if (rconst_ok) sprintf('"%s"', unname(all_entry)) else "missing", yn(rg$map), yn(rg$ring),
                    yn(rconst_ok), yn(rliteral_ok), yn(rbuild_ok), yn(rrefill_ok), yn(rreaders_ok))))
assert(isTRUE(rg$map) && isTRUE(rg$ring) && rconst_ok && rliteral_ok && rbuild_ok && rrefill_ok && rreaders_ok,
       paste("(x) \"All sites\" has one value, RANGE_ALL in global.R; ui.R builds it first with selectizeInput()",
             "and the placeholder, server.R fills the list with it first and selected, every input$rangeSpecies",
             "goes through range_species(), and its value, \"\" and an unknown species each map every site with",
             "one dot size and the ring"))

cat("OK: Ground Beetle boot skip and restore contracts passed.\n")
