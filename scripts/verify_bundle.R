#!/usr/bin/env Rscript
# Fail-closed offline verifier for site bundles, derived indexes, and manifest.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a
problems <- character(0)
note <- function(message) problems[[length(problems) + 1L]] <<- message

source("R/site_metadata.R")
expected_sites <- sort(unique(as.character(neon_sites$site)))
required <- c(
  "siteID", "plotID", "collectDate", "taxonID", "scientificName", "taxonRank",
  "individualCount", "trapnights", "traps_sampled", "effort_records",
  "record_type", "sampled_opportunity", "effort_status", "source"
)

site_files <- list.files("data/sites", pattern = "[.]rds$", full.names = TRUE)
site_codes <- sub("[.]rds$", "", basename(site_files))
missing_sites <- setdiff(expected_sites, site_codes)
extra_sites <- setdiff(site_codes, expected_sites)
if (length(missing_sites)) {
  note(sprintf(paste0(
    "site roster in R/site_metadata.R lists %d site(s) with no bundle in data/sites: [%s]; ",
    "run the release-pinned refresh to fetch them"),
    length(missing_sites), paste(missing_sites, collapse = ",")))
}
if (length(extra_sites)) {
  note(sprintf("data/sites has %d bundle(s) not in the R/site_metadata.R roster: [%s]",
               length(extra_sites), paste(extra_sites, collapse = ",")))
}

# ---- independent headline-metric oracle -------------------------------------
# Written here on purpose, without sourcing R/helpers.R, so a bug in the app's
# own metric code cannot also hide in the check. Mirrors the science contract:
#   individuals = sum of individualCount over catch rows
#   richness    = distinct species keys: species/subspecies rows reduced to
#                 "Genus epithet" after removing "(Subgenus)" tags, plus each
#                 speciesGroup name none of whose member binomials is present
#   years       = distinct calendar years of explicit effort rows
#   trapnights  = sum of trapnights over unique effort anchors
#                 (siteID, plotID, collectDate)
#   long        = an anchor whose trapnights / traps_sampled is above 21 days
#                 (the traps stayed out far longer than a two-week bout)
#   confirmed   = an anchor in a site-year where at least one anchor, long ones
#                 included, holds a catch row (the pooled rule: a year with no
#                 carabid record is not a confirmed zero, so it leaves every
#                 pooled denominator)
#   trapnights_rate = trapnights over anchors that are confirmed and not long
#                 (NA when there are none)
#   cpn         = 100 x (sum of individualCount over catch rows whose plot-bout
#                 has a valid effort anchor that is confirmed and not long) /
#                 trapnights_rate
# and by year (oracle_years): the same rate, the long share of trap-nights, the
# year with no rate (long share above 0.5, or no sampled plot-bout, long ones
# included, holding a catch row: the data cannot tell traps that caught none from
# samples never sorted, so that year's zero is not confirmed) and the thin year
# (under half the site's median rate trap-nights), plus species-level richness
# rarefied to 50 individuals with the hypergeometric form
# 1 - dhyper(0, Ni, N - Ni, 50); and the season calendar (oracle_seasons()):
# trap-nights by year and month over the anchors in the rate, core months with
# trap-nights in at least 75% of the years that have any, a year with a rate
# that lacks a core month is partial, and it is thin in the Atlas feed when the
# usual trap-nights of its missed core months are at least half those of all
# core months (a month's usual is its median over the years that are not
# partial, a skipped month counting 0, or over every year in the calendar when
# all are partial).
ORACLE_LONG_DAYS <- 21      # R/helpers.R LONG_DEPLOYMENT_DAYS, restated on purpose
ORACLE_LONG_SHARE <- 0.5    # LONG_SHARE_UNAVAILABLE
ORACLE_THIN_SHARE <- 0.5    # THIN_EFFORT_SHARE
ORACLE_CORE_SHARE <- 0.75   # CORE_MONTH_SHARE
ORACLE_RAREFY_N <- 50
oracle_binomial <- function(x) {
  x <- gsub("[(][^)]*[)]", " ", as.character(x))
  x <- trimws(gsub("[[:space:]]+", " ", x))
  m <- regmatches(x, regexpr("^[A-Z][a-z]+ [a-z][a-z-]+", x))
  out <- rep(NA_character_, length(x))
  out[grepl("^[A-Z][a-z]+ [a-z][a-z-]+", x)] <- m
  out
}
oracle_group_members <- function(name) {
  x <- trimws(gsub("[[:space:]]+", " ", gsub("[(][^)]*[)]", " ", name)))
  if (grepl("/", x, fixed = TRUE)) {
    parts <- trimws(strsplit(x, "/", fixed = TRUE)[[1]])
    parts <- parts[nzchar(parts)]
    if (!length(parts)) return(character(0))
    genus <- strsplit(parts[1], " ", fixed = TRUE)[[1]][1]
    full <- ifelse(grepl(" ", parts), parts, paste(genus, parts))
    full[1] <- parts[1]
    return(unique(stats::na.omit(oracle_binomial(full))))
  }
  if (grepl(" (group|complex)$", x, ignore.case = TRUE))
    return(stats::na.omit(oracle_binomial(sub(" (group|complex)$", "", x, ignore.case = TRUE))))
  character(0)
}
oracle_metrics <- function(b) {
  catch <- b[b$record_type == "catch" & !is.na(b$scientificName) &
               is.finite(b$individualCount) & b$individualCount > 0, , drop = FALSE]
  rank <- as.character(catch$taxonRank)
  sp_keys <- unique(stats::na.omit(oracle_binomial(catch$scientificName[rank %in% c("species", "subspecies")])))
  groups <- unique(trimws(catch$scientificName[rank %in% "speciesGroup"]))
  kept <- groups[vapply(groups, function(g) !any(oracle_group_members(g) %in% sp_keys), logical(1))]
  eff_dates <- b$collectDate[b$record_type == "effort" & !is.na(b$collectDate)]
  eff <- b[b$record_type == "effort" & is.finite(b$trapnights) & b$trapnights > 0 &
             !is.na(b$plotID) & !is.na(b$collectDate), , drop = FALSE]
  eff_key <- paste(eff$siteID, eff$plotID, as.character(eff$collectDate), sep = "|")
  eff <- eff[!duplicated(eff_key), , drop = FALSE]
  eff_key <- eff_key[!duplicated(eff_key)]
  long <- is.finite(eff$traps_sampled) & eff$traps_sampled > 0 &
    eff$trapnights / eff$traps_sampled > ORACLE_LONG_DAYS
  catch_key <- paste(catch$siteID, catch$plotID, as.character(catch$collectDate), sep = "|")
  eff_sy <- paste(eff$siteID, format(as.Date(eff$collectDate), "%Y"))
  confirmed <- eff_sy %in% eff_sy[eff_key %in% catch_key]
  pooled <- !long & confirmed
  tn <- if (nrow(eff)) sum(eff$trapnights) else NA_real_
  tn_rate <- if (any(pooled)) sum(eff$trapnights[pooled]) else NA_real_
  matched <- sum(catch$individualCount[catch_key %in% eff_key[pooled]])
  c(individuals = sum(catch$individualCount),
    richness = length(sp_keys) + length(kept),
    years = length(unique(format(as.Date(eff_dates), "%Y"))),
    trapnights = tn,
    trapnights_rate = tn_rate,
    long_bouts = sum(long),
    plot_bouts = nrow(eff),
    cpn = if (is.finite(tn_rate) && tn_rate > 0) 100 * matched / tn_rate else NA_real_)
}

