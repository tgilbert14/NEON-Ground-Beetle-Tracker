# The committed derived indexes must be what the committed site bundles
# produce. Rebuild them in a scratch copy of the repo and compare content, not
# bytes: data frames with columns and rows sorted, then all.equal. A bundle or
# builder change without an index rebuild, or an index edited by hand, fails
# here. This replaces the old ci.yml step that rebuilt the indexes in place
# and required `git diff --exit-code -- data` to be empty.
src <- normalizePath(".")
work <- file.path(tempdir(), "index-drift")
unlink(work, recursive = TRUE)
dir.create(work)
keep <- setdiff(list.files(src, all.files = TRUE, no.. = TRUE), ".git")
stopifnot(all(file.copy(file.path(src, keep), work, recursive = TRUE)))

run <- function(script) {
  status <- system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", script),
                    stdout = FALSE, env = "GBT_LIVE=0")
  if (status != 0L) stop(sprintf("%s failed in the scratch copy", script), call. = FALSE)
}
old <- setwd(work)
run("scripts/precompute.R")
run("scripts/build_search_index.R")
run("scripts/build_annual_signals.R")
setwd(old)

canon <- function(x) {
  if (!is.data.frame(x)) return(x)
  x <- as.data.frame(x, stringsAsFactors = FALSE)
  x <- x[, sort(names(x)), drop = FALSE]
  if (nrow(x)) x <- x[do.call(order, unname(as.list(x))), , drop = FALSE]
  rownames(x) <- NULL
  x
}
bad <- 0L
for (f in c("data/precomputed.rds", "data/search_index.rds", "data/annual_signals.rds")) {
  if (!file.exists(file.path(src, f))) {
    bad <- bad + 1L
    cat(sprintf("::error title=Index missing::%s is not committed; run the script that builds it\n", f))
    next
  }
  committed <- readRDS(file.path(src, f))
  rebuilt <- readRDS(file.path(work, f))
  # A file that is one table (annual_signals.rds) is compared as one part.
  if (is.data.frame(committed)) {
    committed <- list(table = committed)
    rebuilt <- list(table = if (is.data.frame(rebuilt)) rebuilt else NULL)
  }
  parts <- union(names(committed), names(rebuilt))
  problems <- character()
  for (p in parts) {
    eq <- all.equal(canon(committed[[p]]), canon(rebuilt[[p]]), check.attributes = FALSE)
    if (!isTRUE(eq)) problems <- c(problems, sprintf("$%s: %s", p, paste(utils::head(eq, 3L), collapse = "; ")))
  }
  if (!length(problems)) {
    cat(sprintf("index ok: %s (%s)\n", f, paste(parts, collapse = ", ")))
  } else {
    bad <- bad + 1L
    cat(sprintf("::error title=Index drift::%s differs from a rebuild: %s\n", f,
                paste(utils::head(problems, 5L), collapse = " | ")))
  }
}
unlink(work, recursive = TRUE)
if (bad) stop(sprintf("%d committed index file(s) drifted from their bundles", bad), call. = FALSE)
