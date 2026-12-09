# ===========================================================================
# sort_review.R: the review lines for the sort record of each collected trap
# sample (R/helpers.R beetle_sort_evidence(); lead decision 2026-12-09, Phase A).
#
# scripts/refresh_data.R prints them at the end of a refresh, writes the
# per-site-year table as a CSV and adds three lines to the job summary;
# scripts/verify_bundle.R prints them when the bundles carry the record. Nothing
# here fails a run and no number in the app reads the record. Base R only, so
# verify_bundle.R stays apart from the app's helpers.
#
#   ev <- lapply(files, function(f) attr(readRDS(f), "sort_evidence"))
#   rv <- sort_review_collect(ev, sites)   # ev: one element per site, NULL if absent
#   writeLines(sort_review_lines(rv))
# ===========================================================================

SORT_REVIEW_STATUSES <- c("carabid", "sorted_no_carabid", "vertebrate_only", "none")
# The site-years that asked the question, printed by name (DSNY and OSBS 2013 have
# no carabid record; YELL 2022 has none and was all long deployments).
SORT_REVIEW_NAMED <- c("DSNY 2013", "OSBS 2013", "YELL 2022")
# A trap-level site-year with more than this share of collected traps with no
# sorting row is listed.
SORT_REVIEW_NONE_SHARE <- 0.10
SORT_REVIEW_CSV_NAME <- "sort-status-by-site-year.csv"

.sr_int <- function(x) formatC(as.numeric(x), format = "d", big.mark = ",")

sort_review_collect <- function(ev, sites = names(ev)) {
  if (is.null(names(ev))) names(ev) <- sites
  has <- vapply(sites, function(s) is.list(ev[[s]]) && is.data.frame(ev[[s]]$traps), logical(1))
  with <- sites[has]
  bind <- function(part) {
    tabs <- lapply(with, function(s) ev[[s]][[part]])
    tabs <- tabs[vapply(tabs, function(x) is.data.frame(x) && nrow(x) > 0, logical(1))]
    if (!length(tabs)) return(NULL)
    cols <- unique(unlist(lapply(tabs, names)))
    tabs <- lapply(tabs, function(x) { for (c in setdiff(cols, names(x))) x[[c]] <- NA; x[, cols, drop = FALSE] })
    do.call(rbind, tabs)
  }
  traps <- bind("traps")
  types <- bind("sample_types")
  if (!is.null(types)) {
    key <- types$sampleType
    u <- sort(unique(key), method = "radix")
    types <- data.frame(
      sampleType = u,
      class = types$class[match(u, key)],
      rows = vapply(u, function(t) sum(types$rows[key == t]), numeric(1)),
      in_catch = types$in_catch[match(u, key)],
      stringsAsFactors = FALSE, row.names = NULL)
  }
  routes <- c("sampleID", "plot_trap_date", "plot_date", "field_not_collected", "no_field_row")
  matching <- stats::setNames(vapply(routes, function(r) sum(vapply(with, function(s) {
    m <- ev[[s]]$matching
    if (is.null(m) || is.na(m[r])) 0 else as.numeric(m[[r]])
  }, numeric(1))), numeric(1)), routes)
  missing <- unlist(lapply(with, function(s) ev[[s]]$missing_columns))
  missing_sites <- if (length(missing)) table(missing) else integer(0)

  sy <- NULL
  if (!is.null(traps) && nrow(traps)) {
    year <- as.integer(substr(as.character(traps$collectDate), 1, 4))
    key <- paste(traps$siteID, year, sep = "|")
    keys <- unique(key)
    keys <- keys[order(sub("[|].*$", "", keys), as.integer(sub("^.*[|]", "", keys)), method = "radix")]
    sy <- data.frame(siteID = sub("[|].*$", "", keys), year = as.integer(sub("^.*[|]", "", keys)),
                     collected_traps = as.integer(tabulate(match(key, keys), nbins = length(keys))),
                     stringsAsFactors = FALSE)
    for (st in SORT_REVIEW_STATUSES)
      sy[[st]] <- as.integer(tabulate(match(key[traps$sort_status %in% st], keys), nbins = length(keys)))
    sy$trap_level_year <- as.logical(tabulate(match(key[traps$trap_level_year %in% TRUE], keys),
                                              nbins = length(keys)) > 0)
  }
  list(sites = sites, with = with, without = sites[!has], traps = traps, types = types,
       matching = matching, unmatched = bind("unmatched"), missing = missing_sites,
       site_years = sy)
}