# Per-year effort, rate and rarefied richness for one site bundle (see above).
oracle_years <- function(b) {
  eff <- b[b$record_type == "effort" & is.finite(b$trapnights) & b$trapnights > 0 &
             !is.na(b$plotID) & !is.na(b$collectDate), , drop = FALSE]
  if (!nrow(eff)) return(NULL)
  key <- paste(eff$siteID, eff$plotID, as.character(eff$collectDate), sep = "|")
  eff <- eff[!duplicated(key), , drop = FALSE]; key <- key[!duplicated(key)]
  eff$year <- as.integer(format(as.Date(eff$collectDate), "%Y"))
  eff$long <- is.finite(eff$traps_sampled) & eff$traps_sampled > 0 &
    eff$trapnights / eff$traps_sampled > ORACLE_LONG_DAYS
  catch <- b[b$record_type == "catch" & !is.na(b$scientificName) &
               is.finite(b$individualCount) & b$individualCount > 0, , drop = FALSE]
  ck <- paste(catch$siteID, catch$plotID, as.character(catch$collectDate), sep = "|")
  eff$record <- key %in% ck    # the plot-bout holds a carabid record (long ones too)
  catch <- catch[ck %in% key[!eff$long], , drop = FALSE]
  catch$year <- as.integer(format(as.Date(catch$collectDate), "%Y"))
  # species keys as in oracle_metrics: binomials, plus group names with no
  # member species anywhere in the site's catch
  all_catch <- b[b$record_type == "catch" & !is.na(b$scientificName), , drop = FALSE]
  all_rank <- as.character(all_catch$taxonRank)
  site_sp <- unique(stats::na.omit(oracle_binomial(all_catch$scientificName[all_rank %in% c("species", "subspecies")])))
  rank <- as.character(catch$taxonRank)
  catch$key <- NA_character_
  is_sp <- rank %in% c("species", "subspecies")
  catch$key[is_sp] <- oracle_binomial(catch$scientificName[is_sp])
  is_grp <- rank %in% "speciesGroup"
  if (any(is_grp)) {
    g <- trimws(catch$scientificName[is_grp])
    keep_g <- vapply(g, function(x) !any(oracle_group_members(x) %in% site_sp), logical(1))
    catch$key[which(is_grp)[keep_g]] <- g[keep_g]
  }
  rare <- function(counts, n = ORACLE_RAREFY_N) {
    counts <- counts[counts > 0]; N <- sum(counts)
    if (!length(counts) || N < n) return(NA_real_)
    sum(1 - stats::dhyper(0, counts, N - counts, n))
  }
  yrs <- sort(unique(eff$year))
  out <- do.call(rbind, lapply(yrs, function(y) {
    e <- eff[eff$year == y, , drop = FALSE]
    cy <- catch[catch$year == y, , drop = FALSE]
    tn_all <- sum(e$trapnights); tn <- sum(e$trapnights[!e$long])
    ind <- sum(cy$individualCount)
    sp_counts <- tapply(cy$individualCount[!is.na(cy$key)], cy$key[!is.na(cy$key)], sum)
    data.frame(year = y, trapnights_all = tn_all, trapnights = tn, long_bouts = sum(e$long),
               long_share = sum(e$trapnights[e$long]) / tn_all, individuals = ind,
               record_plot_bouts = sum(e$record),
               cpn = if (tn > 0 && any(e$record)) 100 * ind / tn else NA_real_,
               rare50 = rare(as.numeric(sp_counts)))
  }))
  out$no_record <- out$record_plot_bouts == 0
  out$unavailable <- out$long_share > ORACLE_LONG_SHARE | out$no_record
  out$thin <- out$unavailable | out$trapnights < ORACLE_THIN_SHARE * stats::median(out$trapnights)
  cbind(out, oracle_seasons(eff, out))
}

