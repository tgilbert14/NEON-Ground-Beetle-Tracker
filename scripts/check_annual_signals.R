#!/usr/bin/env Rscript
# ===========================================================================
# check_annual_signals.R: is the committed Atlas feed what the committed
# bundles give? Suite feed contract neon-annual-signals-v1, item 8.
#
# ci/test.sh rebuilds the feed into a temporary file with
# scripts/build_annual_signals.R and runs
#
#   Rscript scripts/check_annual_signals.R <rebuilt.rds> [data/annual_signals.rds]
#
# The two are compared by content, not with one identical() on the whole
# object: R sums in long double on Linux x86 and in double on Apple silicon, so
# a feed built on a Mac and rebuilt in CI can differ in the last digits with
# nothing wrong. Dimensions, column names, every non-numeric column, the NA
# positions in value and effort, and all attributes must be identical(); value
# and effort must agree within 1e-6.
#
# Sourcing with GBT_FEED_CHECK_DRY=1 defines compare_annual_signals() only.
# ===========================================================================

ANNUAL_SIGNALS_TOL <- 1e-6

# Returns the differences found, as short phrases; character(0) when the two
# feeds match.
compare_annual_signals <- function(rebuilt, committed, tol = ANNUAL_SIGNALS_TOL) {
  if (!is.data.frame(rebuilt) || !is.data.frame(committed)) return("one of the two is not a data frame")
  out <- character(0)
  if (!identical(dim(rebuilt), dim(committed)))
    return(sprintf("dimensions %s against %s", paste(dim(rebuilt), collapse = " x "),
                   paste(dim(committed), collapse = " x ")))
  if (!identical(names(rebuilt), names(committed))) return("column names differ")
  num <- c("value", "effort")
  for (col in setdiff(names(rebuilt), num))
    if (!identical(rebuilt[[col]], committed[[col]])) out <- c(out, sprintf("column %s differs", col))
  for (col in intersect(num, names(rebuilt))) {
    a <- rebuilt[[col]]; b <- committed[[col]]
    if (!is.double(a) || !is.double(b)) { out <- c(out, sprintf("column %s is not numeric", col)); next }
    if (!identical(is.na(a), is.na(b))) { out <- c(out, sprintf("NA positions in %s differ", col)); next }
    ok <- !is.na(a)
    d <- if (any(ok)) max(abs(a[ok] - b[ok])) else 0
    if (!is.finite(d) || d > tol) out <- c(out, sprintf("%s differs by up to %.3g", col, d))
  }
  att <- function(x) { a <- attributes(x); a[order(names(a))] }
  if (!identical(att(rebuilt), att(committed))) out <- c(out, "attributes differ")
  out
}

if (!identical(Sys.getenv("GBT_FEED_CHECK_DRY"), "1")) {
  args <- commandArgs(trailingOnly = TRUE)
  if (!length(args)) stop("usage: Rscript scripts/check_annual_signals.R <rebuilt.rds> [committed.rds]", call. = FALSE)
  committed_path <- if (length(args) >= 2L) args[2] else file.path("data", "annual_signals.rds")
  problems <- if (!file.exists(committed_path)) sprintf("%s is missing", committed_path) else
    compare_annual_signals(readRDS(args[1]), readRDS(committed_path))
  if (length(problems)) {
    cat(sprintf(paste0("::error title=Atlas feed out of date::%s is not what the committed bundles give (%s). ",
                       "Fix: run Rscript scripts/build_annual_signals.R and commit %s.\n"),
                committed_path, paste(problems, collapse = "; "), committed_path))
    quit(status = 1L)
  }
  cat(sprintf("annual signals: committed %s matches a rebuild (value and effort within %g, the rest identical)\n",
              committed_path, ANNUAL_SIGNALS_TOL))
}