# Value counts other than OK among collected traps, blanks counted as "blank".
.sr_not_ok <- function(x) {
  x <- trimws(as.character(x))
  x[is.na(x) | !nzchar(x)] <- "blank"
  x <- x[toupper(x) != "OK"]
  if (!length(x)) return("none")
  u <- sort(unique(x), method = "radix")
  n <- vapply(u, function(v) sum(x == v), numeric(1))
  paste(sprintf("%s %s", u, .sr_int(n)), collapse = "; ")
}

sort_review_type_line <- function(rv) {
  t <- rv$types
  if (is.null(t) || !nrow(t)) return("sampleType rows: no bet_sorting rows")
  lab <- function(i) sprintf("%s %s", t$sampleType[i], .sr_int(t$rows[i]))
  listed <- which(t$class != "unlisted")
  other <- which(t$class == "unlisted")
  paste0("sampleType rows: ",
         if (length(listed)) paste(vapply(listed, lab, ""), collapse = "; ") else "none in the lists",
         if (length(other)) paste0(" | not in the lists, counted as none of the three: ",
                                   paste(vapply(other, function(i) paste0(lab(i),
                                     if (isTRUE(t$in_catch[i])) " (the catch counts it)" else ""), ""),
                                     collapse = "; ")) else "")
}

sort_review_match_line <- function(rv) {
  m <- rv$matching
  sprintf(paste0("sorting rows matched to a collected trap: %s by sampleID, %s by plot, trap and date, ",
                 "%s by plot and date (pooled); matched no collected trap: %s with no field row, ",
                 "%s whose field row is not a collected sample"),
          .sr_int(m[["sampleID"]]), .sr_int(m[["plot_trap_date"]]), .sr_int(m[["plot_date"]]),
          .sr_int(m[["no_field_row"]]), .sr_int(m[["field_not_collected"]]))
}

.sr_named_one <- function(sy, label) {
  site <- sub(" .*$", "", label); year <- as.integer(sub("^.* ", "", label))
  r <- if (is.null(sy)) NULL else sy[sy$siteID == site & sy$year == year, , drop = FALSE]
  if (is.null(r) || !nrow(r)) return(sprintf("%s: not in these bundles", label))
  sprintf("%s: %s collected traps; carabid %s, sorted_no_carabid %s, vertebrate_only %s, none %s; trap-level year %s",
          label, .sr_int(r$collected_traps), .sr_int(r$carabid), .sr_int(r$sorted_no_carabid),
          .sr_int(r$vertebrate_only), .sr_int(r$none), if (isTRUE(r$trap_level_year)) "yes" else "no")
}

sort_review_named_lines <- function(rv) vapply(SORT_REVIEW_NAMED, function(l) .sr_named_one(rv$site_years, l), "",
                                                USE.NAMES = FALSE)

sort_review_table_lines <- function(rv) {
  sy <- rv$site_years
  if (is.null(sy) || !nrow(sy)) return(character(0))
  c(sprintf("%-5s %4s %9s %8s %17s %15s %6s %10s", "site", "year", "collected", "carabid",
            "sorted_no_carabid", "vertebrate_only", "none", "trap_level"),
    sprintf("%-5s %4d %9d %8d %17d %15d %6d %10s", sy$siteID, sy$year, sy$collected_traps, sy$carabid,
            sy$sorted_no_carabid, sy$vertebrate_only, sy$none, ifelse(sy$trap_level_year, "yes", "no")))
}