# Partial seasons for oracle_years(): `eff` holds its unique anchors (year,
# long, record), `yr` its year table. A year with no rate is not judged (NA).
oracle_seasons <- function(eff, yr) {
  eff$mon <- as.integer(format(as.Date(eff$collectDate), "%m"))
  in_rate <- !eff$long & eff$year %in% unique(eff$year[eff$record])
  ra <- eff[in_rate, c("year", "mon", "trapnights"), drop = FALSE]
  cal <- if (nrow(ra)) stats::aggregate(trapnights ~ year + mon, data = ra, FUN = sum) else ra
  cal_years <- sort(unique(cal$year))
  months <- sort(unique(cal$mon))
  core <- months[vapply(months, function(m) length(unique(cal$year[cal$mon == m])) >= ORACLE_CORE_SHARE * length(cal_years),
                        logical(1))]
  tn_in <- function(y, m) sum(cal$trapnights[cal$year == y & cal$mon == m])
  missed <- lapply(yr$year, function(y) core[vapply(core, function(m) tn_in(y, m) <= 0, logical(1))])
  partial <- ifelse(yr$unavailable, NA, lengths(missed) > 0)
  base <- yr$year[partial %in% FALSE]
  if (!length(base)) base <- cal_years
  usual <- vapply(core, function(m) stats::median(vapply(base, function(y) tn_in(y, m), numeric(1))), numeric(1))
  share <- vapply(seq_along(missed), function(i)
    if (is.na(partial[i])) NA_real_ else if (!partial[i]) 0 else sum(usual[core %in% missed[[i]]]) / sum(usual),
    numeric(1))
  data.frame(season_partial = partial, season_share = share,
             season_thin = partial %in% TRUE & share >= ORACLE_THIN_SHARE,
             season_missed = vapply(missed, function(m) paste(month.abb[m], collapse = ", "), ""),
             stringsAsFactors = FALSE)
}

# The oracle's own year rules on a made-up bundle, expected values written by
# hand: three plots a year, one bout, four traps open 14 days (56 trap-nights a
# plot-bout, 168 a year). 2016 has no catch row in any plot-bout, so it has no
# rate; 2017 has one beetle in one plot-bout and keeps 100 x 1 / 168; 2018 has
# 75 beetles, 100 x 75 / 168. Fails if the oracle ever rates an unsorted year as
# zero, or drops a year that holds one beetle.
local({
  yrs <- rep(2016:2018, each = 3)
  anchors <- data.frame(siteID = "TEST", plotID = rep(c("P1", "P2", "P3"), 3),
                        collectDate = as.Date(sprintf("%d-07-15", yrs)), record_type = "effort",
                        scientificName = NA_character_, taxonRank = NA_character_,
                        individualCount = 0, trapnights = 56, traps_sampled = 4,
                        stringsAsFactors = FALSE)
  catches <- data.frame(siteID = "TEST", plotID = c("P2", "P1", "P2", "P3"),
                        collectDate = as.Date(c("2017-07-15", rep("2018-07-15", 3))),
                        record_type = "catch",
                        scientificName = c("Carabus nemoralis", "Pterostichus melanarius",
                                           "Harpalus pensylvanicus", "Carabus nemoralis"),
                        taxonRank = "species", individualCount = c(1, 30, 25, 20),
                        trapnights = 56, traps_sampled = 4, stringsAsFactors = FALSE)
  fy <- oracle_years(rbind(anchors, catches))
  ok <- !is.null(fy) && identical(fy$year, 2016:2018) && all(fy$trapnights == 168) &&
    identical(fy$no_record, c(TRUE, FALSE, FALSE)) && identical(fy$unavailable, c(TRUE, FALSE, FALSE)) &&
    is.na(fy$cpn[1]) && isTRUE(abs(fy$cpn[2] - 100 / 168) < 1e-12) &&
    isTRUE(abs(fy$cpn[3] - 7500 / 168) < 1e-12) && identical(fy$thin, c(TRUE, FALSE, FALSE))
  if (!ok) note("oracle fixture: a year with no carabid record must have no rate, and a year with one beetle must keep 100 x 1 / 168")
  # Pooled over the record, 2016's three plot-bouts leave the rate: 76 beetles
  # over 336 of the 504 trap-nights, not over all 504.
  fm <- oracle_metrics(rbind(anchors, catches))
  if (!isTRUE(fm[["trapnights"]] == 504 && fm[["trapnights_rate"]] == 336 && abs(fm[["cpn"]] - 7600 / 336) < 1e-12))
    note("oracle fixture: the pooled rate must leave out a year with no carabid record (100 x 76 / 336, not / 504)")
})
# The oracle's season rule on a made-up bundle, expected values written by hand.
# One plot, four traps; a June bout is 40 trap-nights (10 days), July 60 (15),
# August 100 (five traps, 20 days). 2016 and 2017 sample all three months, 2018
# June and July, 2019 July and August, and 2015 all three with no carabid record.
# The calendar has four years (2015 has no rate), so a core month needs three:
# June, July and August are core. The usual season is 40 + 60 + 100 = 200. 2018
# misses August, 100 of 200: partial and thin (the boundary counts). 2019 misses
# June, 40 of 200: partial, not thin. 2015 is not judged.
local({
  bout <- data.frame(mon = c(6, 7, 8), tn = c(40, 60, 100), traps = c(4, 4, 5))
  plan <- list(`2015` = 6:8, `2016` = 6:8, `2017` = 6:8, `2018` = 6:7, `2019` = 7:8)
  anchors <- do.call(rbind, lapply(names(plan), function(y) {
    b <- bout[bout$mon %in% plan[[y]], ]
    data.frame(siteID = "TEST", plotID = "P1", collectDate = as.Date(sprintf("%s-%02d-15", y, b$mon)),
               record_type = "effort", scientificName = NA_character_, taxonRank = NA_character_,
               individualCount = 0, trapnights = b$tn, traps_sampled = b$traps, stringsAsFactors = FALSE)
  }))
  first <- anchors[!duplicated(format(anchors$collectDate, "%Y")) & format(anchors$collectDate, "%Y") != "2015", ]
  catches <- transform(first, record_type = "catch", scientificName = "Carabus nemoralis",
                       taxonRank = "species", individualCount = 1)
  fy <- oracle_years(rbind(anchors, catches))
  ok <- !is.null(fy) && identical(fy$year, 2015:2019) &&
    identical(fy$season_partial, c(NA, FALSE, FALSE, TRUE, TRUE)) &&
    isTRUE(all.equal(fy$season_share, c(NA, 0, 0, 0.5, 0.2))) &&
    identical(fy$season_thin, c(FALSE, FALSE, FALSE, TRUE, FALSE)) &&
    identical(fy$season_missed[4:5], c("Aug", "Jun")) && identical(fy$thin, c(TRUE, FALSE, FALSE, FALSE, FALSE))
  if (!ok) note("oracle fixture: a year that misses half the usual season's trap-nights must be a thin partial season, one that misses a fifth partial only, and a year with no rate not judged")
})
oracle <- list()
oracle_y <- list()

