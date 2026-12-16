#!/usr/bin/env Rscript
# ===========================================================================
# build_annual_signals.R: the yearly beetle signals the Cross-Product Response
# Atlas reads, written to data/annual_signals.rds under the suite's feed
# contract "neon-annual-signals-v1".
#
# Reads the COMMITTED per-site bundles (data/sites/*.rds), no live fetch, and
# calls the app's own helpers (R/helpers.R via global.R), so the feed and the
# app's trend chart cannot disagree. A plain data frame, one row per site x
# sampled year x signal, with exactly these columns:
#
#   site (chr), year (int)  NEON site code and calendar year
#   signal (chr)   beetle_activity: catch per 100 trap-nights, every sampled
#                    plot x bout counted (zero-catch ones too), plot x bouts
#                    left open more than 21 days per trap left out of both parts
#                  beetle_richness_rare: expected species-level taxa in a random
#                    50 species-level individuals (Hurlbert rarefaction, the
#                    formula the Diversity tab draws); NA below 50 individuals
#   value (num)    the rate or index, rounded to 6 decimals; filled wherever it
#                  can be computed, thin or not. NA where the signal cannot be
#                  computed for a sampled year (no trap-nights left after long
#                  deployments, or fewer than 50 species-level individuals) and,
#                  for beetle_activity, where no sampled plot-bout that year
#                  holds a carabid record: the bundle cannot tell traps that
#                  caught none from samples never sorted, so that zero is not
#                  confirmed (NO_RECORD_REASON in R/helpers.R; lead decision
#                  2026-12-06). Such a row is thin with a note
#   unit (chr)     one string per signal; the rarefaction level is 50 at every
#                  site, and the unit names it
#   effort (num)   trap-nights behind the value (long deployments left out),
#                  rounded to 6 decimals; the same catch feeds both signals
#   effort_unit    "trap-nights"
#   thin (lgl)     the site-year is under half the site's median trap-nights,
#                  or long deployments gave more than half of its trap-nights,
#                  or no sampled plot-bout holds a carabid record (no rate in
#                  the app, beetle_site_years() `unavailable`), or it is a
#                  partial season that missed at least half the usual season's
#                  trap-nights (beetle_partial_season(), below), or the value
#                  is NA
#   note (chr)     why a row is thin or NA, and any long deployments left out;
#                  then, on a partial season, "partial season: no Jun, Jul
#                  bout", with "; 68% of the usual season's trap-nights missed"
#                  where that makes the row thin; then, by the suite convention
#                  that a note names a design
#                  change in its first year, the network-wide design change of
#                  that year in the app's own words from R/sampling_notes.R, on
#                  both signals: "3 traps per plot from 2018" on 2018 rows and
#                  "6 plots per site from 2023" on 2023 rows (the labels the
#                  trend chart draws), with, at a site whose sampling notes give
#                  the 2023 kept-plot ratio (the plots kept in 2023 caught under
#                  0.8 or over 1.25 times the rate of all plots in 2017 to 2022),
#                  that note's label too, for example "2023 plots: 0.53x the old
#                  rate". A site names a design change only when it has a sampled
#                  year before it, as the trend chart draws the line only there.
#                  value, effort and thin do not change for these notes. "" when
#                  there is nothing to say
#
# A partial season (lead decision 2026-12-15, from the beetle specialist's
# review): a sampled year with no trap-nights in one or more core months, the
# calendar months with trap-nights in at least 75% of the site's years
# (beetle_season_calendar(), the calendar the trend's season check reads, from
# the plot-bouts every rate reads). Its share of the usual season missed is the
# usual trap-nights of the missed core months over those of all core months, a
# month's usual being its median over the site's full-season years. The row is
# thin when that share is at least THIN_EFFORT_SHARE (0.5); its value stays. The
# trend's season check leaves out every partial year, because it asks only
# whether a trend holds on like-for-like seasons. The feed marks thin only the
# years that missed half a season or more, because each year's value is tested
# against that year's own weather and a year that missed a small part of its
# season reads close to its full-season rate (docs/SCIENCE-CONTRACT.md). A year
# with no rate is not judged and keeps its own reason.
#
# Attributes: contract, product, release, data_through, thin_rule, signals. No
# build date or time anywhere, so the same bundles always give the same object.
# ci/test.sh rebuilds it and scripts/check_annual_signals.R compares the two by
# content (values and effort within 1e-6, everything else identical()).
#
#   Rscript scripts/build_annual_signals.R
#   GBT_ANNUAL_SIGNALS_OUT=/tmp/x.rds Rscript scripts/build_annual_signals.R   # write elsewhere
# ===========================================================================

suppressMessages(suppressWarnings(source("global.R")))