sort_review_lines <- function(rv) {
  head <- "Sort record of each collected trap sample (recorded and printed only; no number in the app reads it)"
  if (!length(rv$with))
    return(c(head, sprintf("  none of the %d site files carries it (bundle schema 1); the next refresh adds it",
                           length(rv$sites))))
  sy <- rv$site_years
  tr <- rv$traps
  out <- c(head,
           if (length(rv$without)) sprintf("  %d site file(s) carry no sort record (built before it existed): %s",
                                           length(rv$without), paste(rv$without, collapse = ", ")),
           paste0("  ", sort_review_type_line(rv)),
           paste0("  ", sort_review_match_line(rv)))
  if (!is.null(rv$unmatched) && nrow(rv$unmatched)) {
    u <- utils::head(rv$unmatched, 5L)
    out <- c(out, sprintf("    first: %s %s plot %s trap %s sample %s (%s; %s)", u$siteID, as.character(u$collectDate),
                          u$plotID, u$trapID, u$sampleID, u$sampleType, gsub("_", " ", u$route)))
  }
  if (length(rv$missing))
    out <- c(out, sprintf("  bet_fielddata columns not in the download, kept as NA: %s",
                          paste(sprintf("%s at %d of %d sites", names(rv$missing), as.integer(rv$missing),
                                        length(rv$with)), collapse = "; ")))
  if (!is.null(tr) && nrow(tr)) {
    n <- vapply(SORT_REVIEW_STATUSES, function(s) sum(tr$sort_status %in% s), numeric(1))
    out <- c(out, sprintf("  collected traps: %s (%s); trap-level site-years %s of %s",
                          .sr_int(nrow(tr)), paste(sprintf("%s %s", names(n), .sr_int(n)), collapse = ", "),
                          .sr_int(sum(sy$trap_level_year)), .sr_int(nrow(sy))))
    neither <- sy[sy$carabid == 0 & sy$sorted_no_carabid == 0, , drop = FALSE]
    out <- c(out, sprintf("  site-years with no carabid and no sorted_no_carabid trap: %d%s", nrow(neither),
                          if (nrow(neither)) paste0(" (", paste(neither$siteID, neither$year, collapse = ", "), ")") else ""))
    share <- sy$none / sy$collected_traps
    hi <- sy[sy$trap_level_year & share > SORT_REVIEW_NONE_SHARE, , drop = FALSE]
    hs <- share[sy$trap_level_year & share > SORT_REVIEW_NONE_SHARE]
    out <- c(out, sprintf("  trap-level site-years with more than %d%% of collected traps none: %d%s",
                          round(100 * SORT_REVIEW_NONE_SHARE), nrow(hi),
                          if (nrow(hi)) paste0(" (", paste(sprintf("%s %d %.1f%%", hi$siteID, hi$year, 100 * hs),
                                                           collapse = ", "), ")") else ""))
    out <- c(out, sprintf("  sampleCondition other than OK: %s", .sr_not_ok(tr$sampleCondition)),
             sprintf("  samplingImpractical other than OK: %s", .sr_not_ok(tr$samplingImpractical)))
  }
  c(out, paste0("  ", sort_review_named_lines(rv)), "  per site-year:",
    paste0("  ", sort_review_table_lines(rv)))
}

sort_review_write_csv <- function(rv, path) {
  sy <- rv$site_years
  if (is.null(sy)) sy <- data.frame(siteID = character(), year = integer(), collected_traps = integer(),
                                    carabid = integer(), sorted_no_carabid = integer(),
                                    vertebrate_only = integer(), none = integer(),
                                    trap_level_year = logical())
  utils::write.csv(sy, path, row.names = FALSE, na = "")
  invisible(path)
}

# The run summary: a heading that says where the per-site-year table is, then the
# three short lines: the sampleType counts, the sorting rows by join, and the
# three named site-years on one line. With no record at all it says so.
sort_review_summary <- function(rv) {
  head <- sprintf(paste0("### Sort record of each collected trap sample (no number in the app reads it; ",
                         "per site-year table: %s in this run's sort-status artifact)"), SORT_REVIEW_CSV_NAME)
  if (!length(rv$with))
    return(c(head, sprintf("- none of the %d site files carries it; see this run's Sort record missing warnings",
                           length(rv$sites))))
  c(head,
    paste0("- ", sort_review_type_line(rv)),
    paste0("- ", sort_review_match_line(rv)),
    paste0("- ", paste(sort_review_named_lines(rv), collapse = " | ")))
}