bundle_rows <- integer(0)
anchor_rows <- integer(0)
catch_rows <- integer(0)
sort_ev <- list()   # the sort record of each bundle that carries one (printed below)
for (file in site_files) {
  code <- sub("[.]rds$", "", basename(file))
  object <- tryCatch(readRDS(file), error = function(e) e)
  if (inherits(object, "error")) {
    note(sprintf("%s cannot load: %s", code, conditionMessage(object)))
    next
  }
  if (!is.data.frame(object) || !nrow(object)) {
    note(sprintf("%s is not a non-empty data frame", code))
    next
  }
  missing_cols <- setdiff(required, names(object))
  if (length(missing_cols)) {
    note(sprintf("%s missing schema columns: %s", code, paste(missing_cols, collapse = ",")))
    next
  }
  if (!inherits(object$collectDate, "Date")) note(sprintf("%s collectDate is not Date", code))
  if (!all(object$siteID == code, na.rm = TRUE)) note(sprintf("%s contains another siteID", code))
  if (!all(object$record_type %in% c("catch", "effort"))) note(sprintf("%s has invalid record_type", code))

  anchors <- object[object$record_type == "effort", , drop = FALSE]
  catches <- object[object$record_type == "catch", , drop = FALSE]
  if (!nrow(anchors)) note(sprintf("%s has no explicit effort anchors", code))
  if (any(!anchors$sampled_opportunity %in% TRUE) ||
      any(!is.finite(anchors$trapnights) | anchors$trapnights <= 0) ||
      any(!is.finite(anchors$traps_sampled) | anchors$traps_sampled <= 0) ||
      any(!is.finite(anchors$effort_records) | anchors$effort_records <= 0) ||
      any(anchors$individualCount != 0, na.rm = TRUE) ||
      any(!is.na(anchors$scientificName)) ||
      any(anchors$effort_status != "valid_sample_collected"))
    note(sprintf("%s has malformed effort anchors", code))
  anchor_key <- paste(anchors$siteID, anchors$plotID, anchors$collectDate, sep = "|")
  if (anyDuplicated(anchor_key)) note(sprintf("%s has duplicate plot-bout effort anchors", code))

  if (nrow(catches)) {
    if (any(catches$sampled_opportunity %in% TRUE) ||
        any(!is.finite(catches$individualCount) | catches$individualCount <= 0) ||
        any(is.na(catches$scientificName) | !nzchar(catches$scientificName)))
      note(sprintf("%s has malformed catch rows", code))
    catch_key <- paste(catches$siteID, catches$plotID, catches$collectDate, sep = "|")
    unmatched <- catches$effort_status != "valid_sample_collected" | !(catch_key %in% anchor_key)
    if (any(unmatched)) note(sprintf("%s has %d catch rows without a valid opportunity anchor", code, sum(unmatched)))
  }
  oracle[[code]] <- oracle_metrics(object)
  oracle_y[[code]] <- oracle_years(object)
  sort_ev[code] <- list(attr(object, "sort_evidence", exact = TRUE))
  bundle_rows[code] <- nrow(object)
  anchor_rows[code] <- nrow(anchors)
  catch_rows[code] <- nrow(catches)
}
cat(sprintf("bundles: %d files, %d rows, %d opportunity anchors, %d catch rows\n",
            length(site_files), sum(bundle_rows), sum(anchor_rows), sum(catch_rows)))