ANNUAL_SIGNALS_FILE <- file.path("data", "annual_signals.rds")
ANNUAL_SIGNALS_CONTRACT <- "neon-annual-signals-v1"
RAREFY_N <- 50L

ANNUAL_SIGNALS_UNITS <- c(
  beetle_activity      = "individuals per 100 trap-nights",
  beetle_richness_rare = sprintf("expected species in %d individuals", RAREFY_N))

ANNUAL_SIGNALS_DEFS <- c(
  beetle_activity = paste(
    "Ground beetles caught per 100 trap-nights in the year, counting every sampled plot-bout",
    "including those that caught no beetles, with plot-bouts whose traps stayed open more than",
    "21 days left out of both the catch and the trap-nights."),
  beetle_richness_rare = paste(
    "Expected number of species-level ground beetle taxa in a random draw of 50 species-level",
    "individuals from the same catch (Hurlbert rarefaction), NA when fewer than 50 were caught."))

ANNUAL_SIGNALS_THIN_RULE <- paste(
  "A row is thin when its site-year's trap-nights, after leaving out plot-bouts whose traps stayed",
  "open more than 21 days, are under half the site's median year, when such long plot-bouts gave",
  "more than half of its trap-nights, when no sampled plot-bout that year holds a ground beetle",
  "record (the data cannot tell traps that caught none from samples never sorted, so such a year",
  "has no activity value), when the year is a partial season that missed at least half the usual",
  "season's trap-nights (it has none in one or more core months, the calendar months sampled in at",
  "least 75% of the site's years, and a month's usual trap-nights are its median over the site's",
  "full-season years), or when the signal cannot be computed for that year.")

# The network-wide design changes, named on the rows of their first year: the
# 2018 trap cut and the 2023 plot cut. A row gets the design note's label and,
# where the site has one, its own note of that year (the 2023 kept-plot ratio),
# all from SAMPLING_NOTES (the table the trend marks and the "How this site was
# sampled" view read), and only at a site with a sampled year before the change
# (sampling_marks() draws a design line only there). The builder stops when a
# label is lost, and when the notes gain a network-wide design change this list
# does not name.
DESIGN_MARK_YEARS <- c(2018L, 2023L)
design_mark_check <- function(notes = SAMPLING_NOTES) {
  yr <- as.integer(format(notes$start, "%Y"))
  net <- notes$kind == "design" & notes$site == "all"
  if (!setequal(yr[net], DESIGN_MARK_YEARS) || anyDuplicated(yr[net]) || !all(nzchar(notes$label[net])))
    stop(sprintf("SAMPLING_NOTES has network-wide design notes for %s; the feed names one each for %s",
                 if (any(net)) paste(sort(yr[net]), collapse = ", ") else "no year",
                 paste(DESIGN_MARK_YEARS, collapse = " and ")), call. = FALSE)
  invisible(TRUE)
}
design_mark_note <- function(site, year, notes = SAMPLING_NOTES) {
  yr <- as.integer(format(notes$start, "%Y"))
  c(notes$label[notes$kind == "design" & notes$site == "all" & yr == year],
    notes$label[notes$kind == "site" & notes$site == site & yr == year])
}