# ---- ceilings on what the long-deployment rule leaves out --------------------
# Measured on RELEASE-2026: 299 of 33,550 plot-bouts (0.9%) were left open more
# than 21 days, and 10 site-years have no rate: 8 for long deployments, and DSNY
# and OSBS 2013 with no carabid record in any plot-bout. A rise past these
# ceilings means the rule is catching normal bouts or NEON changed how it records
# trap days: stop and read the data before publishing. Provisional bounds, for
# the rung specialist (cara) to confirm.
LONG_BOUT_CEILING <- 0.02      # share of all plot-bouts
UNAVAILABLE_CEILING <- 0.05    # share of all site-years
if (length(oracle)) {
  n_long <- sum(vapply(oracle, function(o) unname(o[["long_bouts"]]), numeric(1)))
  n_pb <- sum(vapply(oracle, function(o) unname(o[["plot_bouts"]]), numeric(1)))
  oy <- do.call(rbind, lapply(names(oracle_y), function(code)
    if (is.null(oracle_y[[code]])) NULL else cbind(siteID = code, oracle_y[[code]])))
  n_sy <- if (is.null(oy)) 0L else nrow(oy)
  n_unav <- if (is.null(oy)) 0L else sum(oy$unavailable)
  if (n_pb > 0 && n_long / n_pb > LONG_BOUT_CEILING)
    note(sprintf("long deployments are %.1f%% of plot-bouts (%d of %d), above the %.0f%% ceiling",
                 100 * n_long / n_pb, n_long, n_pb, 100 * LONG_BOUT_CEILING))
  if (n_sy > 0 && n_unav / n_sy > UNAVAILABLE_CEILING)
    note(sprintf("%d of %d site-years have no rate (%.1f%%), above the %.0f%% ceiling",
                 n_unav, n_sy, 100 * n_unav / n_sy, 100 * UNAVAILABLE_CEILING))
  cat(sprintf("long deployments: %d of %d plot-bouts (%.2f%%); site-years with no rate: %d of %d (%s)\n",
              n_long, n_pb, 100 * n_long / max(1, n_pb), n_unav, n_sy,
              if (n_unav) paste(sort(paste(oy$siteID[oy$unavailable], oy$year[oy$unavailable])), collapse = ", ") else "none"))
  # A list to read at each refresh, not a check: a new site-year here means
  # NEON published sampled traps with no carabid record in any of them, and
  # that year leaves every rate and every pooled number.
  norec <- if (is.null(oy)) character(0) else sort(paste(oy$siteID[oy$no_record], oy$year[oy$no_record]))
  cat(sprintf("site-years with no ground beetle record in any trap: %d (%s); listed, not a failure\n",
              length(norec), if (length(norec)) paste(norec, collapse = ", ") else "none"))
}

# ---- the sort record of each collected trap (printed, never a failure) --------
# Bundle schema 2 carries it (R/helpers.R beetle_sort_evidence(), lead decision
# 2026-12-09, Phase A); no number checked above reads it.
tryCatch({
  source("scripts/sort_review.R")
  writeLines(sort_review_lines(sort_review_collect(sort_ev, names(oracle))))
}, error = function(e) cat(sprintf("sort record review not printed: %s\n", conditionMessage(e))))