build_annual_signals <- function(sites = available_sites()) {
  design_mark_check()
  rows <- list()
  for (s in sites) {
    d <- load_site_bundle(s)
    if (is.null(d) || !nrow(d)) next
    if (!identical(attr(d, "source") %||% "neon", "neon")) next   # demo bundles never reach the Atlas
    sy <- beetle_site_years(d)
    if (is.null(sy) || !nrow(sy)) next
    # Partial seasons, from the same season calendar as the trend's season check.
    ps <- beetle_partial_season(d, sy)
    sp <- species_only(beetle_effort_eligible_catches(d))
    sp_year <- if (!is.null(sp) && nrow(sp))
      as.integer(format(as.Date(substr(as.character(sp$collectDate), 1, 10)), "%Y")) else integer(0)
    for (i in seq_len(nrow(sy))) {
      y <- as.integer(sy$year[i])
      tn <- as.numeric(sy$trapnights[i])
      # A partial season that missed at least half the usual season's
      # trap-nights is thin too; its value stays.
      j <- match(y, ps$year)
      season_thin <- isTRUE(ps$season_thin[j])
      thin <- isTRUE(sy$thin[i]) || season_thin
      notes <- character(0)
      if (isTRUE(sy$thin[i]) && !is.na(sy$reason[i])) notes <- c(notes, sy$reason[i])
      nl <- as.integer(sy$long_bouts[i])
      # "such" points back to the long-deployment reason, so only after it.
      if (nl > 0)
        notes <- c(notes, if (identical(sy$unavailable_why[i], "long"))
          sprintf("%d such plot-bout%s left out", nl, if (nl == 1) "" else "s")
        else sprintf("%d plot-bout%s with traps open more than %d days left out",
                     nl, if (nl == 1) "" else "s", LONG_DEPLOYMENT_DAYS))
      # "partial season: no Jun, Jul bout", and the share of the usual season's
      # trap-nights missed where that makes the row thin.
      if (!is.na(j) && nzchar(ps$note[j])) notes <- c(notes, ps$note[j])
      # A year with no carabid record in any plot-bout has no activity value
      # (NO_RECORD_REASON, from beetle_site_years(), which the trend reads too).
      no_record <- isTRUE(sy$no_record[i])
      has_tn <- is.finite(tn) && tn > 0
      act <- if (has_tn && !no_record) 100 * sy$individuals[i] / tn else NA_real_
      act_note <- notes
      if (!has_tn) act_note <- c(act_note, "no trap-nights left to rate")
      else if (no_record && !identical(sy$unavailable_why[i], "no_record"))
        act_note <- c(act_note, NO_RECORD_REASON)
      counts <- if (length(sp_year)) {
        yy <- sp[sp_year == y, , drop = FALSE]
        if (nrow(yy)) as.numeric(tapply(yy$individualCount, yy$scientificName, sum, na.rm = TRUE)) else numeric(0)
      } else numeric(0)
      n_ind <- sum(counts)
      rich <- rarefied_richness(counts, RAREFY_N)
      rich_note <- notes
      if (!is.finite(rich))
        rich_note <- c(rich_note, sprintf("%s species-level individuals, under the %d needed to rarefy",
                                          formatC(n_ind, format = "d", big.mark = ","), RAREFY_N))
      join <- function(x) if (length(x)) paste(x, collapse = "; ") else ""
      design_note <- if (y %in% DESIGN_MARK_YEARS && min(sy$year) < y) design_mark_note(s, y) else character(0)
      vals <- round(c(act, rich), 6)
      rows[[length(rows) + 1L]] <- data.frame(
        site = s, year = y,
        signal = names(ANNUAL_SIGNALS_UNITS),
        value = vals,
        unit = unname(ANNUAL_SIGNALS_UNITS),
        effort = round(if (is.finite(tn)) tn else 0, 6),
        effort_unit = "trap-nights",
        thin = thin | is.na(vals),       # a value that cannot be computed is thin
        note = c(join(c(act_note, design_note)), join(c(rich_note, design_note))),
        stringsAsFactors = FALSE)
    }
  }
  if (!length(rows)) stop("no NEON site bundle produced an annual signal", call. = FALSE)
  out <- do.call(rbind, rows)
  out <- out[order(out$site, out$year, out$signal, method = "radix"), , drop = FALSE]
  out <- data.frame(site = as.character(out$site), year = as.integer(out$year),
                    signal = as.character(out$signal), value = as.numeric(out$value),
                    unit = as.character(out$unit), effort = as.numeric(out$effort),
                    effort_unit = as.character(out$effort_unit), thin = as.logical(out$thin),
                    note = as.character(out$note), stringsAsFactors = FALSE)
  rel <- if (exists("BUNDLE_RELEASE") && is.list(BUNDLE_RELEASE)) BUNDLE_RELEASE else list()
  attr(out, "contract") <- ANNUAL_SIGNALS_CONTRACT
  attr(out, "product") <- as.character(rel$product %||% "DP1.10022.001")
  attr(out, "release") <- as.character(rel$release %||% NA_character_)
  attr(out, "data_through") <- as.character(rel$data_through %||% NA_character_)
  attr(out, "thin_rule") <- ANNUAL_SIGNALS_THIN_RULE
  attr(out, "signals") <- ANNUAL_SIGNALS_DEFS
  out
}

# Sourcing with GBT_ANNUAL_SIGNALS_DRY=1 defines the builder without writing.
if (!identical(Sys.getenv("GBT_ANNUAL_SIGNALS_DRY"), "1")) {
  path <- Sys.getenv("GBT_ANNUAL_SIGNALS_OUT", unset = ANNUAL_SIGNALS_FILE)
  sig <- build_annual_signals()
  saveRDS(sig, path, compress = "xz")
  thin_n <- sum(sig$thin[sig$signal == "beetle_activity"])
  cat(sprintf("annual signals written to %s: %d rows (%d thin) · %d sites · %d site-years (%d thin) · %.3f MB\n",
              path, nrow(sig), sum(sig$thin), length(unique(sig$site)), sum(sig$signal == "beetle_activity"),
              thin_n, file.size(path) / 1e6))
}