precomputed <- tryCatch(readRDS("data/precomputed.rds"), error = function(e) e)
if (inherits(precomputed, "error") || !is.list(precomputed)) {
  note("data/precomputed.rds is missing, unreadable, or not a list")
} else {
  for (name in c("site_index", "ordination", "indicators", "species_sites")) {
    value <- precomputed[[name]]
    if (is.null(value) || !is.data.frame(value) || !nrow(value))
      note(sprintf("precomputed index %s is absent or empty", name))
  }
  if (is.data.frame(precomputed$site_index)) {
    si <- precomputed$site_index
    got <- sort(unique(as.character(si$site)))
    if (!identical(got, expected_sites))
      note(sprintf("precomputed site_index does not match the site roster: missing=[%s] extra=[%s]",
                   paste(setdiff(expected_sites, got), collapse = ","),
                   paste(setdiff(got, expected_sites), collapse = ",")))
    checked <- 0L
    for (code in names(oracle)) {
      row <- si[as.character(si$site) == code, , drop = FALSE]
      if (nrow(row) != 1L) {
        note(sprintf("oracle: %s has %d site_index rows (expected 1)", code, nrow(row)))
        next
      }
      want <- oracle[[code]]
      for (metric in c("individuals", "richness", "years")) {
        have <- suppressWarnings(as.numeric(row[[metric]]))
        if (length(have) != 1L || is.na(have) || have != unname(want[[metric]]))
          note(sprintf("oracle: %s %s mismatch: site_index=%s, recomputed=%s",
                       code, metric, format(have), format(unname(want[[metric]]))))
      }
      if (!all(c("trapnights", "trapnights_rate", "cpn") %in% names(row))) {
        note(sprintf("oracle: %s site_index lacks trapnights/trapnights_rate/cpn columns (rebuild data/precomputed.rds)", code))
      } else {
        have_tr <- suppressWarnings(as.numeric(row$trapnights_rate))
        want_tr <- unname(want[["trapnights_rate"]])
        if (length(have_tr) != 1L || !identical(is.na(have_tr), is.na(want_tr)) ||
            (!is.na(want_tr) && have_tr != want_tr))
          note(sprintf("oracle: %s trapnights_rate mismatch: site_index=%s, recomputed=%s",
                       code, format(have_tr), format(want_tr)))
        have_tn <- suppressWarnings(as.numeric(row$trapnights))
        want_tn <- unname(want[["trapnights"]])
        if (length(have_tn) != 1L || !identical(is.na(have_tn), is.na(want_tn)) ||
            (!is.na(want_tn) && have_tn != want_tn))
          note(sprintf("oracle: %s trapnights mismatch: site_index=%s, recomputed=%s",
                       code, format(have_tn), format(want_tn)))
        have_cpn <- suppressWarnings(as.numeric(row$cpn))
        want_cpn <- unname(want[["cpn"]])
        if (length(have_cpn) != 1L || !identical(is.na(have_cpn), is.na(want_cpn)) ||
            (!is.na(want_cpn) && abs(have_cpn - want_cpn) > 1e-9))
          note(sprintf("oracle: %s cpn mismatch: site_index=%s, recomputed=%s",
                       code, format(have_cpn, digits = 12), format(want_cpn, digits = 12)))
      }
      checked <- checked + 1L
    }
    cat(sprintf("oracle: recomputed individuals, richness, years, trap-nights and cpn for %d site(s)\n", checked))
  }
  # effort by site-year: the table behind the trend's thin and no-rate years
  sy_tab <- precomputed$site_years
  if (is.null(sy_tab) || !is.data.frame(sy_tab) || !nrow(sy_tab)) {
    note("precomputed index site_years is absent or empty (rebuild data/precomputed.rds)")
  } else {
    sy_bad <- 0L
    for (code in names(oracle_y)) {
      want <- oracle_y[[code]]; if (is.null(want)) next
      have <- sy_tab[as.character(sy_tab$siteID) == code, , drop = FALSE]
      have <- have[order(have$year), , drop = FALSE]
      ok <- nrow(have) == nrow(want) && all(have$year == want$year) &&
        isTRUE(all.equal(as.numeric(have$trapnights_all), want$trapnights_all)) &&
        isTRUE(all.equal(as.numeric(have$trapnights), want$trapnights)) &&
        all(as.integer(have$long_bouts) == want$long_bouts) &&
        isTRUE(all.equal(as.numeric(have$individuals), want$individuals)) &&
        identical(as.logical(have$no_record), want$no_record) &&
        identical(is.na(as.numeric(have$cpn)), is.na(want$cpn)) &&
        all(abs(as.numeric(have$cpn) - want$cpn) <= 1e-9, na.rm = TRUE) &&
        identical(as.logical(have$unavailable), want$unavailable) &&
        identical(as.logical(have$thin), want$thin)
      if (!isTRUE(ok)) {
        sy_bad <- sy_bad + 1L
        note(sprintf("oracle: %s site_years (effort, long deployments, thin or no-rate years) differ from a recount", code))
      }
    }
    cat(sprintf("oracle: site-year effort and thin flags recounted for %d site(s), %d mismatched\n",
                length(oracle_y), sy_bad))
  }
}

# ---- the Atlas feed: data/annual_signals.rds ------------------------------------
signals <- tryCatch(readRDS("data/annual_signals.rds"), error = function(e) e)
sig_cols <- c("site", "year", "signal", "value", "unit", "effort", "effort_unit", "thin", "note")
if (inherits(signals, "error") || !is.data.frame(signals) || !nrow(signals)) {
  note("data/annual_signals.rds is missing, unreadable or empty (run scripts/build_annual_signals.R)")
} else if (!identical(names(signals), sig_cols)) {
  note(sprintf("data/annual_signals.rds columns are [%s], expected [%s]",
               paste(names(signals), collapse = ","), paste(sig_cols, collapse = ",")))
} else {
  if (!identical(attr(signals, "contract"), "neon-annual-signals-v1"))
    note("data/annual_signals.rds does not carry contract = neon-annual-signals-v1")
  if (anyNA(signals[c("site", "year", "signal", "unit", "effort_unit", "thin", "note")]))
    note("data/annual_signals.rds has NA outside the value column")
  if (!setequal(unique(signals$signal), c("beetle_activity", "beetle_richness_rare")))
    note("data/annual_signals.rds signals are not exactly beetle_activity and beetle_richness_rare")
  if (!all(signals$effort_unit == "trap-nights")) note("data/annual_signals.rds effort_unit is not trap-nights")
  if (any(signals$value < 0, na.rm = TRUE)) note("data/annual_signals.rds has a negative value")
  rr <- signals[signals$signal == "beetle_richness_rare", , drop = FALSE]
  if (any(rr$value > ORACLE_RAREFY_N, na.rm = TRUE)) note("data/annual_signals.rds rarefied richness exceeds 50")
  if (!identical(sort(unique(as.character(signals$site))), sort(names(oracle_y))))
    note("data/annual_signals.rds does not cover exactly the bundled sites")
  sig_bad <- 0L; sig_n <- 0L
  for (code in names(oracle_y)) {
    want <- oracle_y[[code]]; if (is.null(want)) next
    for (sg in c("beetle_activity", "beetle_richness_rare")) {
      have <- signals[signals$site == code & signals$signal == sg, , drop = FALSE]
      have <- have[order(have$year), , drop = FALSE]
      wv <- if (sg == "beetle_activity") want$cpn else want$rare50
      # A partial season names its missed core months, and where it is thin
      # for that the share of the usual season missed; no other row says
      # "partial season".
      part <- want$season_partial %in% TRUE
      named <- grepl("partial season: no ", have$note, fixed = TRUE)
      said <- vapply(which(part), function(i) grepl(paste0("partial season: no ", want$season_missed[i], " bout",
        if (want$season_thin[i]) sprintf("; %.0f%% of the usual season's trap-nights missed", 100 * want$season_share[i]) else ""),
        have$note[i], fixed = TRUE), logical(1))
      ok <- nrow(have) == nrow(want) && all(have$year == want$year) &&
        identical(is.na(have$value), is.na(wv)) &&
        all(abs(have$value - wv) <= 1e-6, na.rm = TRUE) &&
        isTRUE(all.equal(as.numeric(have$effort), want$trapnights)) &&
        identical(as.logical(have$thin), want$thin | want$season_thin | is.na(wv)) &&   # an NA value is thin
        all(nzchar(have$note[have$thin])) &&
        identical(named, part) && all(said)
      sig_n <- sig_n + 1L
      if (!isTRUE(ok)) {
        sig_bad <- sig_bad + 1L
        note(sprintf("oracle: %s %s in data/annual_signals.rds differs from a recount", code, sg))
      }
    }
  }
  cat(sprintf("oracle: annual signals recounted for %d site x signal series, %d mismatched; %d rows, %d thin site-years\n",
              sig_n, sig_bad, nrow(signals), sum(signals$thin & signals$signal == "beetle_activity")))
  # A list to read at each refresh, not a check: the partial seasons the feed
  # marks thin.
  if (length(oracle_y)) {
    oy_s <- do.call(rbind, lapply(names(oracle_y), function(code)
      if (is.null(oracle_y[[code]])) NULL else cbind(siteID = code, oracle_y[[code]])))
    st <- oy_s$season_thin & !oy_s$thin
    cat(sprintf("partial seasons: %d site-years with a rate lack a core month (%d more have no rate and are not judged); thin for that alone: %d (%s)\n",
                sum(oy_s$season_partial %in% TRUE), sum(oy_s$unavailable & nzchar(oy_s$season_missed)), sum(st),
                if (any(st)) paste(sort(paste(oy_s$siteID[st], oy_s$year[st])), collapse = ", ") else "none"))
  }
}

# ---- release identity ---------------------------------------------------------
rel <- tryCatch(readRDS("data/release.rds"), error = function(e) e)
if (inherits(rel, "error") || !is.list(rel)) {
  note("data/release.rds is missing or unreadable (run scripts/record_release.R)")
} else {
  bundle_dates <- unlist(lapply(site_files, function(f) {
    d <- tryCatch(readRDS(f)$collectDate, error = function(e) NULL)
    if (is.null(d)) return(NULL)
    as.character(max(as.Date(substr(as.character(d), 1, 10)), na.rm = TRUE))
  }))
  max_date <- if (length(bundle_dates)) max(bundle_dates) else NA_character_
  if (!is.character(rel$release) || !grepl("^RELEASE-[0-9]{4}$", rel$release %||% ""))
    note("data/release.rds release is not of the form RELEASE-YYYY")
  if (!is.character(rel$doi) || !startsWith(rel$doi %||% "", "https://doi.org/10.48443/"))
    note("data/release.rds doi does not start with https://doi.org/10.48443/")
  if (!identical(rel$provisional_included, FALSE))
    note("data/release.rds provisional_included is not FALSE")
  if (!identical(as.character(rel$data_through %||% ""), as.character(max_date)))
    note(sprintf("data/release.rds data_through=%s but the bundles end %s",
                 as.character(rel$data_through %||% "NA"), max_date))
  if (!identical(as.integer(rel$n_sites %||% NA), length(site_files)))
    note(sprintf("data/release.rds n_sites=%s but data/sites has %d bundles",
                 as.character(rel$n_sites %||% "NA"), length(site_files)))
  cat(sprintf("release: %s (%s), data through %s, %s sites\n",
              rel$release %||% "?", rel$doi %||% "?", rel$data_through %||% "?",
              as.character(rel$n_sites %||% "?")))
}

search <- tryCatch(readRDS("data/search_index.rds"), error = function(e) e)
if (inherits(search, "error") || !is.list(search) ||
    is.null(search$taxa) || !is.data.frame(search$taxa) || !nrow(search$taxa))
  note("data/search_index.rds is missing, unreadable, or has no taxa table")
if (!inherits(search, "error") && is.list(search) &&
    !identical(search$built, NA_character_))
  note("data/search_index.rds embeds an unreviewed or nondeterministic build time")

# The range map (precomputed species_sites) and the search index divide by the
# same pooled trap-nights as the site rate: the trapnights_rate recounted above.
if (length(oracle)) {
  pooled_tn <- vapply(oracle, function(o) unname(o[["trapnights_rate"]]), numeric(1))
  # An absent table is reported above; here only a table that is present.
  pooled_bad <- function(tab) {
    if (!is.data.frame(tab) || !nrow(tab) || !all(c("siteID", "trapnights") %in% names(tab))) return(character(0))
    s <- as.character(tab$siteID); have <- suppressWarnings(as.numeric(tab$trapnights))
    want <- unname(pooled_tn[s])
    bad <- is.na(want) != is.na(have) | (!is.na(want) & !is.na(have) & abs(have - want) > 1e-9)
    sort(unique(s[bad]))
  }
  tabs <- list(species_sites = if (!inherits(precomputed, "error") && is.list(precomputed)) precomputed$species_sites,
               search_taxa = if (!inherits(search, "error") && is.list(search)) search$taxa)
  for (nm in names(tabs)) {
    bad <- pooled_bad(tabs[[nm]])
    if (length(bad)) note(sprintf("oracle: %s trap-nights differ from the pooled recount at [%s]", nm, paste(bad, collapse = ",")))
  }
  cat(sprintf("oracle: pooled trap-nights of species_sites and the search index checked against %d site recount(s)\n",
              length(pooled_tn)))
}

R_PLATFORM <- "4.5.2"
RSPM <- "https://packagemanager.posit.co/cran/__linux__/jammy/2026-07-15"
RUNTIME <- c(
  "shiny", "bslib", "bsicons", "dplyr", "tidyr", "tibble", "plotly",
  "leaflet", "DT", "shinyjs", "shinycssloaders", "RColorBrewer",
  "htmltools", "ggplot2"
)
GEO <- c(
  terra = "1.8-50", sf = "1.1-1", s2 = "1.1.11", units = "1.0-1",
  wk = "0.9.5", classInt = "0.4-11", raster = "3.6-32", sp = "2.2-1"
)
GEO_URLS <- c(
  terra = "https://cran.r-project.org/src/contrib/Archive/terra/terra_1.8-50.tar.gz",
  sf = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/sf_1.1-1.tar.gz",
  s2 = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/s2_1.1.11.tar.gz",
  units = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/units_1.0-1.tar.gz",
  wk = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/wk_0.9.5.tar.gz",
  classInt = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/classInt_0.4-11.tar.gz",
  raster = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/raster_3.6-32.tar.gz",
  sp = "https://packagemanager.posit.co/cran/2026-07-15/src/contrib/sp_2.2-1.tar.gz"
)

manifest <- tryCatch(jsonlite::fromJSON("manifest.json", simplifyVector = FALSE), error = function(e) e)
if (inherits(manifest, "error")) {
  note("manifest.json is missing or invalid JSON")
} else {
  files <- manifest$files
  if (is.null(files) || !length(files)) {
    note("manifest lists no files")
  } else {
    missing <- names(files)[!file.exists(names(files))]
    if (length(missing)) note(sprintf("manifest references %d missing files", length(missing)))
    present <- setdiff(names(files), missing)
    mismatch <- vapply(present, function(path) {
      expected <- tolower(as.character(files[[path]]$checksum %||% ""))
      actual <- tolower(unname(tools::md5sum(path)))
      !nzchar(expected) || !identical(expected, actual)
    }, logical(1))
    if (any(mismatch))
      note(sprintf("manifest checksum mismatch for %d files: %s", sum(mismatch),
                   paste(utils::head(present[mismatch], 12), collapse = ",")))
  }
  packages <- manifest$packages
  keys <- names(packages)
  if (!identical(as.character(manifest$platform %||% ""), R_PLATFORM))
    note(sprintf("manifest platform is not %s", R_PLATFORM))
  if (length(setdiff(RUNTIME, keys))) note("manifest lacks required runtime packages")
  if (length(intersect(c("neonUtilities", "arrow"), keys))) note("manifest contains live-fetch-only packages")
  for (pkg in keys) {
    item <- packages[[pkg]]
    version <- as.character(item$description$Version %||% "")
    declared <- as.character(item$description$Package %||% "")
    repo <- as.character(item$Repository %||% "")
    source <- as.character(item$Source %||% "")
    if (!nzchar(version) || !identical(declared, pkg) || !identical(source, "CRAN"))
      note(sprintf("manifest identity invalid for %s", pkg))
    if (pkg %in% names(GEO)) {
      expected_ref <- paste0("url::", unname(GEO_URLS[[pkg]]))
      if (!identical(version, unname(GEO[[pkg]])) ||
          !identical(repo, "https://cran.r-project.org") ||
          !identical(as.character(item$description$RemoteType %||% ""), "url") ||
          !identical(as.character(item$description$RemotePkgRef %||% ""), expected_ref) ||
          nzchar(as.character(item$description$Built %||% "")))
        note(sprintf("manifest geospatial provenance invalid for %s", pkg))
    } else if (!identical(repo, RSPM)) note(sprintf("manifest repository invalid for %s", pkg))
  }
  for (pkg in names(GEO)) if (!pkg %in% keys) note(sprintf("manifest missing geospatial package %s", pkg))
}

if (length(problems)) {
  for (problem in unique(problems)) cat(sprintf("::error title=Ground Beetle verification::%s\n", problem))
  stop(sprintf("Ground Beetle verification FAILED with %d problem(s)", length(unique(problems))), call. = FALSE)
}
cat("OK: Ground Beetle bundles, opportunities, indexes, and manifest passed.\n")
