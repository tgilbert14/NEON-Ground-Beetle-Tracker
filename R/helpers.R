# ---------------------------------------------------------------------------
# helpers.R — the analytical engine for the NEON Ground Beetle Tracker
#
# Pure(ish) functions that turn a NEON ground-beetle (carabid) long table —
# catch rows plus one explicit effort-opportunity row per site / plot / bout —
# into the metrics that power the app: community
# composition, Hill-number diversity, individual-based rarefaction, species
# accumulation across bouts, and seasonal activity.
#
# Defensive throughout: NEON tables carry NAs, morphospecies, and uneven
# effort, so every function guards against empty / all-NA inputs and always
# normalises abundance to catch-per-trap-night where effort matters.
# ---------------------------------------------------------------------------

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

# ---------------------------------------------------------------------------
# QA/QC: is a scientificName resolved to SPECIES level?
#
# NEON beetle records are not all named to species: many are left at genus
# ("Bembidion sp."), family ("Carabidae"), or as ambiguous "A/B" calls. Counting
# each of those as if it were its own species inflates richness and diversity
# (a real foot-gun — the same mistake over-counted small-mammal taxa in an
# earlier app). So we flag species-level rows once, here, and let richness-type
# metrics use only those, while abundance keeps every beetle actually caught.
# A species-level name is a binomial: "Genus species" (epithet lowercase), and
# is not a "sp./spp./cf./aff." placeholder nor a family/subfamily/tribe name.
#
# Merge rule (species key, 2026-10-21): the flag alone is not enough, because NEON
# publishes one species under several names. clean_beetle() therefore also
# normalises the key every downstream table groups on (scientificName):
#   - species and subspecies names collapse to the bare binomial and subgenus tags
#     are stripped, so "Pterostichus (Morphnosoma) melanarius melanarius" and
#     "Pterostichus melanarius" are one species (two non-nominal subspecies of the
#     same species also merge into one);
#   - a speciesGroup call ("Harpalus pensylvanicus/texanus") counts as one species
#     only when no member binomial was caught at the site as species/subspecies;
#     otherwise its species_level is FALSE and it stays in total abundance only.
# The published name is kept in scientificName_verbatim; taxonID is unchanged.
# Ref: NEON ground-beetle design, Hoekman et al. 2017, Ecosphere 8(4):e01744.
is_species_level <- function(name) {
  n <- trimws(as.character(name))
  n <- gsub("\\s*\\([^)]*\\)\\s*", " ", n)                  # drop subgenus "(Hypherpes)"
  n <- trimws(gsub("\\s+", " ", n))
  ok <- !is.na(n) & nzchar(n)
  binomial <- grepl("^[A-Z][a-z]+ [a-z][a-z]+", n)          # Genus species…
  placeholder <- grepl("\\b(sp|spp|cf|aff|nr|gen|indet)\\.?\\b", n, ignore.case = TRUE)
  higher <- grepl("(idae|inae|ini)$", n)                    # family/subfamily/tribe
  ambiguous <- grepl("/", n)                                # "Amara/Curtonotus" calls
  ok & binomial & !placeholder & !higher & !ambiguous
}

# Decide, per row, whether an ID is resolved to species. Prefer NEON's authoritative
# `taxonRank` (the robust discriminator the real bundle now carries from the expert
# table) and fall back to the scientific-name test when rank is missing (e.g. the
# demo CSV). Mirrors species_level_only() in the small-mammal app. This is the
# first pass only: normalise_species_keys() then merges subspecies into their
# species and demotes species-group calls that have a member present at the site.
resolved_to_species <- function(rank, name) {
  name_ok <- is_species_level(name)
  if (is.null(rank)) return(name_ok)
  rank <- as.character(rank)
  known <- !is.na(rank) & nzchar(rank)
  ifelse(known, rank %in% c("species", "subspecies", "speciesGroup"), name_ok)
}

# Collapse a species- or subspecies-level name to its bare binomial: drop any
# subgenus tag "(Morphnosoma)", squish whitespace, and keep "Genus epithet" only,
# so "Pterostichus (Morphnosoma) melanarius melanarius" -> "Pterostichus melanarius".
# Names that do not look like a binomial are returned with only the subgenus
# tag and extra whitespace removed.
species_binomial <- function(name) {
  x <- as.character(name)
  x <- gsub("\\s*\\([^)]*\\)\\s*", " ", x)
  x <- trimws(gsub("\\s+", " ", x))
  sub("^([A-Z][a-z]+ [a-z][a-z-]+).*$", "\\1", x)
}

# Member binomials of a species-group call. NEON writes these as
# "Genus epithet1/epithet2" (possibly with more members, or with a full binomial
# after a slash), and occasionally as "Genus epithet group", named after one
# member; returns the member binomials for ONE name.
species_group_members <- function(name) {
  x <- species_binomial_clean(name)
  if (is.na(x) || !nzchar(x)) return(character(0))
  # "Amara cupreolata group": a group named after one member species
  if (!grepl("/", x)) {
    if (!grepl("\\s(group|complex)$", x, ignore.case = TRUE)) return(character(0))
    m <- species_binomial(sub("\\s(group|complex)$", "", x, ignore.case = TRUE))
    return(m[grepl("^[A-Z][a-z]+ [a-z][a-z-]+$", m)])
  }
  parts <- trimws(strsplit(x, "/", fixed = TRUE)[[1]])
  parts <- parts[nzchar(parts)]
  if (!length(parts)) return(character(0))
  genus <- sub(" .*$", "", parts[1])
  out <- vapply(seq_along(parts), function(i) {
    p <- parts[i]
    if (i == 1L || grepl(" ", p)) species_binomial(p) else species_binomial(paste(genus, p))
  }, character(1))
  unique(out[grepl("^[A-Z][a-z]+ [a-z][a-z-]+$", out)])
}

# Subgenus/whitespace clean without truncating to the binomial (used before a
# species-group name is split on "/").
species_binomial_clean <- function(name) {
  x <- gsub("\\s*\\([^)]*\\)\\s*", " ", as.character(name))
  trimws(gsub("\\s+", " ", x))
}

# Apply the species merge rule to ONE site's cleaned table (clean_beetle()):
#  1. species/subspecies catch rows (or rank-missing rows that passed the name
#     test) are renamed to their binomial, so subspecies and subgenus variants
#     merge into one species;
#  2. a speciesGroup call stays a countable species only when none of its member
#     binomials was caught at the site as a species/subspecies; otherwise its
#     species_level is set FALSE (it still counts toward total abundance).
# taxonID, scientificName_verbatim and effort rows are left untouched.
normalise_species_keys <- function(d) {
  if (is.null(d) || !nrow(d)) return(d)
  rank <- as.character(d$taxonRank)
  catch <- d$record_type == "catch" & !is.na(d$scientificName)
  rank_known <- !is.na(rank) & nzchar(rank)
  sp_rows <- catch & d$species_level %in% TRUE &
    ((rank_known & rank %in% c("species", "subspecies")) | !rank_known)
  sp_rows <- sp_rows %in% TRUE
  if (any(sp_rows)) d$scientificName[sp_rows] <- species_binomial(d$scientificName[sp_rows])
  grp_rows <- which((catch & rank_known & rank == "speciesGroup") %in% TRUE)
  if (length(grp_rows)) {
    present <- unique(d$scientificName[sp_rows])
    for (i in grp_rows) {
      if (any(species_group_members(d$scientificName[i]) %in% present))
        d$species_level[i] <- FALSE
    }
  }
  d
}

# Keep only species-level rows (for richness, diversity, ordination, indicators).
species_only <- function(d) {
  if (is.null(d) || !nrow(d)) return(d)
  flag <- if ("species_level" %in% names(d)) d$species_level
          else resolved_to_species(if ("taxonRank" %in% names(d)) d$taxonRank else NULL,
                                    d$scientificName)
  d[flag %in% TRUE, , drop = FALSE]
}

# Outcome rows and effort-opportunity rows travel together in the bundle. Keeping
# them visibly distinct lets denominators include sampled zero-carabid bouts without
# inventing a taxon or letting the anchor row enter richness/composition.
beetle_catches <- function(d) {
  if (is.null(d) || !nrow(d)) return(d)
  is_catch <- if ("record_type" %in% names(d)) d$record_type == "catch" else rep(TRUE, nrow(d))
  d[is_catch %in% TRUE & !is.na(d$individualCount) & d$individualCount > 0 &
      !is.na(d$scientificName) & nzchar(d$scientificName), , drop = FALSE]
}

beetle_effort_rows <- function(d) {
  if (is.null(d) || !nrow(d) || !"record_type" %in% names(d)) return(d[0, , drop = FALSE])
  d[d$record_type == "effort" & is.finite(d$trapnights) & d$trapnights > 0, , drop = FALSE]
}

effort_opportunity_complete <- function(d) {
  !is.null(d) && nrow(d) > 0 && "record_type" %in% names(d) &&
    any(d$record_type == "effort", na.rm = TRUE)
}

# ---- long deployments and thin years ----------------------------------------
# A NEON pitfall bout is about two weeks: the median plot-bout in every year of
# the bundle ran 14 days per trap. In 2020 (COVID-19 limits) and at YELL in 2022
# (the June flood), and now and then elsewhere, traps stayed out for months, up
# to 245 days. Catch from those traps does not compare with a two-week bout, so a
# plot-bout whose mean days per trap (trapnights / traps_sampled) is above
# LONG_DEPLOYMENT_DAYS leaves every rate, numerator and denominator alike. It
# stays in the raw totals, the trap-night tile, the export and the QC flag.
LONG_DEPLOYMENT_DAYS <- 21
# A site-year with more than this share of its trap-nights in long plot-bouts has
# no comparable rate: the trend shows it as unavailable.
LONG_SHARE_UNAVAILABLE <- 0.5
# A site-year with fewer rate trap-nights than this share of the site's median
# year is thin: drawn grey, left out of trend fits, correlations and rankings.
THIN_EFFORT_SHARE <- 0.5
# A site-year in which no sampled plot-bout holds a carabid record is not a
# confirmed zero, so it has no rate (lead decision 2026-12-06, from the beetle
# specialist's review of the Atlas feed). The bundle keeps carabid sorting rows
# only, so it cannot tell traps that caught none from samples never sorted.
# RELEASE-2026: DSNY 2013 (68 plot-bouts) and OSBS 2013 (49), July to
# September, against 94 to 331 beetles in every later year at both sites. The
# rule is general and has no threshold: one record in one plot-bout keeps the
# year's rate. A year that already has no rate because of long deployments
# keeps that reason (YELL 2022 has no record either). beetle_plot_bouts() marks
# such a year's plot-bouts (no_record). beetle_site_years() reads the mark, and
# the trend, the PDF, the effort table, the dated notes and the Atlas feed read
# it from there. The pooled views (the site rate, monthly rates and heatmap,
# detection frequency, accumulation, indicator values, the season calendar and
# the precomputed and search indexes) leave those plot-bouts out through
# beetle_confirmed_plot_bouts() (a second lead decision, 2026-12-06).
NO_RECORD_REASON <- paste(
  "No ground beetle record in any trap this year, and the data cannot tell traps",
  "that caught none from samples never sorted, so this year has no rate")

days_per_trap <- function(trapnights, traps_sampled) {
  tn <- suppressWarnings(as.numeric(trapnights))
  ts <- suppressWarnings(as.numeric(traps_sampled))
  ok <- is.finite(tn) & is.finite(ts) & ts > 0
  out <- rep(NA_real_, length(tn))
  out[ok] <- tn[ok] / ts[ok]
  out
}

# TRUE for a plot-bout left open more than LONG_DEPLOYMENT_DAYS per trap. A row
# without a trap count (legacy or demo bundles) cannot be judged and stays FALSE.
long_deployment <- function(trapnights, traps_sampled) {
  dpt <- days_per_trap(trapnights, traps_sampled)
  is.finite(dpt) & dpt > LONG_DEPLOYMENT_DAYS
}

.plot_bout_key <- function(d) paste(d$siteID, d$plotID, as.character(d$collectDate), sep = "|")

# The no-record rule judges a site-year on all of its plot-bouts. A date window
# can cut a year before its first record or after its last, and the rows left
# in the window would then read as a year with no record. So filter_window()
# first marks every row with its site-year's answer on the whole table it is
# given (mark_record_years(), column RECORD_YEAR_MARK), and beetle_plot_bouts()
# keeps that answer wherever a row carries the mark. The mark travels with the
# rows through every later subset. Rows that never went through a window carry
# no mark, and the rule reads their own plot-bouts.
RECORD_YEAR_MARK <- "year_has_record"

# One row per sampled plot x bout: siteID, plotID, collectDate, trapnights,
# traps_sampled, year, mon, ym, days_per_trap, long, has_record, no_record. New
# bundles read the explicit effort anchors; legacy bundles fall back to the
# effort copied onto catch rows.
#   has_record  the plot-bout holds at least one carabid record
#   no_record   no sampled plot-bout of its site-year holds one (NO_RECORD_REASON);
#               on marked rows, the answer the whole table gave (RECORD_YEAR_MARK).
#               This is the one place the rule is written: beetle_site_years(),
#               beetle_confirmed_plot_bouts() and mark_record_years() read these
#               two columns.
beetle_plot_bouts <- function(d) {
  if (is.null(d) || !nrow(d) || !"trapnights" %in% names(d)) return(NULL)
  e <- if (effort_opportunity_complete(d)) beetle_effort_rows(d) else d
  if (!"siteID" %in% names(e)) e$siteID <- NA_character_
  if (!"traps_sampled" %in% names(e)) e$traps_sampled <- NA_integer_
  u <- data.frame(siteID = e$siteID, plotID = e$plotID, collectDate = e$collectDate,
                  trapnights = suppressWarnings(as.numeric(e$trapnights)),
                  traps_sampled = suppressWarnings(as.integer(e$traps_sampled)),
                  year_mark = if (RECORD_YEAR_MARK %in% names(e)) as.logical(e[[RECORD_YEAR_MARK]])
                              else rep(NA, nrow(e)),
                  stringsAsFactors = FALSE)
  u <- u[is.finite(u$trapnights) & u$trapnights > 0 & !is.na(u$collectDate), , drop = FALSE]
  u <- u[!duplicated(u[, c("siteID", "plotID", "collectDate", "trapnights")]), , drop = FALSE]
  if (!nrow(u)) return(NULL)
  dt <- as.Date(substr(as.character(u$collectDate), 1, 10))
  u$year <- as.integer(format(dt, "%Y"))
  u$mon <- as.integer(format(dt, "%m"))
  u$ym <- substr(as.character(dt), 1, 7)
  u$days_per_trap <- days_per_trap(u$trapnights, u$traps_sampled)
  u$long <- long_deployment(u$trapnights, u$traps_sampled)
  # Which plot-bouts hold any carabid record (long ones too), and the site-years
  # in which none does.
  ca <- beetle_catches(d)
  if (!is.null(ca) && nrow(ca) && !"siteID" %in% names(ca)) ca$siteID <- NA_character_
  u$has_record <- .plot_bout_key(u) %in%
    (if (!is.null(ca) && nrow(ca)) unique(.plot_bout_key(ca)) else character(0))
  site_year <- paste(u$siteID, u$year, sep = "|")
  u$no_record <- ifelse(is.na(u$year_mark), !(site_year %in% site_year[u$has_record]), !u$year_mark)
  u$year_mark <- NULL
  u
}

# Mark every row with whether its site-year holds a carabid record in this whole
# table (RECORD_YEAR_MARK), read from beetle_plot_bouts(). Call it on the site's
# whole loaded record; filter_window() does so before it cuts the rows.
mark_record_years <- function(d) {
  if (is.null(d) || !nrow(d)) return(d)
  if (RECORD_YEAR_MARK %in% names(d)) d[[RECORD_YEAR_MARK]] <- NULL
  pb <- beetle_plot_bouts(d)
  if (is.null(pb) || !nrow(pb)) return(d)
  with_record <- unique(paste(pb$siteID, pb$year, sep = "|")[!pb$no_record])
  sid <- if ("siteID" %in% names(d)) d$siteID else rep(NA_character_, nrow(d))
  yr <- as.integer(format(as.Date(substr(as.character(d$collectDate), 1, 10)), "%Y"))
  d[[RECORD_YEAR_MARK]] <- paste(sid, yr, sep = "|") %in% with_record
  d
}

# Filter a cleaned table to a [start, end] date window. The rows are marked on
# the whole table first (mark_record_years()), so a year the window cuts before
# its first record keeps its sampled plot-bouts as confirmed zeros. A table that
# already carries the mark keeps it: it came from a whole record.
filter_window <- function(d, start_date, end_date) {
  if (is.null(d) || !"date" %in% names(d)) return(d)
  if (nrow(d) && !RECORD_YEAR_MARK %in% names(d)) d <- mark_record_years(d)
  lo <- as.Date(start_date); hi <- as.Date(end_date)
  d[!is.na(d$date) & d$date >= lo & d$date <= hi, , drop = FALSE]
}

# The plot-bouts whose outcome is confirmed: every sampled plot-bout except
# those of a site-year with no carabid record in any plot-bout. A long
# deployment stays (its catch is real but not comparable); the pooled views
# that leave long deployments out read beetle_rate_plot_bouts() instead.
beetle_confirmed_plot_bouts <- function(d) {
  pb <- beetle_plot_bouts(d)
  if (is.null(pb)) return(NULL)
  pb[!pb$no_record, , drop = FALSE]
}

# The plot-bouts every rate is built on: confirmed, and not a long deployment.
beetle_rate_plot_bouts <- function(d) {
  pb <- beetle_confirmed_plot_bouts(d)
  if (is.null(pb)) return(NULL)
  pb[!pb$long, , drop = FALSE]
}

# Trap-nights behind every pooled rate (beetle_rate_plot_bouts(): long
# deployments and the plot-bouts of a year with no carabid record left out). The
# trap-night tile and the effort totals keep effort_trapnights(), which counts
# them all.
rate_trapnights <- function(d) {
  pb <- beetle_rate_plot_bouts(d)
  if (is.null(pb) || !nrow(pb)) return(NA_real_)
  sum(pb$trapnights)
}

beetle_effort_eligible_catches <- function(d) {
  complete <- effort_opportunity_complete(d)
  out <- beetle_catches(d)
  if (is.null(out) || !nrow(out)) return(out)
  keep <- is.finite(out$trapnights) & out$trapnights > 0
  if (complete && "effort_status" %in% names(out)) {
    keep <- keep & out$effort_status == "valid_sample_collected"
  }
  # Catch from a long deployment is not comparable with a two-week bout, so it
  # leaves every rate along with its trap-nights (LONG_DEPLOYMENT_DAYS).
  if ("traps_sampled" %in% names(out))
    keep <- keep & !long_deployment(out$trapnights, out$traps_sampled)
  if (complete) {
    pb <- beetle_plot_bouts(d)
    if (!is.null(pb) && any(pb$long))
      keep <- keep & !(.plot_bout_key(out) %in% .plot_bout_key(pb[pb$long, , drop = FALSE]))
  }
  out[keep %in% TRUE, , drop = FALSE]
}

# ---- effort by site-year -------------------------------------------------------
# One row per sampled year at one site: the effort the "How this site was
# sampled" table shows, the thin and unavailable flags the trend, the PDF and the
# Atlas feed (scripts/build_annual_signals.R) all read, and the rate behind them.
#   plots, traps_per_plot  median plots per bout and traps per plot-bout
#   bouts                  distinct collection dates
#   trapnights_all         every sampled plot-bout
#   trapnights             plot-bouts in the rate (no long deployments)
#   long_bouts, long_share long plot-bouts and their share of trapnights_all
#   individuals, cpn       eligible catch and catch per 100 trapnights (NA for a
#                          year with no record, below)
#   record_plot_bouts      sampled plot-bouts (long ones included) holding at
#                          least one carabid record
#   no_record              record_plot_bouts is 0: not a confirmed zero
#                          (NO_RECORD_REASON)
#   unavailable            no rate: long_share > LONG_SHARE_UNAVAILABLE, or
#                          no_record; `unavailable_why` is "long" or "no_record"
#                          (a long year keeps "long" when it has no record too)
#   thin                   unavailable, or trapnights under THIN_EFFORT_SHARE of
#                          the site's median year; `reason` says which
# The median year counts every sampled year's rate trap-nights, a year with no
# record included: its traps were set, so the thin floor does not move with it.
beetle_site_years <- function(d) {
  pb <- beetle_plot_bouts(d)
  if (is.null(pb) || !nrow(pb)) return(NULL)
  yrs <- sort(unique(pb$year))
  elig <- beetle_effort_eligible_catches(d)
  ey <- if (!is.null(elig) && nrow(elig))
    as.integer(format(as.Date(substr(as.character(elig$collectDate), 1, 10)), "%Y")) else integer(0)
  # has_record and no_record come from beetle_plot_bouts(), the one place the
  # no-record rule is written.
  rows <- lapply(yrs, function(y) {
    p <- pb[pb$year == y, , drop = FALSE]
    per_bout <- tapply(p$plotID, as.character(p$collectDate), function(x) length(unique(x)))
    tn_all <- sum(p$trapnights)
    tn_long <- sum(p$trapnights[p$long])
    tn <- tn_all - tn_long
    ind <- if (length(ey)) sum(elig$individualCount[ey == y], na.rm = TRUE) else 0
    data.frame(year = y,
               plots = as.integer(round(stats::median(per_bout))),
               traps_per_plot = if (all(is.na(p$traps_sampled))) NA_integer_
                                else as.integer(round(stats::median(p$traps_sampled, na.rm = TRUE))),
               bouts = length(unique(p$collectDate)),
               plot_bouts = nrow(p),
               trapnights_all = tn_all, trapnights = tn,
               long_bouts = sum(p$long), long_share = if (tn_all > 0) tn_long / tn_all else 0,
               max_days_per_trap = suppressWarnings(max(p$days_per_trap, na.rm = TRUE)),
               individuals = ind,
               cpn = if (tn > 0) 100 * ind / tn else NA_real_,
               record_plot_bouts = sum(p$has_record),
               no_record = all(p$no_record),
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  out$max_days_per_trap[!is.finite(out$max_days_per_trap)] <- NA_real_
  out$cpn[out$no_record] <- NA_real_
  long_unavailable <- out$long_share > LONG_SHARE_UNAVAILABLE
  out$unavailable <- long_unavailable | out$no_record
  out$unavailable_why <- ifelse(long_unavailable, "long", ifelse(out$no_record, "no_record", NA_character_))
  floor_tn <- THIN_EFFORT_SHARE * stats::median(out$trapnights)
  out$floor_trapnights <- floor_tn
  out$thin <- out$unavailable | out$trapnights < floor_tn
  out$reason <- ifelse(long_unavailable,
    sprintf("%.0f%% of trap-nights came from traps left open more than %d days", 100 * out$long_share, LONG_DEPLOYMENT_DAYS),
    ifelse(out$no_record, NO_RECORD_REASON,
    ifelse(out$thin,
      sprintf("%s trap-nights, under half this site's median year (%s)",
              formatC(round(out$trapnights), format = "d", big.mark = ","),
              formatC(round(2 * floor_tn), format = "d", big.mark = ",")),
      NA_character_)))
  tibble::as_tibble(out)
}

# ---- the season calendar and partial seasons ------------------------------------
# One calendar for every reading of a site's season: the trend's season check
# (annual_trend()) and the partial seasons of the Atlas feed
# (beetle_partial_season(), scripts/build_annual_signals.R). It counts the
# plot-bouts every rate reads (beetle_rate_plot_bouts()), so a long deployment and
# the plot-bouts of a year with no carabid record mark no month as sampled.
#   months  trap-nights by year and calendar month (year, mon, trapnights); a
#           month with none has no row
#   core    the calendar months with trap-nights in at least CORE_MONTH_SHARE of
#           the years in `months`
# NULL when no plot-bout is left to rate.
CORE_MONTH_SHARE <- 0.75
beetle_season_calendar <- function(d) {
  em <- beetle_rate_plot_bouts(d)
  if (is.null(em)) return(NULL)
  em <- em[!is.na(em$year), , drop = FALSE]
  if (!nrow(em)) return(NULL)
  mt <- stats::aggregate(list(trapnights = em$trapnights),
                         list(year = em$year, mon = em$mon), sum)
  n_yrs <- length(unique(mt$year))
  yrs_per_mon <- tapply(mt$year, mt$mon, function(x) length(unique(x)))
  list(months = mt,
       core = as.integer(names(yrs_per_mon)[yrs_per_mon >= CORE_MONTH_SHARE * n_yrs]))
}

# A partial season (lead decision 2026-12-15, from the beetle specialist's review
# of the Atlas feed). A sampled year is partial when it has no trap-nights in one
# or more core months of the season calendar (beetle_season_calendar()). The
# trend's season check leaves every partial year out of its refit; the Atlas feed
# marks one thin only when it missed at least THIN_EFFORT_SHARE of the usual
# season's trap-nights. Effort only: no catch enters either number.
#   season_share_missed  the usual trap-nights of the missed core months over the
#                        usual trap-nights of all core months. A month's usual is
#                        its median over the site's years that are not partial (a
#                        year that skipped the month counts 0). At a site where
#                        every judged year is partial, the median runs over every
#                        year in the calendar instead: each core month has
#                        trap-nights in at least three of those years in four, so
#                        the usual season is never 0. 0 for a full season.
#   season_thin          partial and season_share_missed >= THIN_EFFORT_SHARE
#   note                 "partial season: no Jun, Jul bout", and on a season_thin
#                        year "; 68% of the usual season's trap-nights missed"
#                        after it; "" for a full season
# One row per year of `sy` (beetle_site_years(d), computed when NULL). A year with
# no rate (`unavailable`: long deployments, or no carabid record) is not judged,
# as the trend's season check does not judge it: partial, the share and
# season_thin are NA, the note is "", and the year keeps the reason it already
# has. Its plot-bouts were set (or long), so "no bout" would not be true of it.
# A site with no core month has no partial year.
beetle_partial_season <- function(d, sy = NULL) {
  if (is.null(sy)) sy <- beetle_site_years(d)
  if (is.null(sy) || !nrow(sy)) return(NULL)
  yrs <- as.integer(sy$year)
  judged <- !(sy$unavailable %in% TRUE)
  cal <- beetle_season_calendar(d)
  mt <- if (is.null(cal)) data.frame(year = integer(0), mon = integer(0), trapnights = numeric(0)) else cal$months
  core <- if (is.null(cal)) integer(0) else sort(cal$core)
  missed <- lapply(yrs, function(y) setdiff(core, mt$mon[mt$year == y]))
  partial <- lengths(missed) > 0L
  partial[!judged] <- NA
  base <- yrs[partial %in% FALSE]
  if (!length(base)) base <- sort(unique(mt$year))
  usual <- vapply(core, function(mo) stats::median(vapply(base, function(y)
    sum(mt$trapnights[mt$year == y & mt$mon == mo]), numeric(1))), numeric(1))
  share <- vapply(seq_along(yrs), function(i)
    if (is.na(partial[i])) NA_real_
    else if (!partial[i]) 0
    else sum(usual[core %in% missed[[i]]]) / sum(usual), numeric(1))
  season_thin <- partial & share >= THIN_EFFORT_SHARE
  note <- ifelse(partial %in% TRUE,
    paste0("partial season: no ", vapply(missed, function(m) paste(month.abb[m], collapse = ", "), ""),
           " bout",
           ifelse(season_thin %in% TRUE,
                  sprintf("; %.0f%% of the usual season's trap-nights missed", 100 * share), "")),
    "")
  out <- data.frame(year = yrs, partial = partial,
                    months_missed = ifelse(is.na(partial), NA_character_,
                      vapply(missed, function(m) paste(month.abb[m], collapse = ", "), "")),
                    season_share_missed = share, season_thin = season_thin, note = note,
                    stringsAsFactors = FALSE)
  attr(out, "core") <- core
  out
}

# The 2023 plot subset (scripts/precompute.R stores it per site). Over 2017 to
# 2022, the rate on the plots NEON kept for 2023 divided by the rate on every
# plot sampled. 1 means the kept plots were typical; 0.53 means they caught about
# half the site's rate, so the 2023 value reads low for that reason alone.
kept_plot_ratio <- function(d, years = 2017:2022, kept_year = 2023L) {
  pb <- beetle_rate_plot_bouts(d)
  if (is.null(pb) || !nrow(pb)) return(NA_real_)
  kept <- unique(pb$plotID[pb$year == kept_year])
  base <- pb[pb$year %in% years, , drop = FALSE]
  if (!length(kept) || !nrow(base) || !any(base$plotID %in% kept)) return(NA_real_)
  elig <- beetle_effort_eligible_catches(d)
  if (is.null(elig)) elig <- d[0, , drop = FALSE]
  ey <- as.integer(format(as.Date(substr(as.character(elig$collectDate), 1, 10)), "%Y"))
  eb <- elig[ey %in% years, , drop = FALSE]
  rate <- function(plots) {
    tn <- sum(base$trapnights[base$plotID %in% plots])
    if (tn <= 0) return(NA_real_)
    100 * sum(eb$individualCount[eb$plotID %in% plots], na.rm = TRUE) / tn
  }
  r_all <- rate(unique(base$plotID)); r_kept <- rate(kept)
  if (!is.finite(r_all) || r_all <= 0 || !is.finite(r_kept)) return(NA_real_)
  structure(r_kept / r_all, n_kept = length(kept))
}
KEPT_RATIO_BAND <- c(0.8, 1.25)   # outside this band the 2023 note appears

# Every column of an assembled site table as a plain base vector: the step
# scripts/refresh_data.R takes before it writes a bundle, and the one a live
# download takes before it is read (fetch_neon_beetles() in global.R), so a site
# is cleaned the same way however it arrives. assemble_beetles() returns
# arrow/ALTREP-backed columns: a cold readRDS() + bulk access (nrow/names) on
# those deferred-string columns segfaults a vanilla Rscript (exit 139), and
# `col[seq_along(col)]` does NOT force a deferred string; it stays an ALTREP
# promise. Coerce by TYPE: as.character() collapses every string column to a real
# CHARSXP vector, as.Date() gives collectDate a true Date class whatever class it
# arrives in, and as.numeric() realizes the count/effort columns. The sort
# record's attributes are the refresh's to carry; clean_beetle() drops them.
beetle_plain_columns <- function(d) {
  if (is.null(d)) return(NULL)
  num_cols <- intersect(c("individualCount", "trapnights", "traps_sampled",
                          "effort_records"), names(d))
  for (nm in names(d)) {
    col <- d[[nm]]
    d[[nm]] <-
      if (nm == "collectDate") as.Date(substr(as.character(col), 1, 10))
      else if (nm %in% num_cols) as.numeric(as.character(col))
      else if (is.character(col) || is.factor(col)) as.character(col)
      else col[seq_along(col)]
  }
  tibble::as_tibble(d)
}

# Normalise a raw/bundled beetle table into the columns the app leans on.
clean_beetle <- function(d) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  d <- tibble::as_tibble(d)
  # The sort record stays with the bundle file (bundle schema 2). The table the
  # app computes on does not carry it, so no subset (a QC flag's rows) copies it.
  attr(d, "sort_evidence") <- NULL
  attr(d, "bundle_schema") <- NULL
  need <- c("siteID", "plotID", "collectDate", "taxonID", "scientificName",
            "taxonRank", "individualCount", "trapnights", "record_type",
            "traps_sampled", "effort_records", "effort_status")
  for (col in need) if (!col %in% names(d)) d[[col]] <- NA
  if (all(is.na(d$record_type))) d$record_type <- "catch"  # legacy/demo bundle
  d$individualCount <- suppressWarnings(as.numeric(d$individualCount))
  d$trapnights      <- suppressWarnings(as.numeric(d$trapnights))
  d$traps_sampled   <- suppressWarnings(as.integer(d$traps_sampled))
  d$effort_records  <- suppressWarnings(as.integer(d$effort_records))
  d$date <- as.Date(substr(as.character(d$collectDate), 1, 10))
  d$year <- as.integer(format(d$date, "%Y"))
  d$ym   <- substr(as.character(d$date), 1, 7)
  d$mon  <- as.integer(format(d$date, "%m"))
  # Catch rows require a positive count and a taxon. Effort anchors require valid
  # positive trap-nights but deliberately carry no taxon and a zero outcome.
  keep_catch <- d$record_type == "catch" & !is.na(d$individualCount) &
    d$individualCount > 0 & !is.na(d$scientificName) & nzchar(d$scientificName)
  keep_effort <- d$record_type == "effort" & is.finite(d$trapnights) &
    d$trapnights > 0 & !is.na(d$plotID) & !is.na(d$date)
  d <- d[(keep_catch | keep_effort) %in% TRUE, , drop = FALSE]
  d$species_level <- resolved_to_species(d$taxonRank, d$scientificName)
  d$species_level[d$record_type == "effort"] <- FALSE
  # Species key normalisation (see the merge rule in the header above). Keep the
  # name exactly as NEON published it, then collapse species/subspecies rows to
  # the bare binomial so one species is never counted under several names.
  d$scientificName_verbatim <- d$scientificName
  d <- normalise_species_keys(d)
  d$sampled_opportunity <- d$record_type == "effort"
  d
}

# Per-species totals for the loaded site/window, most abundant first. `cpn` is
# catch per 100 trap-nights so sites/windows with different effort compare
# (long deployments left out of both parts, a year with no carabid record out
# of the trap-nights: rate_trapnights(); `individuals` keeps every beetle).
community_table <- function(d) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  tn <- rate_trapnights(d)
  catches <- beetle_catches(d)
  if (is.null(catches) || !nrow(catches)) return(NULL)
  out <- catches %>%
    dplyr::group_by(.data$scientificName) %>%
    dplyr::summarise(individuals = sum(.data$individualCount, na.rm = TRUE),
                     bouts = dplyr::n_distinct(.data$collectDate),
                     .groups = "drop") %>%
    dplyr::arrange(dplyr::desc(.data$individuals))
  eligible <- beetle_effort_eligible_catches(d)
  eligible_ind <- if (!is.null(eligible) && nrow(eligible))
    tapply(eligible$individualCount, eligible$scientificName, sum, na.rm = TRUE) else numeric(0)
  cpn_num <- as.vector(unname(eligible_ind[out$scientificName]))
  out$cpn <- if (is.finite(tn) && tn > 0) as.vector(round(100 * cpn_num / tn, 2)) else NA_real_
  # species-level flag must match the rest of the app (rank-aware): prefer the
  # per-row flag clean_beetle() set from NEON's authoritative taxonRank, and fall
  # back to the name heuristic only when rank is absent (e.g. the demo CSV).
  # Using is_species_level(name) here alone made the Overview/Diversity species
  # set disagree with the QA note, ordination and indicators once a real bundle
  # (which carries taxonRank) is loaded.
  out$species_level <- if ("species_level" %in% names(catches)) {
    as.vector(unname(tapply(catches$species_level %in% TRUE, catches$scientificName, any)[out$scientificName]))
  } else is_species_level(out$scientificName)
  attr(out, "qa") <- taxon_qa(d)
  out
}

# A species' catch per 100 trap-nights as printed. NA means none of its catch
# is in the trap-nights the rates use: at DSNY 2013-08 to 2014-12 the one
# Stenocrepis mexicana came from a long deployment, so community_table() gives
# it NA, as the search index does for 8 species-sites over the full record. It
# reads "no rate"; 0 would read as a measured rate, and 0 already prints for a
# rate under 0.005. `none` is the words for NA.
rate_text <- function(cpn, unit = " per 100 trap-nights", none = "no rate") {
  ifelse(is.na(cpn), none, paste0(cpn, unit))
}

# QA/QC summary for the data-quality note: how much of the catch is resolved to
# species vs. left at genus/family. Richness uses species-level only; abundance
# (total individuals) keeps everything actually trapped.
taxon_qa <- function(d) {
  if (is.null(d) || !nrow(d)) return(NULL)
  d <- beetle_catches(d)
  if (is.null(d) || !nrow(d)) return(NULL)
  sl <- if ("species_level" %in% names(d)) d$species_level
        else resolved_to_species(if ("taxonRank" %in% names(d)) d$taxonRank else NULL, d$scientificName)
  ind <- d$individualCount
  list(
    species          = length(unique(d$scientificName[sl %in% TRUE])),
    higher_taxa      = length(unique(d$scientificName[!(sl %in% TRUE)])),
    ind_total        = sum(ind, na.rm = TRUE),
    ind_higher       = sum(ind[!(sl %in% TRUE)], na.rm = TRUE),
    pct_ind_higher   = {
      tot <- sum(ind, na.rm = TRUE)
      if (tot > 0) round(100 * sum(ind[!(sl %in% TRUE)], na.rm = TRUE) / tot, 1) else 0
    })
}

# Total trap-night effort = sum of unique (plot, bout) opportunity values. New
# bundles use explicit effort anchors, including valid zero-carabid bouts. Legacy
# bundles fall back to deduplicating effort copied onto positive catch rows and are
# therefore marked incomplete by effort_opportunity_complete().
effort_trapnights <- function(d) {
  if (is.null(d) || !"trapnights" %in% names(d)) return(NA_real_)
  e <- if (effort_opportunity_complete(d)) beetle_effort_rows(d) else d
  u <- unique(e[, c("siteID", "plotID", "collectDate", "trapnights"), drop = FALSE])
  u <- u[is.finite(u$trapnights) & u$trapnights > 0, , drop = FALSE]
  if (!nrow(u)) return(NA_real_)
  sum(u$trapnights)
}

# One precomputed site_index row (global.R build_national_index()). A
# sampled-zero site (effort rows, no carabid catch) has no community table: it
# gets richness 0, individuals 0, no dominant species, and its years still come
# from the effort rows. `trapnights` counts every unique effort anchor;
# `trapnights_rate` and `cpn` leave out long deployments (eligible catch only)
# and the plot-bouts of a year with no carabid record (rate_trapnights()).
# All three are checked independently by scripts/verify_bundle.R. `kept_ratio`
# is the 2023 kept-plot ratio (kept_plot_ratio()) over `kept_plots` plots.
site_index_row <- function(d, site, meta = NULL) {
  ct <- community_table(d)
  sp <- if (is.null(ct)) NULL else ct[ct$species_level %in% TRUE, , drop = FALSE]   # richness = species only
  tn_all <- effort_trapnights(d)
  tn <- rate_trapnights(d)
  elig <- beetle_effort_eligible_catches(d)
  elig_n <- if (is.null(elig) || !nrow(elig)) 0 else sum(elig$individualCount, na.rm = TRUE)
  kr <- kept_plot_ratio(d)
  has_meta <- !is.null(meta) && nrow(meta) > 0
  tibble::tibble(
    site = site,
    name = if (has_meta) meta$name[1] else site,
    lat  = if (has_meta) meta$lat[1] else NA_real_,
    lng  = if (has_meta) meta$lng[1] else NA_real_,
    state = if (has_meta) meta$state[1] else NA_character_,
    richness = if (is.null(sp)) 0L else nrow(sp),
    individuals = if (is.null(ct)) 0 else sum(ct$individuals),
    individuals_species = if (is.null(sp)) 0 else sum(sp$individuals, na.rm = TRUE),
    trapnights = tn_all,
    trapnights_rate = tn,
    cpn = if (is.finite(tn) && tn > 0) 100 * elig_n / tn else NA_real_,
    kept_ratio = as.numeric(kr),
    kept_plots = as.integer(attr(kr, "n_kept") %||% NA_integer_),
    # Years sampled: count years with sampled effort rows when the bundle has
    # them (zero-catch years still count as sampled), else years with catch.
    years = {
      rt <- if (any(d$record_type == "effort", na.rm = TRUE)) "effort" else "catch"
      yy <- d$year[d$record_type %in% rt & !is.na(d$year)]
      if (length(yy)) dplyr::n_distinct(yy) else NA_integer_
    },
    dominant = if (is.null(ct)) NA_character_
               else if (nrow(sp)) sp$scientificName[1] else ct$scientificName[1],
    source = attr(d, "source") %||% "neon")
}

# ---- diversity: Hill numbers ----------------------------------------------
# Three views of diversity in one unit — an EFFECTIVE number of species —
# indexed by q (how much rare species count): q0 = richness, q1 = exp(Shannon)
# (common species), q2 = inverse Simpson (dominant species). Hill 1973; Jost 2006.
hill_numbers <- function(counts) {
  n <- counts[!is.na(counts) & counts > 0]
  if (length(n) == 0) return(list(q0 = NA, q1 = NA, q2 = NA, even = NA))
  p <- n / sum(n)
  q0 <- length(n)
  shannon <- -sum(p * log(p))
  q1 <- exp(shannon)
  q2 <- 1 / sum(p^2)
  list(q0 = q0, q1 = round(q1, 2), q2 = round(q2, 2),
       even = if (q0 > 1) round(q1 / q0, 2) else NA)  # Pielou-style evenness
}

# ---- individual-based rarefaction (Hurlbert 1971) -------------------------
# Expected species E[S_n] in a random subsample of n individuals. The +/-1 SD
# band is an independence approximation (an upper bound on the Heck et al. 1975
# variance): it sums each species' absence variance and leaves out the negative
# covariance term, so the band is somewhat wider than the exact one. Lets you
# compare richness at equal sample size instead of being fooled by who simply
# caught more beetles.
rarefaction_curve <- function(counts, step = NULL) {
  Ni <- counts[!is.na(counts) & counts > 0]
  N  <- sum(Ni)
  if (N < 2 || length(Ni) < 1) return(NULL)
  if (is.null(step)) step <- max(1L, floor(N / 40))
  ns <- unique(c(seq(1, N, by = step), N))
  es <- sd <- numeric(length(ns))
  lcN <- lchoose(N, ns)
  for (j in seq_along(ns)) {
    n <- ns[j]
    # P(species i absent from subsample) = C(N-Ni, n)/C(N, n)
    pa <- exp(lchoose(N - Ni, n) - lcN[j])
    pa[!is.finite(pa)] <- 0
    es[j] <- sum(1 - pa)
    # independence approximation: sum of per-species variances, no covariance
    # term, so an upper bound on the Heck et al. 1975 variance
    term <- pa * (1 - pa)
    sd[j] <- sqrt(max(0, sum(term)))
  }
  tibble::tibble(n = ns, richness = es, lo = pmax(0, es - sd), hi = es + sd)
}

# E[S_n] at one sample size: the formula rarefaction_curve() draws, so the Atlas
# feed and the Diversity tab cannot disagree. NA below n individuals.
rarefied_richness <- function(counts, n = 50) {
  Ni <- counts[!is.na(counts) & counts > 0]
  N <- sum(Ni)
  if (!length(Ni) || N < n) return(NA_real_)
  pa <- exp(lchoose(N - Ni, n) - lchoose(N, n))
  pa[!is.finite(pa)] <- 0
  sum(1 - pa)
}

# ---- species accumulation across bouts (sample-based) ---------------------
# As sampled plot-bouts accumulate, how many species have been seen? A
# flattening curve means the site's beetle fauna is well sampled. Averaged over
# random bout orderings (Gotelli & Colwell 2001) for a smooth, order-free curve.
# The x-axis counts every sampled plot-bout (effort anchors, including bouts
# with no named species), so zero-catch effort stays on the axis; legacy
# bundles without effort rows fall back to the bouts that caught something.
accumulation_by_bout <- function(d, perms = 50) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  bsrc <- if (effort_opportunity_complete(d)) beetle_effort_rows(d) else beetle_catches(d)
  if (is.null(bsrc) || !nrow(bsrc)) return(NULL)
  # Only plot-bouts whose outcome is confirmed (beetle_confirmed_plot_bouts()),
  # kept in the effort rows' own order so the random bout orders do not move.
  if (effort_opportunity_complete(d)) {
    cpb <- beetle_confirmed_plot_bouts(d)
    bsrc <- bsrc[.plot_bout_key(bsrc) %in% (if (is.null(cpb)) character(0) else .plot_bout_key(cpb)), , drop = FALSE]
    if (!nrow(bsrc)) return(NULL)
  }
  bouts <- unique(paste(bsrc$plotID, bsrc$collectDate))
  K <- length(bouts)
  if (K < 2) return(NULL)
  sp <- species_only(beetle_catches(d))   # richness curve = species-level only
  if (is.null(sp) || !nrow(sp)) return(NULL)
  by_b <- split(sp$scientificName, paste(sp$plotID, sp$collectDate))
  set.seed(1)
  acc <- matrix(NA_real_, nrow = perms, ncol = K)
  for (p in seq_len(perms)) {
    ord <- sample(bouts)
    seen <- character(0)
    for (k in seq_len(K)) {
      x <- by_b[[ord[k]]]
      if (!is.null(x)) seen <- union(seen, x)
      acc[p, k] <- length(seen)
    }
  }
  tibble::tibble(bouts = seq_len(K),
                 richness = colMeans(acc),
                 sd = apply(acc, 2, stats::sd))
}

# ---- seasonality ----------------------------------------------------------
# Mean catch-per-100-trap-night by calendar month — the activity-density
# curve. Optionally per species (top `top_n` by total abundance). Long
# deployments are left out, so a trap open for months cannot drop its whole
# effort into its collection month, and so are the plot-bouts of a year with no
# carabid record (beetle_rate_plot_bouts()).
seasonality <- function(d, by_species = FALSE, top_n = 6) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  eff <- beetle_rate_plot_bouts(d)
  if (is.null(eff) || !nrow(eff)) return(NULL)
  mon_eff <- stats::aggregate(trapnights ~ mon, eff, sum)
  eligible <- beetle_effort_eligible_catches(d)
  if (!by_species) {
    cap <- if (!is.null(eligible) && nrow(eligible))
      stats::aggregate(individualCount ~ mon, eligible, sum) else
      data.frame(mon = integer(0), individualCount = numeric(0))
    m <- merge(mon_eff, cap, by = "mon", all.x = TRUE)
    m$individualCount[is.na(m$individualCount)] <- 0
    m$cpn <- 100 * m$individualCount / m$trapnights
    return(tibble::as_tibble(m[order(m$mon), c("mon", "cpn")]))
  }
  ds <- species_only(eligible)      # named species with matched effort only
  if (is.null(ds) || !nrow(ds)) return(NULL)
  keep <- names(sort(tapply(ds$individualCount, ds$scientificName, sum),
                     decreasing = TRUE))[seq_len(min(top_n, length(unique(ds$scientificName))))]
  sub <- ds[ds$scientificName %in% keep, ]
  cap <- stats::aggregate(individualCount ~ mon + scientificName, sub, sum)
  # Species x sampled-month grid first, so a sampled month with no catch of a
  # species is a real 0 (as in the pooled curve and the heatmap). Months never
  # sampled stay absent.
  grid <- expand.grid(mon = mon_eff$mon, scientificName = keep, stringsAsFactors = FALSE)
  m <- merge(grid, cap, by = c("mon", "scientificName"), all.x = TRUE)
  m$individualCount[is.na(m$individualCount)] <- 0
  m <- merge(m, mon_eff, by = "mon")
  m$cpn <- 100 * m$individualCount / m$trapnights
  tibble::as_tibble(m[order(m$scientificName, m$mon), c("mon", "scientificName", "cpn")])
}

# ---- phenology heatmap (species x month) ----------------------------------
# Top species by abundance, each row a species, each column a calendar month,
# the cell = that month's catch per 100 trap-nights (so a heavily-sampled month
# doesn't just look busier). A month with effort (beetle_rate_plot_bouts()) but
# no catch of the species is a real 0; a month never sampled is NA (a gap, not a
# zero). Reveals that each
# species has its OWN activity window, which a pooled curve hides.
phenology_matrix <- function(d, top = 10) {
  if (is.null(d) || !nrow(d)) return(NULL)
  sp_d <- species_only(beetle_effort_eligible_catches(d)); if (!nrow(sp_d)) return(NULL)
  eff <- beetle_rate_plot_bouts(d); if (is.null(eff) || !nrow(eff)) return(NULL)
  mon_tn <- tapply(eff$trapnights, eff$mon, sum, na.rm = TRUE)   # named vector, month -> trap-nights
  tops <- names(sort(tapply(sp_d$individualCount, sp_d$scientificName, sum),
                     decreasing = TRUE))[seq_len(min(top, length(unique(sp_d$scientificName))))]
  if (!length(tops)) return(NULL)
  z <- matrix(NA_real_, nrow = length(tops), ncol = 12, dimnames = list(tops, month.abb))
  sampled <- suppressWarnings(as.integer(names(mon_tn))[mon_tn > 0])
  sampled <- sampled[!is.na(sampled)]
  if (length(sampled)) z[, sampled] <- 0                        # sampled-but-absent = real 0
  sub <- sp_d[sp_d$scientificName %in% tops, ]
  cap <- stats::aggregate(individualCount ~ scientificName + mon, sub, sum)
  for (i in seq_len(nrow(cap))) {
    tn <- mon_tn[as.character(cap$mon[i])]
    if (length(tn) && !is.na(tn) && tn > 0)
      z[cap$scientificName[i], cap$mon[i]] <- round(100 * cap$individualCount[i] / tn, 2)
  }
  list(z = z, species = tops, months = month.abb)
}

# ---- frequency of occurrence (naive detection) ----------------------------
# The share of sampled plot x bout opportunities in which each species was caught
# at least once. This is not detection-corrected occupancy. New bundles enumerate
# zero-carabid opportunities from bet_fielddata; legacy bundles remain explicitly
# catch-conditioned and cannot claim opportunity-complete detection frequency.
occupancy_table <- function(d, min_samples = 6) {
  if (is.null(d) || !nrow(d)) return(NULL)
  sp_d <- species_only(beetle_effort_eligible_catches(d)); if (!nrow(sp_d)) return(NULL)
  # Long deployments leave the denominator as their catch leaves the numerator,
  # and a year with no carabid record leaves it (beetle_rate_plot_bouts()).
  opp <- if (effort_opportunity_complete(d)) beetle_rate_plot_bouts(d) else d
  if (is.null(opp) || !nrow(opp)) return(NULL)
  n_samp <- nrow(unique(opp[, c("siteID", "plotID", "collectDate"), drop = FALSE]))
  if (n_samp < min_samples) return(NULL)
  occ <- sp_d %>%
    dplyr::distinct(.data$scientificName, .data$plotID, .data$collectDate) %>%
    dplyr::group_by(.data$scientificName) %>%
    dplyr::summarise(present = dplyr::n(), .groups = "drop") %>%
    dplyr::mutate(occ = round(100 * .data$present / n_samp, 1)) %>%
    dplyr::arrange(dplyr::desc(.data$occ))
  attr(occ, "n_samp") <- n_samp
  attr(occ, "opportunity_complete") <- effort_opportunity_complete(d)
  occ
}

# ---- rank-abundance (Whittaker) -------------------------------------------
# Species ranked by relative abundance — the curve's SHAPE is the evenness
# story the Hill numbers summarise: a steep drop = a few dominants, a shallow
# line = an even community. Species-level only.
rank_abundance <- function(d) {
  ct <- community_table(d); if (is.null(ct)) return(NULL)
  sp <- ct[ct$species_level %in% TRUE, , drop = FALSE]
  if (!nrow(sp)) return(NULL)
  tot <- sum(sp$individuals)
  data.frame(rank = seq_len(nrow(sp)), scientificName = sp$scientificName,
             individuals = sp$individuals,
             rel = if (tot > 0) round(100 * sp$individuals / tot, 3) else NA_real_,
             stringsAsFactors = FALSE)
}

# ---- inter-annual trend ---------------------------------------------------
# Catch-per-100-trap-nights by year, with a fitted linear trend. This is the
# "are the beetles disappearing?" view — NEON's standardized long records are
# exactly the kind of series the global insect-decline literature is built on.
# Falls back to raw counts when a bundle carries no effort data.
#
# Effort: long deployments (LONG_DEPLOYMENT_DAYS) leave the yearly rate. A year
# whose trap-nights were mostly long deployments is `unavailable`: it keeps a row
# (the chart bands it) but no value. A `thin` year keeps its value and is drawn
# grey; thin and unavailable years are left out of every fit below, and
# attr "years_fit" lists the years that count. `sy` is the site's full-record
# beetle_site_years() table, so the flags do not move with the date window; with
# no `sy` the flags come from `d` itself (the same table for the full record).
annual_trend <- function(d, sy = NULL) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  catches <- beetle_catches(d)
  eligible <- beetle_effort_eligible_catches(d)
  pb <- beetle_plot_bouts(d)
  has_eff <- !is.null(pb) && nrow(pb) > 0 && sum(pb$trapnights) > 0
  year_of <- function(x) if ("year" %in% names(x)) x$year else
    as.integer(format(as.Date(substr(as.character(x$collectDate), 1, 10)), "%Y"))
  if (has_eff) {
    yrs <- sort(unique(pb$year))
    rate_pb <- pb[!pb$long, , drop = FALSE]
    tn_all <- tapply(pb$trapnights, pb$year, sum)
    tn_rate <- if (nrow(rate_pb)) tapply(rate_pb$trapnights, rate_pb$year, sum) else numeric(0)
    m <- data.frame(year = yrs,
                    trapnights = as.numeric(tn_rate[as.character(yrs)]),
                    trapnights_all = as.numeric(tn_all[as.character(yrs)]))
    m$trapnights[is.na(m$trapnights)] <- 0
    ci <- if (!is.null(eligible) && nrow(eligible))
      tapply(eligible$individualCount, year_of(eligible), sum, na.rm = TRUE) else numeric(0)
    m$individuals <- as.numeric(ci[as.character(yrs)])
  } else {
    if (is.null(catches) || !nrow(catches)) return(NULL)
    ci <- tapply(catches$individualCount, year_of(catches), sum, na.rm = TRUE)
    m <- data.frame(year = as.integer(names(ci)), trapnights = NA_real_,
                    trapnights_all = NA_real_, individuals = as.numeric(ci))
  }
  m$individuals[is.na(m$individuals)] <- 0
  m <- m[order(m$year), , drop = FALSE]
  m$cpn <- if (has_eff) ifelse(m$trapnights > 0, 100 * m$individuals / m$trapnights, NA_real_) else NA_real_
  if (is.null(sy) && has_eff) sy <- tryCatch(beetle_site_years(d), error = function(e) NULL)
  i <- if (!is.null(sy) && nrow(sy)) match(m$year, sy$year) else rep(NA_integer_, nrow(m))
  m$unavailable <- has_eff & (if (is.null(sy)) FALSE else sy$unavailable[i] %in% TRUE)
  # A year with no carabid record in any plot-bout (NO_RECORD_REASON) is one of
  # the unavailable years; its reason is named apart from thin trapping.
  m$no_record <- has_eff & (if (is.null(sy) || !"unavailable_why" %in% names(sy)) FALSE
                            else sy$unavailable_why[i] %in% "no_record")
  m$thin <- has_eff & (if (is.null(sy)) FALSE else sy$thin[i] %in% TRUE)
  m$thin_reason <- if (is.null(sy) || !has_eff) NA_character_ else sy$reason[i]
  m$cpn[m$unavailable] <- NA_real_
  m$metric <- if (has_eff) m$cpn else as.numeric(m$individuals)
  m <- m[is.finite(m$metric) | m$unavailable, , drop = FALSE]
  if (sum(is.finite(m$metric)) < 2) return(NULL)
  out <- tibble::as_tibble(m[, c("year", "individuals", "trapnights", "cpn", "metric",
                                 "trapnights_all", "thin", "unavailable", "thin_reason")])
  attr(out, "metric_kind") <- if (has_eff) "cpn" else "count"
  fit_ok <- is.finite(out$metric) & !out$thin
  mf <- as.data.frame(out[fit_ok, c("year", "metric"), drop = FALSE])
  attr(out, "years_fit") <- as.integer(mf$year)
  attr(out, "n_fit") <- nrow(mf)
  attr(out, "years_thin") <- sort(as.integer(out$year[out$thin & !out$unavailable]))
  attr(out, "years_unavailable") <- sort(as.integer(out$year[out$unavailable]))
  attr(out, "years_no_record") <- sort(as.integer(m$year[m$no_record & m$unavailable]))
  fit <- if (nrow(mf) >= 2) tryCatch(stats::lm(metric ~ year, data = mf), error = function(e) NULL) else NULL
  if (!is.null(fit) && nrow(mf) >= 3) {
    co <- summary(fit)$coefficients
    if ("year" %in% rownames(co)) {
      mu <- mean(mf$metric, na.rm = TRUE)
      attr(out, "slope") <- co["year", "Estimate"]
      attr(out, "p") <- co["year", "Pr(>|t|)"]
      attr(out, "pct_per_yr") <- if (is.finite(mu) && mu > 0) 100 * co["year", "Estimate"] / mu else NA_real_
      attr(out, "pred") <- as.numeric(stats::predict(fit, newdata = data.frame(year = out$year)))
    }
  }
  # 2023 design break: NEON cut beetle plots from 10 to 6 per site in 2023, so a
  # trend is only "statistically clear" if it also holds without that year. Refit
  # without 2023 (when at least 3 years remain) and expose it as separate attrs;
  # the plotted series and the attrs above are unchanged.
  m <- mf
  if (2023L %in% m$year) {
    m_ex <- m[m$year != 2023L, , drop = FALSE]
    attr(out, "n_ex2023") <- nrow(m_ex)
    attr(out, "slope_ex2023") <- NA_real_
    attr(out, "p_ex2023") <- NA_real_
    if (nrow(m_ex) >= 3) {
      fit_ex <- tryCatch(stats::lm(metric ~ year, data = m_ex), error = function(e) NULL)
      co_ex <- if (!is.null(fit_ex)) summary(fit_ex)$coefficients else NULL
      if (!is.null(co_ex) && "year" %in% rownames(co_ex)) {
        attr(out, "slope_ex2023") <- co_ex["year", "Estimate"]
        attr(out, "p_ex2023") <- co_ex["year", "Pr(>|t|)"]
      }
    }
  }
  # Season-standardised sensitivity series. A calendar-year total mixes in how
  # much of the season was trapped (COVID 2020, first and last years), so build
  # monthly catch per 100 trap-nights from the unique plot-bout effort, keep the
  # "core" months sampled in at least 75% of the years with effort, and average
  # the monthly rates over those months. A year missing any core month is
  # `partial`; the slope is refitted on the full-season years only. The plotted
  # cpn/metric columns and the attrs above are unchanged.
  out$cpn_core <- NA_real_
  out$partial <- NA
  attr(out, "slope_core") <- NA_real_
  attr(out, "p_core") <- NA_real_
  attr(out, "n_core") <- 0L
  attr(out, "years_partial") <- integer(0)
  # When 2023 is in the series the season check also leaves 2023 out, so both
  # exclusions apply together: full-season years other than 2023.
  if (2023L %in% m$year) {
    attr(out, "slope_core_ex2023") <- NA_real_
    attr(out, "p_core_ex2023") <- NA_real_
    attr(out, "n_core_ex2023") <- 0L
  }
  if (has_eff) {
    # The calendar pools years, so it reads the plot-bouts every pooled rate
    # reads (beetle_rate_plot_bouts()): a year with no carabid record does not
    # count as a year with effort or mark its months as sampled. The Atlas feed's
    # partial seasons read the same calendar (beetle_season_calendar()).
    cal <- beetle_season_calendar(d)
    if (!is.null(cal)) {
      mt <- cal$months
      if (!is.null(eligible) && nrow(eligible)) {
        ec <- eligible
        ec$year_ <- as.integer(format(as.Date(ec$collectDate), "%Y"))
        ec$mon_ <- as.integer(format(as.Date(ec$collectDate), "%m"))
        mc <- stats::aggregate(list(individuals = ec$individualCount),
                               list(year = ec$year_, mon = ec$mon_), sum, na.rm = TRUE)
        mt <- merge(mt, mc, by = c("year", "mon"), all.x = TRUE)
      } else mt$individuals <- NA_real_
      mt$individuals[is.na(mt$individuals)] <- 0
      mt$cpn <- 100 * mt$individuals / mt$trapnights
      core <- cal$core
      if (length(core)) {
        mcore <- mt[mt$mon %in% core, , drop = FALSE]
        for (i in seq_len(nrow(out))) {
          yi <- mcore[mcore$year == out$year[i], , drop = FALSE]
          out$cpn_core[i] <- if (nrow(yi)) mean(yi$cpn) else NA_real_
          out$partial[i] <- !all(core %in% yi$mon)
        }
        # An unavailable year has no rate to judge; thin years are already out.
        out$partial[out$unavailable] <- NA
        full <- out[out$partial %in% FALSE & is.finite(out$cpn_core) & fit_ok, , drop = FALSE]
        attr(out, "n_core") <- nrow(full)
        attr(out, "years_partial") <- sort(as.integer(out$year[out$partial %in% TRUE & fit_ok]))
        if (nrow(full) >= 3) {
          fit_c <- tryCatch(stats::lm(cpn_core ~ year, data = full), error = function(e) NULL)
          co_c <- if (!is.null(fit_c)) suppressWarnings(summary(fit_c))$coefficients else NULL
          if (!is.null(co_c) && "year" %in% rownames(co_c)) {
            attr(out, "slope_core") <- co_c["year", "Estimate"]
            attr(out, "p_core") <- co_c["year", "Pr(>|t|)"]
          }
        }
        if (2023L %in% m$year) {
          full_ex <- full[full$year != 2023L, , drop = FALSE]
          attr(out, "n_core_ex2023") <- nrow(full_ex)
          if (nrow(full_ex) >= 3) {
            fit_ce <- tryCatch(stats::lm(cpn_core ~ year, data = full_ex), error = function(e) NULL)
            co_ce <- if (!is.null(fit_ce)) suppressWarnings(summary(fit_ce))$coefficients else NULL
            if (!is.null(co_ce) && "year" %in% rownames(co_ce)) {
              attr(out, "slope_core_ex2023") <- co_ce["year", "Estimate"]
              attr(out, "p_core_ex2023") <- co_ce["year", "Pr(>|t|)"]
            }
          }
        }
      } else out$partial <- FALSE
    }
  }
  out
}

# One trend call shared by the in-app verdict and the PDF, so they cannot
# disagree. kind: "none" (no finite slope/p), "few" (< 6 years, the suite
# standard), else "fit". For "fit", `clear` requires the trend to survive
# dropping the 2023 design-break year (NEON cut plots from 10 to 6 per site, at
# least 6 years left) AND the season-standardised refit on full-season years
# (`holds_core`: at least 6 such years, p < 0.05, same sign; when 2023 is in the
# series the season refit also leaves 2023 out). `rests_on_2023`,
# `partial_fail` and `masked_by_2023` name the ways the call can change.
# "p = 0.012" style text that never prints "p = 0.000": very small p-values read
# as "p < 0.001". Shared by the in-app trend verdict and the PDF report.
fmt_p <- function(p, digits = 3) {
  if (is.null(p) || !length(p) || !is.finite(p[1])) return("p not available")
  if (p[1] < 0.001) "p < 0.001" else sprintf("p = %.*f", digits, p[1])
}

trend_call <- function(t) {
  # The years the fit used: thin and unavailable years are drawn but not counted.
  fy <- if (is.null(t)) integer(0) else if (!is.null(attr(t, "years_fit")))
    as.integer(attr(t, "years_fit")) else as.integer(t$year)
  n <- length(fy)
  num <- function(a) { v <- if (is.null(t)) NULL else attr(t, a)
    if (is.null(v) || !length(v)) NA_real_ else suppressWarnings(as.numeric(v[1])) }
  slope <- num("slope"); p <- num("p"); pct <- num("pct_per_yr")
  slope_ex <- num("slope_ex2023"); p_ex <- num("p_ex2023")
  n_ex <- num("n_ex2023"); n_ex <- if (is.finite(n_ex)) as.integer(n_ex) else NA_integer_
  has2023 <- 2023L %in% fy
  sig_all <- is.finite(p) && p < 0.05
  # years_thin: thin and no-rate years, named "too little comparable trapping";
  # years_no_record: years with no carabid record in any plot-bout, named apart.
  yn <- sort(as.integer(if (is.null(t)) NULL else attr(t, "years_no_record")))
  out <- list(n = n, kind = "fit", slope = slope, p = p, pct = pct, has2023 = has2023,
              sig_all = sig_all, clear = NA, rests_on_2023 = NA, masked_by_2023 = NA,
              p_ex2023 = p_ex, slope_ex2023 = slope_ex, n_ex2023 = n_ex,
              years_thin = setdiff(sort(c(as.integer(if (is.null(t)) NULL else attr(t, "years_thin")),
                                          as.integer(if (is.null(t)) NULL else attr(t, "years_unavailable")))), yn),
              years_no_record = yn)
  slope_core <- num("slope_core"); p_core <- num("p_core")
  n_core <- num("n_core"); n_core <- if (is.finite(n_core)) as.integer(n_core) else 0L
  yp <- if (is.null(t)) NULL else attr(t, "years_partial")
  out$slope_core <- slope_core; out$p_core <- p_core; out$n_core <- n_core
  out$years_partial <- if (length(yp)) sort(as.integer(yp)) else integer(0)
  # The season check: with 2023 in the series it refits on full-season years
  # other than 2023 (both exclusions together); without 2023 it is the core fit.
  if (has2023) {
    s_slope <- num("slope_core_ex2023"); s_p <- num("p_core_ex2023")
    s_n <- num("n_core_ex2023"); s_n <- if (is.finite(s_n)) as.integer(s_n) else 0L
  } else { s_slope <- slope_core; s_p <- p_core; s_n <- n_core }
  out$season_slope <- s_slope; out$season_p <- s_p; out$season_n <- s_n
  out$holds_core <- NA; out$partial_fail <- NA
  out$check_2023 <- NA_character_; out$check_season <- NA_character_
  if (!is.finite(slope) || !is.finite(p)) { out$kind <- "none"; return(out) }
  if (n < 6) { out$kind <- "few"; return(out) }
  ex_ok <- has2023 && !is.na(n_ex) && n_ex >= 6
  holds_2023 <- if (!has2023) TRUE
    else if (ex_ok) is.finite(p_ex) && p_ex < 0.05 && is.finite(slope_ex) && sign(slope_ex) == sign(slope)
    else FALSE
  holds_core <- s_n >= 6 && is.finite(s_p) && s_p < 0.05 &&
    is.finite(s_slope) && sign(s_slope) == sign(slope)
  clear <- sig_all && holds_2023 && holds_core
  out$clear <- clear
  out$holds_core <- holds_core
  out$rests_on_2023 <- sig_all && has2023 && !holds_2023
  out$partial_fail <- sig_all && !holds_core
  # Each check is "pass", "fail" (it ran and did not hold) or "unconfirmed" (it
  # could not run: fewer than 6 comparable years). NA: the check does not apply
  # (no 2023 value, or the all-years slope is not significant).
  # Set only for a significant all-years slope, where the checks decide the call.
  if (sig_all) {
    out$check_2023 <- if (!has2023) NA_character_ else if (!ex_ok) "unconfirmed"
      else if (holds_2023) "pass" else "fail"
    out$check_season <- if (s_n < 6) "unconfirmed" else if (holds_core) "pass" else "fail"
  }
  out$masked_by_2023 <- !sig_all && ex_ok && is.finite(p_ex) && p_ex < 0.05
  out
}

# The tail of the one-sentence verdict for an apparent (significant but not
# clear) trend. A check that ran and failed "does not hold up"; a check that
# could not run (fewer than 6 comparable years) "cannot be confirmed":
#   "but it does not hold up without the 2023 value (p = 0.21)"
#   "which cannot be confirmed without the 2023 value: too few comparable years remain"
# Shared by the in-app verdict and the PDF.
trend_fail_clause <- function(tc) {
  season_txt <- if (isTRUE(tc$has2023)) "when years with a partial season and 2023 are left out"
                else "when years with a partial season are left out"
  failed <- character(0); unconf <- character(0)
  if (isTRUE(tc$rests_on_2023)) {
    if (identical(tc$check_2023, "unconfirmed")) unconf <- c(unconf, "without the 2023 value")
    else failed <- c(failed, sprintf("without the 2023 value (%s)", fmt_p(tc$p_ex2023, 2)))
  }
  if (isTRUE(tc$partial_fail)) {
    if (identical(tc$check_season, "unconfirmed")) unconf <- c(unconf, season_txt)
    else if (is.finite(tc$season_p) && tc$season_p < 0.05 && is.finite(tc$season_slope) &&
             sign(tc$season_slope) != sign(tc$slope))
      failed <- c(failed, sprintf("%s (it runs the other way, %s)", season_txt, fmt_p(tc$season_p, 2)))
    else failed <- c(failed, sprintf("%s (%s)", season_txt, fmt_p(tc$season_p, 2)))
  }
  f_txt <- if (length(failed)) paste("it does not hold up", paste(failed, collapse = " or ")) else ""
  u_txt <- if (length(unconf))
    paste0("cannot be confirmed ", paste(unconf, collapse = " or "), ": too few comparable years remain") else ""
  if (nzchar(f_txt) && nzchar(u_txt)) paste0("but ", f_txt, ", and it ", u_txt)
  else if (nzchar(f_txt)) paste("but", f_txt)
  else if (nzchar(u_txt)) paste("which", u_txt)
  else "but it does not hold up on the checks"
}

# "Years with a partial season (here: 2014, 2020) are left out of the season
# check." At most three years are named; NULL when no year is partial.
trend_partial_note <- function(tc) {
  yp <- tc$years_partial
  if (!length(yp)) return(NULL)
  yrs <- if (length(yp) > 3) paste(paste(yp[1:3], collapse = ", "), "and others")
         else paste(yp, collapse = ", ")
  sprintf("Years with a partial season (here: %s) are left out of the season check.", yrs)
}

# "Years with too little comparable trapping (here: 2020) are shown in grey and
# left out of the fit." Thin and unavailable years (beetle_site_years()); NULL
# when every year counts. A year with no carabid record in any plot-bout gets
# its own sentence: "Years with no ground beetle record in any trap (here:
# 2013) have no rate and are left out of the fit." Shared by the in-app verdict
# and the PDF (which has no chart, so `grey = FALSE` drops the colour).
trend_thin_note <- function(tc, grey = TRUE) {
  named <- function(y) if (length(y) > 3) paste(paste(y[1:3], collapse = ", "), "and others")
                       else paste(y, collapse = ", ")
  yt <- sort(unique(as.integer(tc$years_thin)))
  yn <- sort(unique(as.integer(tc$years_no_record)))
  out <- c(
    if (length(yt)) sprintf("Years with too little comparable trapping (here: %s) are %sleft out of the fit.",
                            named(yt), if (grey) "shown in grey and " else ""),
    if (length(yn)) sprintf("Years with no ground beetle record in any trap (here: %s) have no rate and are left out of the fit.",
                            named(yn)))
  if (length(out)) paste(out, collapse = " ") else NULL
}

# Stable species -> color map so a species is the same color everywhere.
# Colour-blind-safe base (Okabe & Ito 2008, minus the black/yellow that read
# poorly over the forest theme and in dark mode) used directly for the usual
# handful of species; only ramped when a site has more species than the base.
make_species_pal <- function(d) {
  sp <- sort(unique(d$scientificName[!is.na(d$scientificName)]))
  if (length(sp) == 0) return(character(0))
  base <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#D55E00", "#7E5CC9", "#1a7f37")
  cols <- if (length(sp) <= length(base)) base[seq_along(sp)]
          else grDevices::colorRampPalette(base)(length(sp))
  stats::setNames(cols, sp)
}

# Genus -> a one-line natural-history blurb for the "meet the beetles" cards;
# NA when the genus has none (the card then shows no blurb rather than filler).
beetle_blurb <- function(scientificName) {
  g <- sub(" .*$", "", scientificName %||% "")
  lut <- c(
    Pterostichus = "Glossy black woodland predators, fast night hunters of soft-bodied prey and a classic forest-floor carabid.",
    Carabus      = "Big, sculptured 'caterpillar hunters' that can't fly; conspicuous forest-floor predators.",
    Calosoma     = "Iridescent 'searchers' that climb plants to hunt caterpillars, voracious agricultural allies.",
    Harpalus     = "Stout seed-eating ground beetles (granivores) common in open prairies and fields.",
    Poecilus     = "Metallic-green active hunters of grasslands, abundant through the warm season.",
    Pasimachus   = "Large flightless predators with massive jaws that patrol bare desert and prairie soil at night.",
    Scarites     = "Pincer-jawed burrowers that ambush prey from tunnels in loose soil.",
    Cyclotrachelus = "Robust late-season woodland and prairie predators active into autumn.",
    Cicindela    = "Tiger beetles: dazzling, fast-running visual hunters of sunbaked open ground.",
    Synuchus     = "Small forest carabids that forage in leaf litter and shelter under bark.",
    Amara        = "Sun-loving seed and plant feeders of open, dry habitats.",
    Notiobia     = "Warm-climate seed-eating beetles of sandy southern soils.",
    Cratacanthus = "Small granivorous ground beetles of arid grassland and desert.",
    Sphaeroderus = "Snail-hunting woodland beetles with narrow heads built to reach into shells.",
    Agonum       = "Slender, often metallic beetles of damp ground and wetland margins.",
    Cychrus      = "Snail-specialist forest beetles with elongate snouts."
  )
  unname(lut[g])
}

# Introduced (non-native, established European) carabids -----------------------
# Several NEON sites are numerically DOMINATED by an introduced European species
# (Pterostichus melanarius #1 at STEI/UNDE/WOOD; Carabus nemoralis at TREE), so a
# "most abundant / dominant" verdict reads backwards — a dominant European beetle
# requires non-native context. Keyed on the exact binomial (not genus:
# most Pterostichus/Carabus are native) so only the established invaders flag.
# Refs: Bousquet 2012 (Carabidae of America N of Mexico); Lindroth 1961-69;
# Liebherr & Takumi 2002 (Trechus obtusus in Hawaii).
INTRODUCED_CARABIDS <- c(
  "Pterostichus melanarius",   # common black ground beetle — widespread European invader
  "Carabus nemoralis",         # European bronze carabid, established across the N US
  "Carabus granulatus",
  "Carabus auratus",
  "Nebria brevicollis",
  "Clivina fossor",
  "Calathus fuscipes",
  "Harpalus affinis",
  "Harpalus rufipes",          # = Pseudoophonus rufipes, the strawberry seed beetle
  "Pseudoophonus rufipes",
  "Amara aenea",
  "Trechus quadristriatus",
  "Anisodactylus binotatus",
  "Trechus obtusus",           # Palearctic; introduced to Hawaii (Liebherr & Takumi 2002, Pacific Science 56:365-375), dominant at PUUM
  "Agonum muelleri"            # Palearctic; adventive in North America and Hawaii (Bousquet 2012)
)
# TRUE for an introduced/non-native European carabid (exact-binomial match, so a
# subgenus tag or trailing author string is tolerated; vectorised).
is_introduced <- function(scientificName) {
  nm <- trimws(as.character(scientificName %||% ""))
  nm <- gsub("\\s*\\([^)]*\\)\\s*", " ", nm)               # drop subgenus "(Hypherpes)"
  nm <- trimws(gsub("\\s+", " ", nm))
  binom <- sub("^([A-Z][a-z]+ [a-z][a-z-]+).*$", "\\1", nm)  # first two words = Genus species
  binom %in% INTRODUCED_CARABIDS
}

# Number formatting used across cards/tables.
fmt_int <- function(x) formatC(x, format = "d", big.mark = ",")

# ---------------------------------------------------------------------------
# Pin-card HTML for the tap-to-pin charts (pincards.js). Each point's customdata
# carries this small card; the JS makes a draggable/resizable pin from it and
# bakes it into the exported PNG. data-tag keys the pin so a duplicate tap on the
# same point just pulses the existing card instead of stacking duplicates.
#
# Vectorized: title/lines/tag may be vectors (one card per plotted point), as the
# lines+markers traces pass a customdata vector. `lines` may be a single string
# (one line) or, for multi-line cards, a character vector the same length built by
# the caller. HTML-escapes every interpolated value (taxon names are data).
# ---------------------------------------------------------------------------
.html_escape <- function(x) {
  x <- as.character(x %||% "")
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;",  x, fixed = TRUE)
  x <- gsub(">", "&gt;",  x, fixed = TRUE)
  gsub("'", "&#39;", x, fixed = TRUE)
}
pin_card_html <- function(title, lines, tag = title) {
  title <- .html_escape(title)
  lines <- .html_escape(lines)
  tag   <- .html_escape(tag)
  sprintf("<div data-tag='%s'><b>%s</b><br><span class='smt-pin-stats'>%s</span></div>",
          tag, title, lines)
}

# ---------------------------------------------------------------------------
# Codebook (data dictionary) for the CSV export — one row per exported column.
# Single source of truth so the shipped codebook can never drift from the data;
# the download handler asserts these `column` names match the frame it writes.
# Keep the rows in the SAME order the export writes its columns.
# ---------------------------------------------------------------------------
beetle_export_codebook <- function() {
  tibble::tribble(
    ~column,                  ~type,      ~units,                          ~definition,
    "siteID",                 "string",   "",                              "NEON four-letter site code (e.g. SRER, HARV).",
    "plotID",                 "string",   "",                              "NEON plot identifier within the site (e.g. HARV_001).",
    "collectDate",            "date",     "ISO 8601 (YYYY-MM-DD)",         "Date the pitfall bout was collected.",
    "year",                   "integer",  "",                              "Calendar year of collectDate.",
    "month",                  "integer",  "1-12",                          "Calendar month of collectDate.",
    "record_type",            "string",   "",                              "'catch' is a taxon outcome row; 'effort' is the explicit sampled plot x bout opportunity anchor.",
    "sampled_opportunity",    "boolean",  "TRUE/FALSE",                    "TRUE only on an effort anchor representing collected traps, including zero-carabid bouts.",
    "effort_status",          "string",   "",                              "Whether field effort was resolved from a valid collected sample or is missing.",
    "traps_sampled",          "integer",  "traps",                         "Distinct collected trapID records contributing to this plot x bout effort value.",
    "effort_records",         "integer",  "records",                       "Deduplicated physical field-opportunity records contributing to this plot x bout.",
    "days_per_trap",          "numeric",  "days",                          "Mean days each trap stayed open in this plot x bout: trapnights / traps_sampled. The median plot x bout in the bundle ran 14 days.",
    "long_deployment",        "boolean",  "TRUE/FALSE",                    "TRUE when days_per_trap is above 21. Such a plot x bout is left out of every rate (its catch and its trap-nights) and counts only in raw totals.",
    "taxonID",                "string",   "",                              "NEON taxon code for the identification.",
    "scientificName",         "string",   "",                              "Scientific name - expert-taxonomist call where available, otherwise parataxonomist; may be a genus or family for unresolved IDs. Species and subspecies names are collapsed to the binomial with subgenus tags removed.",
    "scientificName_verbatim","string",   "",                              "scientificName exactly as NEON published it, before the subspecies and subgenus merge.",
    "taxonRank",              "string",   "",                              "Taxonomic rank NEON published for the identification (species, subspecies, speciesGroup, genus, family, ...), from the expert table where available. Subspecies rows are counted under their species in scientificName.",
    "species_level",          "boolean",  "TRUE/FALSE",                    "TRUE when resolved to species. Subspecies are merged into their species; a species-group call counts only when no member species was caught at the site. Richness, diversity, ordination and indicator metrics use TRUE rows only; total abundance uses all rows.",
    "individualCount",        "integer",  "individuals",                   "Number of individuals on a catch row; zero on an effort anchor and not itself a taxon observation.",
    "trapnights",             "numeric",  "trap-nights",                   "Opportunity-complete plot x bout effort: sum of trappingDays over distinct collected trapID records.",
    "cpn_per_100_trapnights", "numeric",  "individuals / 100 trap-nights", "On catch rows, effort-normalised contribution = 100 x individualCount / trapnights. Empty on effort anchors, missing effort and long deployments.",
    "source",                 "string",   "",                              "'neon' = real NEON records; 'demo' = illustrative sample data."
  )
}

# ---------------------------------------------------------------------------
# Co-located monthly environmental series, materialised for the data export.
# Builds the date + the driver columns the app overlays (precip / temp / green-up
# etc.) plus a per-driver _n month-count from a site's env bundle (load_site_env).
# Returns NULL when no env bundle exists for the site. Columns are emitted in a
# stable order so the env codebook can iterate the SAME keep-vector (no drift).
# ---------------------------------------------------------------------------
beetle_env_export <- function(env) {
  if (is.null(env) || !nrow(env)) return(NULL)
  e <- env; e$date <- as.Date(e$date)
  cols <- c("precip_mm", "temp_c", "greenup_pct", "flowering_pct", "fruiting_pct")
  have <- intersect(cols, names(e))
  if (!length(have)) return(NULL)
  out <- data.frame(date = e$date, stringsAsFactors = FALSE)
  for (cc in have) out[[cc]] <- suppressWarnings(as.numeric(e[[cc]]))
  out <- out[order(out$date), , drop = FALSE]
  # one _n column per driver = how many non-NA months back that driver (honest
  # coverage, mirrors ENV_MIN_MONTHS gating).
  for (cc in have) out[[paste0(cc, "_n")]] <- sum(!is.na(out[[cc]]))
  attr(out, "drivers") <- have
  tibble::as_tibble(out)
}

# Codebook for the env export — built by iterating the ACTUAL emitted columns so
# it can never drift from beetle_env_export()'s output.
beetle_env_codebook <- function(env_df) {
  if (is.null(env_df)) return(NULL)
  unit_lut <- c(precip_mm = "mm/month (sum)", temp_c = "deg C (monthly mean)",
                greenup_pct = "% of plants leafing out", flowering_pct = "% of plants in flower",
                fruiting_pct = "% of plants in fruit")
  def_lut <- c(
    date          = "First day of the calendar month the value summarises.",
    precip_mm     = "Total monthly precipitation at the site (NEON DP1.00044.001).",
    temp_c        = "Mean monthly air temperature at the site (NEON DP1.00002.001).",
    greenup_pct   = "Share of monitored plants leafing out that month (NEON DP1.10055.001).",
    flowering_pct = "Share of monitored plants in flower that month (NEON DP1.10055.001).",
    fruiting_pct  = "Share of monitored plants in fruit that month (NEON DP1.10055.001).")
  rows <- lapply(names(env_df), function(cc) {
    base <- sub("_n$", "", cc); is_n <- grepl("_n$", cc)
    data.frame(
      column     = cc,
      type       = if (cc == "date") "date" else "numeric",
      units      = if (is_n) "# months" else unname(unit_lut[base] %||% ""),
      definition = if (is_n) sprintf("Number of non-NA monthly values of %s for this site (coverage).", base)
                   else unname(def_lut[cc] %||% ""),
      stringsAsFactors = FALSE)
  })
  tibble::as_tibble(do.call(rbind, rows))
}

# ---------------------------------------------------------------------------
# beetle_qc(): site-level data-quality review flags for the loaded bundle.
# Returns ranked "verify, not wrong" flags PLUS the exact offending rows behind
# each, so the UI lists them (clickable) and the user can download a per-flag CSV
# and a full QC report. Ported from the suite's bird_qc()/mos_qc() contract:
#   out <- list(flags = <ranked list of {level,title,key,n,detail}>,
#               sets  = <named list: key -> data.frame of the flagged rows>)
# Flagged rows are RETAINED, never deleted. Thresholds are data-derived and
# domain-grounded so the system stays near-zero "high" on clean NEON data.
#   high = a result that reads BACKWARDS unless you know the caveat
#          (an introduced European carabid is the dominant "signature" species)
#   warn = worth a look (a high coarse-ID share; one species swamps the catch)
#   info = a transparency note (names not resolved to one species; singleton-heavy tail)
# `d` is the cleaned long table (clean_beetle output) for ONE site.
# ---------------------------------------------------------------------------
beetle_qc <- function(d) {
  out <- list(flags = list(), sets = list())
  if (is.null(d) || !nrow(d)) return(out)
  pb_all <- tryCatch(beetle_plot_bouts(d), error = function(e) NULL)
  sy_all <- tryCatch(beetle_site_years(d), error = function(e) NULL)
  d_all <- d
  d <- beetle_catches(d)
  if (is.null(d) || !nrow(d)) {
    out <- .qc_long_deployments(out, pb_all, sy_all, d_all)
    return(out)
  }
  cols <- intersect(c("siteID", "plotID", "collectDate", "year", "taxonID",
                      "scientificName", "taxonRank", "species_level",
                      "individualCount", "trapnights", "traps_sampled"), names(d))
  tidy <- function(rows, label) {
    rows <- rows[!is.na(rows)]; if (!length(rows)) return(NULL)
    x <- d[rows, cols, drop = FALSE]; if (!nrow(x)) return(NULL); x$flag <- label; x
  }
  add <- function(level, title, key, rows, detail) {
    rows <- unique(rows[!is.na(rows)]); n <- length(rows); if (!n) return(invisible())
    out$flags[[length(out$flags) + 1L]] <<- list(level = level, title = title,
      key = key, n = n, detail = detail)
    out$sets[[key]] <<- tidy(rows, title)
  }

  sl  <- d$species_level %in% TRUE
  ind <- suppressWarnings(as.numeric(d$individualCount))
  tot_ind <- sum(ind, na.rm = TRUE)

  # 1 (HIGH) — the most-abundant SPECIES is an introduced European carabid.
  # A "dominant" or "#1" label then reads backwards: a numerically dominant
  # non-native status changes how a simple "dominant species" label is read.
  sp_ind <- tapply(ind[sl], d$scientificName[sl], sum, na.rm = TRUE)
  if (length(sp_ind)) {
    dom <- names(sp_ind)[which.max(sp_ind)]
    if (length(dom) && is_introduced(dom))
      add("high", sprintf("Dominant species is introduced (%s)", dom), "introduced",
          which(sl & is_introduced(d$scientificName)),
          sprintf("%s, the most abundant named beetle here, is an introduced European carabid, not native. Dominance describes this pitfall catch only; it does not diagnose habitat condition or site health. The rows behind this flag are every catch of an introduced species at this site.", dom))
  }

  # 2 (WARN) — high coarse-ID share. When a large share of INDIVIDUALS is left at
  # genus/family (not resolved to species), richness/diversity (species-level only)
  # rest on a thin slice of the catch. Threshold is the suite default 25% of
  # individuals unresolved; the flagged rows are the unresolved catch itself.
  pct_higher <- if (tot_ind > 0) 100 * sum(ind[!sl], na.rm = TRUE) / tot_ind else 0
  if (pct_higher >= 25)
    add("warn", sprintf("Coarse IDs: %.0f%% of the catch isn't named to species", pct_higher),
        "coarse",
        which(!sl),
        sprintf("%.0f%% of the individuals here are not resolved to a single species (genus or family IDs such as 'Bembidion sp.' or 'Carabidae', or a species-group call whose member species is already counted). Those are kept in total abundance but excluded from richness, diversity, the ordination and indicators, so the diversity story rests on the named slice. Worth knowing how much of the community is unresolved.", pct_higher))

  # 3 (WARN) — one species swamps the catch. When a single species is >=60% of all
  # named individuals, the community is very uneven; verify it isn't a sampling or
  # ID artifact (e.g. a pitfall over-catching one fast surface hunter).
  if (length(sp_ind)) {
    top_sp <- names(sp_ind)[which.max(sp_ind)]
    top_sh <- if (sum(sp_ind) > 0) 100 * max(sp_ind) / sum(sp_ind) else 0
    if (top_sh >= 60)
      add("warn", sprintf("One species is %.0f%% of the named catch (%s)", top_sh, top_sp),
          "dominance",
          which(sl & d$scientificName == top_sp),
          sprintf("%s alone is %.0f%% of every named beetle caught here. Pitfall catch tracks activity x density, so a fast, large, surface-active hunter can swamp the trap without being that much more abundant. Read the diversity numbers with that in mind; the rows are every catch of this species.", top_sp, top_sh))
  }

  # 4 (WARN) — bouts missing trap-night effort. A plot x bout with catch but no
  # trapnights can't be effort-normalised, so it's dropped from the per-trap-night
  # denominator (counts still appear in totals). Flag the affected rows.
  tn <- suppressWarnings(as.numeric(d$trapnights))
  no_eff <- which((is.na(tn) | tn <= 0) & is.finite(ind) & ind > 0)
  if (length(no_eff))
    add("warn", "Catch with no trap-night effort", "noeffort", no_eff,
        "These records have beetles counted but no usable trap-night effort, so they can't be turned into a catch-per-100-trap-nights rate and drop out of the effort-normalised metrics (they still count toward raw totals). A trapping record with no recorded effort is unusable for fair site comparison.")

  # 5 (INFO) - names not resolved to one species (transparency list): genus or
  # family IDs, plus species-group calls whose member species is already counted
  # (the species merge leaves those off the species list). Distinct from the WARN
  # threshold: this always lists the unresolved rows so they're inspectable even
  # when the coarse share is modest. The flag key stays "higher".
  add("info", "Names not resolved to one species", "higher",
      which(!sl),
      "Rows whose name does not resolve to a single species: genus or family IDs, and species-group calls whose member species is already counted. They are kept in total abundance and listed here for transparency, but excluded from every richness-type metric (richness, Hill numbers, rarefaction, accumulation, ordination, indicators), so counting them as species can't inflate diversity.")

  # 6 (INFO) — singleton-heavy tail. Many species seen as a single individual is a
  # normal hallmark of under-sampling, not an error; it means richness is a minimum
  # and the accumulation curve hasn't flattened. Flag the singleton species' rows.
  if (length(sp_ind)) {
    singles <- names(sp_ind)[sp_ind == 1]
    if (length(singles) >= 5)
      add("info", sprintf("%d species seen just once (singletons)", length(singles)),
          "singletons",
          which(sl & d$scientificName %in% singles),
          sprintf("%d of the named species were each caught as a single individual. A long singleton tail is the normal fingerprint of an under-sampled community: richness here is a minimum, and more trapping would likely turn up more species. It is not a data error, just a note on how to read the richness number.", length(singles)))
  }

  out <- .qc_long_deployments(out, pb_all, sy_all, d_all)

  # rank the flags high -> warn -> info for display
  if (length(out$flags)) {
    ord <- order(match(vapply(out$flags, function(f) f$level, ""), c("high", "warn", "info")))
    out$flags <- out$flags[ord]
  }
  out
}

# Long deployments (WARN when a year loses its rate, else INFO): plot-bouts whose
# traps stayed open more than LONG_DEPLOYMENT_DAYS days on average. They are left
# out of every rate, so this flag lists them rather than warning about a number.
# The rows are the plot-bouts themselves (zero-catch ones included), with the
# days per trap and the beetles they caught.
.qc_long_deployments <- function(out, pb, sy, d) {
  if (is.null(pb) || !any(pb$long)) return(out)
  lp <- pb[pb$long, , drop = FALSE]
  lp <- lp[order(lp$collectDate, lp$plotID), , drop = FALSE]
  catches <- beetle_catches(d)
  caught <- if (!is.null(catches) && nrow(catches))
    tapply(catches$individualCount, .plot_bout_key(catches), sum, na.rm = TRUE) else numeric(0)
  n_caught <- as.numeric(caught[.plot_bout_key(lp)]); n_caught[is.na(n_caught)] <- 0
  normal <- pb$days_per_trap[!pb$long]
  med <- if (length(normal) && any(is.finite(normal))) stats::median(normal, na.rm = TRUE) else NA_real_
  # Years that lost their rate to long deployments, not to a missing record.
  lost <- if (is.null(sy)) integer(0) else if ("unavailable_why" %in% names(sy))
    sy$year[sy$unavailable_why %in% "long"] else sy$year[sy$unavailable %in% TRUE]
  title <- sprintf("%d plot-bout%s left open more than %d days", nrow(lp),
                   if (nrow(lp) == 1) "" else "s", LONG_DEPLOYMENT_DAYS)
  # One number when the shortest and longest round the same (GUAN: 28 days).
  lo <- sprintf("%.0f", min(lp$days_per_trap)); hi <- sprintf("%.0f", max(lp$days_per_trap))
  detail <- paste0(
    sprintf("Traps in %s stayed open %s days on average%s. ",
            if (nrow(lp) == 1) "this plot-bout" else "these plot-bouts",
            if (identical(lo, hi)) lo else paste(lo, "to", hi),
            if (is.finite(med)) sprintf(" (the usual bout here ran %.0f)", med) else ""),
    "Catch from them does not compare with a normal bout, so their beetles and trap-nights are left out of every rate and kept in the raw totals.",
    if (length(lost)) sprintf(" In %s most trap-nights came from such traps, so %s no comparable rate.",
                              paste(lost, collapse = " and "),
                              if (length(lost) == 1) "that year has" else "those years have") else "")
  out$flags[[length(out$flags) + 1L]] <- list(level = if (length(lost)) "warn" else "info",
    title = title, key = "longdeploy", n = nrow(lp), detail = detail)
  out$sets[["longdeploy"]] <- data.frame(
    siteID = lp$siteID, plotID = lp$plotID, collectDate = lp$collectDate, year = lp$year,
    traps_sampled = lp$traps_sampled, trapnights = lp$trapnights,
    days_per_trap = round(lp$days_per_trap, 1), individualCount = n_caught,
    flag = title, stringsAsFactors = FALSE)
  out
}

# Full QC report: every flagged row across all flags, bound into one frame. The
# long-deployment set carries plot-bout columns the catch sets do not, so bind
# by name and leave the gaps empty.
beetle_qc_report <- function(d) {
  q <- beetle_qc(d); if (!length(q$sets)) return(NULL)
  sets <- lapply(q$sets, function(s) { s <- as.data.frame(s, stringsAsFactors = FALSE)
    s$collectDate <- as.character(s$collectDate); s })
  as.data.frame(dplyr::bind_rows(sets), stringsAsFactors = FALSE)
}

# ---------------------------------------------------------------------------
# build_beetle_effort() resolves the field table at its physical trap grain before
# aggregating to plot x collection bout. NEON documents one expected bet_fielddata
# record per trapID x plotID x collectDate; sampleCollected == "Y" distinguishes
# a collected sample from an impractical/missed scheduled record. Exact duplicate
# trap records collapse; conflicting effort for the same physical key fails closed.
# .beetle_collected_traps() is the trap-grain step (one row per collected trap
# sample, every field column kept); beetle_sort_evidence() reads it too.
# ---------------------------------------------------------------------------
build_beetle_effort <- function(raw) {
  fd <- .beetle_collected_traps(raw)
  fd %>%
    dplyr::group_by(.data$siteID, .data$plotID, .data$collectDate) %>%
    dplyr::summarise(
      trapnights = sum(.data$.days),
      traps_sampled = dplyr::n_distinct(.data$trapID),
      effort_records = dplyr::n(),
      .groups = "drop"
    ) %>%
    dplyr::arrange(.data$siteID, .data$collectDate, .data$plotID)
}

.beetle_collected_traps <- function(raw) {
  fd <- raw$bet_fielddata
  if (is.null(fd) || !nrow(fd)) stop("no bet_fielddata table in result")
  fd <- tibble::as_tibble(fd)
  required <- c("siteID", "plotID", "trapID", "collectDate", "sampleCollected")
  missing <- setdiff(required, names(fd))
  if (length(missing)) stop("bet_fielddata missing required columns: ", paste(missing, collapse = ", "))
  dcol <- intersect(c("trappingDays", "daysOfTrapping"), names(fd))
  if (!length(dcol)) stop("bet_fielddata has no trappingDays/daysOfTrapping effort column")

  fd$siteID <- as.character(fd$siteID)
  fd$plotID <- as.character(fd$plotID)
  fd$trapID <- as.character(fd$trapID)
  fd$collectDate <- as.Date(substr(as.character(fd$collectDate), 1, 10))
  fd$.days <- suppressWarnings(as.numeric(as.character(fd[[dcol[1]]])))
  collected <- toupper(trimws(as.character(fd$sampleCollected))) == "Y"
  fd <- fd[collected %in% TRUE & is.finite(fd$.days) & fd$.days > 0 &
             !is.na(fd$collectDate) & nzchar(fd$siteID) & nzchar(fd$plotID) &
             nzchar(fd$trapID), , drop = FALSE]
  if (!nrow(fd)) stop("bet_fielddata has no valid collected trap opportunities")

  fd$.trap_key <- paste(fd$siteID, fd$plotID, fd$trapID, fd$collectDate, sep = "|")
  days_by_key <- split(fd$.days, fd$.trap_key)
  conflicting <- names(days_by_key)[vapply(days_by_key, function(x) {
    length(unique(x[is.finite(x)])) > 1L
  }, logical(1))]
  if (length(conflicting)) {
    stop(sprintf("%d physical trap opportunities have conflicting effort", length(conflicting)))
  }
  fd[!duplicated(fd$.trap_key), , drop = FALSE]
}

# ---------------------------------------------------------------------------
# Was each collected trap sample sorted? (recorded and printed only: lead
# decision 2026-12-09, Phase A)
#
# NEON sorts each collected pitfall sample into bet_sorting child rows by
# sampleType: carabids, invertebrate bycatch and, on rows of their own, vertebrate
# bycatch. From about 2015 every trap's invertebrate bycatch has its own row, so a
# sample that was sorted and held no carabid still leaves one; before that (Rev D,
# 2014) bycatch was pooled by plot and noted on paper, so a missing row says
# nothing about 2013 and 2014. A sample with nothing in it is not described
# anywhere; expect no row (user guide Rev G, protocol NEON.DOC.014050 Revs C to N,
# read by the beetle specialist on 2026-12-09).
#
# beetle_sort_evidence() keeps one row per collected trap sample, the field
# columns below, how many sorting rows of each kind it holds, and
#   sort_status      carabid            any carabid-type row
#                    sorted_no_carabid  no carabid row, at least one invertebrate
#                                       bycatch row
#                    vertebrate_only    vertebrate bycatch rows only
#                    none               no sorting row of a listed type
#   trap_level_year  the site-year holds at least one invertebrate bycatch row
# assemble_beetles() keeps it on the bundle (attribute "sort_evidence") and writes
# each plot-bout's status by the same rule onto its effort anchor. Nothing reads
# them for a number: beetle_plot_bouts(), the no-record rule, the long-deployment
# rule and every rate are as before (scripts/test_sort_status.R).
#
# The sampleType lists, matched lower-case and trimmed. The spellings were not
# checked against a download (no data was pulled for this change): "carabid" and
# "other carabid" are the values ecocomDP keeps as carabids, "invert bycatch" is
# the user guide's, "common carabid" comes from this app's older test fixture, and
# the rest are guesses. A value in no list is printed with its count and counts as
# none of the three, so a misspelt list shows in the refresh log, not as data.
BEETLE_SORT_TYPES <- list(
  carabid        = c("carabid", "other carabid", "common carabid"),
  invert_bycatch = c("invert bycatch", "invertebrate bycatch"),
  vertebrate     = c("vert bycatch herp", "vert bycatch mam", "vert bycatch",
                     "vertebrate bycatch")
)
# Field columns kept per collected trap. A column the download lacks is kept as
# NA with one printed line naming it; sampleFate is kept only when the table has
# it, so its absence prints nothing here (the refresh review counts it).
BEETLE_SORT_FIELD_COLS <- c("sampleID", "sampleCondition", "samplingImpractical",
                            "cupStatus", "lidStatus", "fluidLevel", "sampleFate")
BEETLE_SORT_STATUSES <- c("carabid", "sorted_no_carabid", "vertebrate_only", "none")
# The site bundle's layout. 1 (no "bundle_schema" attribute): catch rows and
# plot-bout effort anchors. 2: also sort_status and trap_level_year on every
# effort anchor and the "sort_evidence" attribute.
BEETLE_BUNDLE_SCHEMA <- 2L
beetle_bundle_schema <- function(b) {
  v <- attr(b, "bundle_schema", exact = TRUE)
  if (is.null(v)) 1L else as.integer(v)
}

# A plain character vector, never a deferred (ALTREP) string: refresh_data.R's
# note on why a bundle must hold plain vectors applies to the evidence too.
.plain_chr <- function(x) {
  x <- as.character(x)
  out <- rep(NA_character_, length(x))
  if (length(x)) out[] <- x
  out
}
.plain_df <- function(df) {
  if (is.null(df) || !is.data.frame(df)) return(df)
  for (nm in names(df)) {
    col <- df[[nm]]
    df[[nm]] <- if (inherits(col, "Date")) as.Date(substr(as.character(col), 1, 10))
                else if (is.character(col) || is.factor(col)) .plain_chr(col)
                else if (is.logical(col)) as.logical(col)
                else if (is.integer(col)) as.integer(col)
                else if (is.numeric(col)) as.numeric(col)
                else col
  }
  as.data.frame(df, stringsAsFactors = FALSE)
}

.sort_type_class <- function(type) {
  t <- tolower(trimws(as.character(type)))
  out <- rep("unlisted", length(t))
  for (k in names(BEETLE_SORT_TYPES)) out[t %in% BEETLE_SORT_TYPES[[k]]] <- k
  out
}

beetle_sort_evidence <- function(raw) {
  traps <- .beetle_collected_traps(raw)
  ok <- function(x) !is.na(x) & nzchar(x)
  missing <- setdiff(BEETLE_SORT_FIELD_COLS, names(traps))
  for (col in setdiff(missing, "sampleFate"))
    message(sprintf("bet_fielddata has no %s column; it is kept as NA", col))
  for (col in missing) traps[[col]] <- NA_character_
  for (col in BEETLE_SORT_FIELD_COLS) traps[[col]] <- trimws(.plain_chr(traps[[col]]))
  traps <- traps[order(traps$siteID, traps$collectDate, traps$plotID, traps$trapID,
                       method = "radix"), , drop = FALSE]
  nt <- nrow(traps)
  t_sid <- trimws(.plain_chr(traps$sampleID))
  t_sid[!ok(t_sid)] <- NA_character_
  t_date <- as.character(traps$collectDate)
  t_key_t <- paste(traps$plotID, traps$trapID, t_date, sep = "|")
  t_key_p <- paste(traps$plotID, t_date, sep = "|")
  t_year <- as.integer(substr(t_date, 1, 4))

  # Every field record, collected or not, to tell "a field row that is not a
  # collected trap" from "no field row".
  fd <- tibble::as_tibble(raw$bet_fielddata)
  fcol <- function(col) if (col %in% names(fd)) trimws(.plain_chr(fd[[col]])) else rep(NA_character_, nrow(fd))
  f_sid <- fcol("sampleID"); f_sid <- f_sid[ok(f_sid)]
  f_date <- as.character(as.Date(substr(fcol("collectDate"), 1, 10)))
  f_key_t <- paste(fcol("plotID"), fcol("trapID"), f_date, sep = "|")
  f_key_p <- paste(fcol("plotID"), f_date, sep = "|")

  # Every bet_sorting row, before the carabid filter.
  srt <- raw$bet_sorting
  srt <- if (is.null(srt) || !nrow(srt)) NULL else tibble::as_tibble(srt)
  ns <- if (is.null(srt)) 0L else nrow(srt)
  scol <- function(col) if (!is.null(srt) && col %in% names(srt)) trimws(.plain_chr(srt[[col]])) else rep(NA_character_, ns)
  s_type <- tolower(scol("sampleType"))
  cls <- .sort_type_class(s_type)
  s_sid <- scol("sampleID"); s_plot <- scol("plotID"); s_trap <- scol("trapID")
  s_site <- scol("siteID")
  s_date <- as.Date(substr(scol("collectDate"), 1, 10))
  s_key_t <- paste(s_plot, s_trap, as.character(s_date), sep = "|")
  s_key_p <- paste(s_plot, as.character(s_date), sep = "|")

  # Join on sampleID. A row with no usable sampleID (blank, or in no field record)
  # falls back to plot, trap and date, then, when it has no trapID, to plot and
  # date: a pooled plot record, shared by every collected trap of the plot-bout.
  route <- rep(NA_character_, ns)
  trap_hit <- rep(NA_integer_, ns)
  sid_usable <- ok(s_sid) & s_sid %in% f_sid
  h <- match(s_sid, t_sid, incomparables = NA)
  r <- sid_usable & !is.na(h)
  trap_hit[r] <- h[r]; route[r] <- "sampleID"
  route[sid_usable & !r] <- "field_not_collected"
  fb <- !sid_usable
  can_t <- fb & ok(s_plot) & ok(s_trap) & !is.na(s_date)
  h <- match(s_key_t, t_key_t); h[!can_t] <- NA_integer_
  r <- !is.na(h)
  trap_hit[r] <- h[r]; route[r] <- "plot_trap_date"
  route[can_t & !r & s_key_t %in% f_key_t] <- "field_not_collected"
  can_p <- fb & !ok(s_trap) & ok(s_plot) & !is.na(s_date)
  pooled <- can_p & s_key_p %in% t_key_p
  route[pooled] <- "plot_date"
  route[can_p & !pooled & s_key_p %in% f_key_p] <- "field_not_collected"
  route[is.na(route)] <- "no_field_row"

  # Rows of each kind per collected trap: its own rows, plus every pooled row of
  # its plot-bout (pooled_rows says how many of them are pooled).
  kinds <- c(carabid = "carabid_rows", invert_bycatch = "bycatch_rows",
             vertebrate = "vertebrate_rows", unlisted = "other_rows")
  per_key <- function(keys) {
    if (!length(keys)) return(integer(nt))
    n <- tapply(rep(1L, length(keys)), keys, sum)
    out <- as.integer(n[t_key_p]); out[is.na(out)] <- 0L; out
  }
  own <- !is.na(trap_hit)
  for (k in names(kinds))
    traps[[kinds[[k]]]] <- tabulate(trap_hit[own & cls == k], nbins = nt) +
      per_key(s_key_p[pooled & cls == k])
  traps$pooled_rows <- per_key(s_key_p[pooled])
  traps$sort_status <- ifelse(traps$carabid_rows > 0, "carabid",
                       ifelse(traps$bycatch_rows > 0, "sorted_no_carabid",
                       ifelse(traps$vertebrate_rows > 0, "vertebrate_only", "none")))

  # A trap-level year holds at least one invertebrate bycatch row: a matched row
  # counts in its trap's site-year, any other in its own.
  row_site <- s_site
  row_year <- as.integer(format(s_date, "%Y"))
  row_site[own] <- traps$siteID[trap_hit[own]]
  row_year[own] <- t_year[trap_hit[own]]
  hp <- match(s_key_p[pooled], t_key_p)
  row_site[pooled] <- traps$siteID[hp]
  row_year[pooled] <- t_year[hp]
  by_years <- unique(paste(row_site, row_year, sep = "|")[cls == "invert_bycatch" &
                                                           ok(row_site) & !is.na(row_year)])
  traps$trap_level_year <- paste(traps$siteID, t_year, sep = "|") %in% by_years

  traps <- .plain_df(traps[, c("siteID", "plotID", "trapID", "collectDate",
                               BEETLE_SORT_FIELD_COLS, unname(kinds), "pooled_rows",
                               "sort_status", "trap_level_year"), drop = FALSE])

  # The sorting rows by sampleType, as published (lower-case, trimmed).
  shown <- ifelse(ok(s_type), s_type, "(blank)")
  types <- sort(unique(shown), method = "radix")
  sample_types <- data.frame(
    sampleType = types,
    class = .sort_type_class(ifelse(types == "(blank)", NA_character_, types)),
    rows = as.integer(vapply(types, function(t) sum(shown == t), numeric(1))),
    in_catch = grepl("carabid", types),   # resolve_beetle_catches() keeps it
    stringsAsFactors = FALSE)
  unl <- sample_types[sample_types$class == "unlisted", , drop = FALSE]
  if (nrow(unl))
    message(sprintf("bet_sorting sampleType values in no list, counted as none of carabid, bycatch or vertebrate: %s",
                    paste(sprintf("'%s' %d row%s", unl$sampleType, unl$rows,
                                  ifelse(unl$rows == 1L, "", "s")), collapse = "; ")))

  routes <- c("sampleID", "plot_trap_date", "plot_date", "field_not_collected", "no_field_row")
  matching <- stats::setNames(vapply(routes, function(x) sum(route == x), integer(1)), routes)
  lost <- route %in% c("field_not_collected", "no_field_row")
  if (any(lost))
    message(sprintf("%d bet_sorting row%s matched no collected trap: %d with no field row, %d whose field row is not a collected sample",
                    sum(lost), if (sum(lost) == 1L) "" else "s",
                    matching[["no_field_row"]], matching[["field_not_collected"]]))
  unmatched <- .plain_df(data.frame(
    siteID = s_site[lost], plotID = s_plot[lost], trapID = s_trap[lost],
    collectDate = s_date[lost], sampleID = s_sid[lost], sampleType = s_type[lost],
    route = route[lost], stringsAsFactors = FALSE))

  # Each plot-bout's status by the same rule, for its effort anchor.
  pb_key <- paste(traps$siteID, traps$plotID, as.character(traps$collectDate), sep = "|")
  rank <- match(traps$sort_status, BEETLE_SORT_STATUSES)
  best <- tapply(rank, pb_key, min)
  tly <- tapply(traps$trap_level_year, pb_key, any)
  plot_bouts <- data.frame(key = names(best), sort_status = BEETLE_SORT_STATUSES[as.integer(best)],
                           trap_level_year = as.logical(tly[names(best)]),
                           stringsAsFactors = FALSE)
  list(traps = traps, sample_types = sample_types, matching = matching,
       unmatched = unmatched, missing_columns = missing, plot_bouts = plot_bouts)
}

# Put the sort evidence on an assembled bundle: the two anchor columns and the
# attributes. A failure here prints one line and leaves the bundle as it was
# (bundle schema 1), so the sort record can never stop a refresh.
.attach_sort_evidence <- function(out, raw) {
  ev <- tryCatch(beetle_sort_evidence(raw), error = function(e) {
    message(sprintf("sort status not recorded: %s", conditionMessage(e)))
    NULL
  })
  if (is.null(ev)) return(out)
  key <- paste(out$siteID, out$plotID, as.character(out$collectDate), sep = "|")
  hit <- match(key, ev$plot_bouts$key)
  anchor <- out$record_type == "effort"
  out$sort_status <- ifelse(anchor, ev$plot_bouts$sort_status[hit], NA_character_)
  out$trap_level_year <- ifelse(anchor, ev$plot_bouts$trap_level_year[hit], NA)
  ev$plot_bouts <- NULL
  attr(out, "sort_evidence") <- ev
  attr(out, "bundle_schema") <- BEETLE_BUNDLE_SCHEMA
  out
}

# resolve_beetle_catches() follows the published table relationships and preserves
# the sorting total. A sorting row is a bulk count for one subsample. Pinned
# individuals override that row one specimen at a time with parataxonomist IDs;
# an expert determination may then override only the matching individualID. The
# residual unpinned count stays at sorting-level taxonomy. This prevents one
# expert specimen from silently relabelling an entire bulk count.
resolve_beetle_catches <- function(raw) {
  if (is.null(raw) || is.null(raw$bet_sorting)) stop("no bet_sorting table in result")
  srt <- tibble::as_tibble(raw$bet_sorting)
  required <- c("sampleID", "subsampleID", "sampleType", "siteID", "plotID",
                "collectDate", "taxonID", "scientificName", "taxonRank",
                "individualCount")
  for (col in required) if (!col %in% names(srt)) srt[[col]] <- NA
  sample_type <- tolower(trimws(as.character(srt$sampleType)))
  srt <- srt[!is.na(sample_type) & grepl("carabid", sample_type), required, drop = FALSE]
  if (!nrow(srt)) {
    return(tibble::tibble(
      siteID = character(), plotID = character(), collectDate = as.Date(character()),
      taxonID = character(), scientificName = character(), taxonRank = character(),
      individualCount = numeric()
    ))
  }
  for (col in c("sampleID", "subsampleID", "siteID", "plotID", "taxonID",
                "scientificName", "taxonRank")) srt[[col]] <- as.character(srt[[col]])
  srt$collectDate <- as.Date(substr(as.character(srt$collectDate), 1, 10))
  srt$individualCount <- suppressWarnings(as.numeric(as.character(srt$individualCount)))
  srt <- unique(srt)
  historical_other <- tolower(trimws(as.character(srt$sampleType))) == "other carabid"
  real_subsample <- !is.na(srt$subsampleID) & nzchar(srt$subsampleID)
  if (anyDuplicated(srt$subsampleID[real_subsample]))
    stop("bet_sorting has conflicting duplicate subsampleID rows")
  srt$.sort_row <- seq_len(nrow(srt))

  # Field sampleID is the authoritative bridge to site / plot / collection date.
  fd <- raw$bet_fielddata
  if (!is.null(fd) && nrow(fd) && "sampleID" %in% names(fd)) {
    fd <- tibble::as_tibble(fd)
    for (col in c("siteID", "plotID", "collectDate")) if (!col %in% names(fd)) fd[[col]] <- NA
    field <- unique(data.frame(
      sampleID = as.character(fd$sampleID),
      siteID = as.character(fd$siteID),
      plotID = as.character(fd$plotID),
      collectDate = as.Date(substr(as.character(fd$collectDate), 1, 10)),
      stringsAsFactors = FALSE
    ))
    real_sample <- !is.na(field$sampleID) & nzchar(field$sampleID)
    if (anyDuplicated(field$sampleID[real_sample]))
      stop("bet_fielddata has conflicting duplicate sampleID metadata")
    hit <- match(srt$sampleID, field$sampleID)
    use <- !is.na(hit)
    srt$siteID[use] <- field$siteID[hit[use]]
    srt$plotID[use] <- field$plotID[hit[use]]
    srt$collectDate[use] <- field$collectDate[hit[use]]
  }

  para <- raw$bet_parataxonomistID
  para_cols <- c("subsampleID", "individualID", "taxonID", "scientificName", "taxonRank")
  if (is.null(para) || !nrow(para)) {
    para <- as.data.frame(stats::setNames(replicate(length(para_cols), character(), simplify = FALSE),
                                          para_cols), stringsAsFactors = FALSE)
  } else {
    para <- tibble::as_tibble(para)
    for (col in para_cols) if (!col %in% names(para)) para[[col]] <- NA
    para <- unique(as.data.frame(para[, para_cols, drop = FALSE], stringsAsFactors = FALSE))
    for (col in para_cols) para[[col]] <- as.character(para[[col]])
    para <- para[!is.na(para$individualID) & nzchar(para$individualID), , drop = FALSE]
    if (anyDuplicated(para$individualID))
      stop("bet_parataxonomistID has conflicting duplicate individualID rows")
  }

  expert <- raw$bet_expertTaxonomistIDProcessed
  expert_cols <- c("individualID", "taxonID", "scientificName", "taxonRank")
  if (is.null(expert) || !nrow(expert)) {
    expert <- as.data.frame(stats::setNames(replicate(length(expert_cols), character(), simplify = FALSE),
                                            expert_cols), stringsAsFactors = FALSE)
  } else {
    expert <- tibble::as_tibble(expert)
    for (col in expert_cols) if (!col %in% names(expert)) expert[[col]] <- NA
    expert <- unique(as.data.frame(expert[, expert_cols, drop = FALSE], stringsAsFactors = FALSE))
    for (col in expert_cols) expert[[col]] <- as.character(expert[[col]])
    expert <- expert[!is.na(expert$individualID) & nzchar(expert$individualID), , drop = FALSE]
    # The product contract expects at most one expert row per individual, but
    # historical data contain a few conflicting duplicates. An ambiguous expert
    # determination must not override the unambiguous parataxonomist record.
    duplicate_expert <- duplicated(expert$individualID) |
      duplicated(expert$individualID, fromLast = TRUE)
    expert <- expert[!duplicate_expert, , drop = FALSE]
  }

  if (nrow(para)) {
    para$.sort_row <- match(para$subsampleID, srt$subsampleID)
    para <- para[!is.na(para$.sort_row), , drop = FALSE]
  } else para$.sort_row <- integer(0)
  if (nrow(para)) {
    hit <- match(para$individualID, expert$individualID)
    for (col in c("taxonID", "scientificName", "taxonRank")) {
      replacement <- expert[[col]][hit]
      use <- !is.na(replacement) & nzchar(replacement)
      para[[col]][use] <- replacement[use]
      fallback <- srt[[col]][para$.sort_row]
      missing <- is.na(para[[col]]) | !nzchar(para[[col]])
      para[[col]][missing] <- fallback[missing]
    }
  }

  pinned_n <- tabulate(para$.sort_row, nbins = nrow(srt))
  invalid_count <- !is.finite(srt$individualCount) | srt$individualCount < 0

  # Early `other carabid` records stored the fine-scale, individual-level result
  # in bet_parataxonomistID. When those enumerated children exceed a blank or
  # placeholder sorting count, their number is the only defensible count. For
  # the modern workflow, bet_sorting remains authoritative: conflicting pinned
  # children are ignored and the sorting taxonomy/count is retained.
  historical_repair <- historical_other & pinned_n > 0 &
    (invalid_count | pinned_n > srt$individualCount)
  srt$individualCount[historical_repair] <- pinned_n[historical_repair]
  invalid_count <- !is.finite(srt$individualCount) | srt$individualCount < 0
  overflow <- !historical_other & !invalid_count & pinned_n > srt$individualCount
  discard_para <- overflow | (!historical_other & invalid_count)
  if (any(discard_para) && nrow(para)) {
    para <- para[!(para$.sort_row %in% which(discard_para)), , drop = FALSE]
    pinned_n <- tabulate(para$.sort_row, nbins = nrow(srt))
  }
  # Invalid rows with no enumerated historical individuals carry no usable
  # abundance evidence. Set them to zero so they cannot fabricate a catch.
  srt$individualCount[invalid_count] <- 0
  residual <- srt$individualCount - pinned_n
  if (any(residual < 0)) stop("unresolved pinned individual count exceeds sorting total")

  pinned <- if (nrow(para)) data.frame(
    siteID = srt$siteID[para$.sort_row],
    plotID = srt$plotID[para$.sort_row],
    collectDate = srt$collectDate[para$.sort_row],
    taxonID = para$taxonID,
    scientificName = para$scientificName,
    taxonRank = para$taxonRank,
    individualCount = 1,
    stringsAsFactors = FALSE
  ) else NULL
  unpinned <- data.frame(
    siteID = srt$siteID,
    plotID = srt$plotID,
    collectDate = srt$collectDate,
    taxonID = srt$taxonID,
    scientificName = srt$scientificName,
    taxonRank = srt$taxonRank,
    individualCount = residual,
    stringsAsFactors = FALSE
  )
  rows <- dplyr::bind_rows(pinned, unpinned) %>%
    dplyr::filter(is.finite(.data$individualCount), .data$individualCount > 0,
                  !is.na(.data$scientificName), nzchar(.data$scientificName)) %>%
    dplyr::group_by(.data$siteID, .data$plotID, .data$collectDate,
                    .data$taxonID, .data$scientificName, .data$taxonRank) %>%
    dplyr::summarise(individualCount = sum(.data$individualCount), .groups = "drop")
  tibble::as_tibble(rows)
}

# assemble_beetles() — turn a neonUtilities loadByProduct() result for
# DP1.10022.001 into a tidy bundle with two explicit row types:
#   catch  = one plot x bout x taxon outcome row
#   effort = one plot x bout opportunity anchor, including zero-carabid bouts
# Both carry plot-bout trap-night effort; only effort rows enter the denominator
# roster, and only catch rows enter taxonomic metrics.
#
# Steps (the canonical EFI/neonDivData recipe, kept pragmatic for a scaffold):
#  1. carabid counts from bet_sorting (all historical carabid sampleType values)
#  2. reconcile pinned individuals through parataxonomist -> expert individualID,
#     conserving the residual unpinned sorting count at sorting taxonomy
#  3. effort: trap-nights per plot × bout from bet_fielddata$daysOfTrapping,
#     summed over the traps actually set. Per-trap-night effort absorbs the 2018
#     change from 4 to 3 traps per plot. In 2023 NEON cut sampling from 10 plots
#     to 6, and the plots it kept can catch more or fewer beetles than the old
#     set, so the 2023 value is not directly comparable with earlier years.
#  4. the sort record (beetle_sort_evidence()): whether each collected trap
#     sample was sorted, kept beside the rows (attribute "sort_evidence", bundle
#     schema 2) with each plot-bout's sort_status and trap_level_year on its
#     effort anchor. No number reads them.
#
# Defensive about column names (NEON renames tables occasionally); a maintainer
# should confirm names once with names(loadByProduct(...)). Used by both the
# live-fetch path (global.R) and the bundle builder (scripts/refresh_data.R).
# ---------------------------------------------------------------------------
assemble_beetles <- function(raw) {
  counts <- resolve_beetle_catches(raw)

  # Resolve effort independently of catch so collected traps with no Carabidae
  # remain in the opportunity roster.
  eff <- build_beetle_effort(raw)
  keys <- c("siteID", "plotID", "collectDate")
  catches <- dplyr::left_join(counts, eff, by = keys) %>%
    dplyr::mutate(
      record_type = "catch",
      sampled_opportunity = FALSE,
      # Keep the output type stable when `counts` has zero rows. Base ifelse()
      # returns logical(0) for an empty condition, which cannot bind to the
      # character-valued effort anchors below.
      effort_status = dplyr::if_else(
        is.finite(.data$trapnights) & .data$trapnights > 0,
        "valid_sample_collected",
        "missing"
      )
    )
  anchors <- eff %>%
    dplyr::mutate(
      taxonID = NA_character_,
      scientificName = NA_character_,
      taxonRank = NA_character_,
      individualCount = 0,
      record_type = "effort",
      sampled_opportunity = TRUE,
      effort_status = "valid_sample_collected"
    )
  out <- dplyr::bind_rows(catches, anchors) %>%
    dplyr::select(dplyr::all_of(c(
      "siteID", "plotID", "collectDate", "taxonID", "scientificName",
      "taxonRank", "individualCount", "trapnights", "traps_sampled",
      "effort_records", "record_type", "sampled_opportunity", "effort_status"
    ))) %>%
    dplyr::arrange(.data$siteID, .data$collectDate, .data$plotID,
                   dplyr::desc(.data$record_type), .data$scientificName)
  out$source <- "neon"
  .attach_sort_evidence(tibble::as_tibble(out), raw)
}

# ---------------------------------------------------------------------------
# Cross-site community ordination (PCoA on Bray-Curtis), base R only.
# Each "sample" is a site x plot x year community; we measure how dissimilar
# every pair of samples is (Bray-Curtis) and lay them out in 2-D so similar
# communities sit close together. Samples from the same biome cluster — the
# classic carabid biogeography picture — without needing the vegan package.
# ---------------------------------------------------------------------------
# Site-years ("SITE|YEAR") whose trap-nights came mostly from long deployments.
.unavailable_site_years <- function(pb) {
  if (is.null(pb) || !nrow(pb)) return(character(0))
  key <- paste(pb$siteID, pb$year, sep = "|")
  share <- tapply(pb$trapnights * pb$long, key, sum) / tapply(pb$trapnights, key, sum)
  names(share)[share > LONG_SHARE_UNAVAILABLE]
}

# The site x year community matrix the ordination reads: rows "SITE|YEAR",
# columns species. Effort: each row is catch per 100 trap-nights, so a year
# with fewer plots or bouts (2023 ran 6 plots, not 10) is not read as a change
# in composition. Long deployments are left out and so are the site-years they
# make unavailable; effort comes from beetle_confirmed_plot_bouts(), so a year
# with no carabid record has no row. Legacy bundles with no effort rows stay on raw counts
# (attr "per_tn" says which). `min_total` is a floor on beetles caught.
community_matrix <- function(d, min_total = 3) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  pb_all <- beetle_confirmed_plot_bouts(d)
  per_tn <- effort_opportunity_complete(d) && !is.null(pb_all) && nrow(pb_all) > 0
  d <- species_only(if (per_tn) beetle_effort_eligible_catches(d) else d)   # named species only
  d <- d[!is.na(d$scientificName) & !is.na(d$individualCount), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  # one community per site x year — the cross-site biogeography unit. Aggregating
  # across plots (was site x plot x year, ~3,100 samples) keeps the ordination
  # legible AND turns the Bray-Curtis matrix + cmdscale eigen — formerly the app's
  # dominant ~4-minute boot cost — into a sub-second build (~380 samples).
  d$sample <- paste(d$siteID, d$year, sep = "|")
  agg <- stats::aggregate(individualCount ~ sample + scientificName, d, sum)
  tab <- stats::xtabs(individualCount ~ sample + scientificName, data = agg)
  mat <- matrix(as.numeric(tab), nrow = nrow(tab),
                dimnames = list(rownames(tab), colnames(tab)))
  mat <- mat[rowSums(mat) >= min_total, , drop = FALSE]   # floor on beetles caught
  if (per_tn) {
    rate_pb <- pb_all[!pb_all$long, , drop = FALSE]
    tn <- tapply(rate_pb$trapnights, paste(rate_pb$siteID, rate_pb$year, sep = "|"), sum)
    keep <- rownames(mat) %in% names(tn) & !(rownames(mat) %in% .unavailable_site_years(pb_all))
    mat <- mat[keep, , drop = FALSE]
    mat <- 100 * mat / as.numeric(tn[rownames(mat)])
  }
  attr(mat, "per_tn") <- per_tn
  mat
}

# Vectorized Bray-Curtis: the numerator sum|x_i - x_j| is the Manhattan distance
# (computed at C level by dist()), and the denominator sum(x_i + x_j) is
# rowSum_i + rowSum_j. Replaces an O(n^2) interpreted R double-loop that
# dominated startup.
bray_curtis <- function(mat) {
  rs <- rowSums(mat)
  D <- as.matrix(stats::dist(mat, method = "manhattan")) / outer(rs, rs, "+")
  D[!is.finite(D)] <- 0; diag(D) <- 0
  D
}

bray_ordination <- function(d, min_total = 3, min_samples = 4) {
  mat <- community_matrix(d, min_total)
  if (is.null(mat) || nrow(mat) < min_samples) return(NULL)
  D <- bray_curtis(mat)
  fit <- tryCatch(stats::cmdscale(stats::as.dist(D), k = 2, eig = TRUE),
                  error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  pts <- fit$points
  out <- tibble::tibble(x = pts[, 1], y = pts[, 2], sample = rownames(mat))
  out$site <- sub("\\|.*", "", out$sample)
  ev <- fit$eig[fit$eig > 0]
  attr(out, "var_explained") <- if (length(ev) >= 2) round(100 * ev[1:2] / sum(ev)) else c(NA, NA)
  out
}

# Per-species, per-site abundance — powers the "range map" species picker.
# `individualCount` is every beetle caught; `cpn` is catch per 100 trap-nights
# (eligible catch over the site's rate trap-nights, `trapnights`), which sizes
# the range-map dots so a site sampled for more years does not draw bigger.
species_site_table <- function(d) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  sp <- species_only(d)             # range maps name species, not genera
  if (is.null(sp) || !nrow(sp)) return(NULL)
  out <- stats::aggregate(individualCount ~ scientificName + siteID, sp, sum)
  pb <- beetle_rate_plot_bouts(d)
  elig <- species_only(beetle_effort_eligible_catches(d))
  tn <- if (!is.null(pb) && nrow(pb)) tapply(pb$trapnights, pb$siteID, sum) else numeric(0)
  ek <- if (!is.null(elig) && nrow(elig))
    tapply(elig$individualCount, paste(elig$scientificName, elig$siteID, sep = "|"), sum, na.rm = TRUE) else numeric(0)
  num <- as.numeric(ek[paste(out$scientificName, out$siteID, sep = "|")]); num[is.na(num)] <- 0
  out$trapnights <- as.numeric(tn[out$siteID])
  out$cpn <- ifelse(is.finite(out$trapnights) & out$trapnights > 0, 100 * num / out$trapnights, NA_real_)
  tibble::as_tibble(out)
}

# ---------------------------------------------------------------------------
# Indicator species (Dufrêne-Legendre IndVal), base R only.
# For each species we find the site it most "belongs" to. IndVal = A x B x 100:
#   A (specificity) = how concentrated the species' abundance is in that site
#   B (fidelity)    = the share of that site's samples where it actually shows up
# A species scores high only when it is both abundant in, AND consistently found
# at, one site — i.e. a genuine signature of that place. Samples are plot x year.
#
# Effort: a sample is every sampled plot-year (zero-catch ones too, from the
# effort rows), with long deployments and the plot-years of a year with no
# carabid record left out (beetle_rate_plot_bouts()). A uses each sample's catch per
# 100 trap-nights, so a plot visited 17 times does not outweigh one visited 4
# times. B counts only plot-years with at least IV_MIN_BOUTS collections, since
# a plot visited twice has little chance to show a species; a site with no such
# plot-year cannot be an indicator site, and a species whose indicator site
# would depend on such a site is left out (see below). Legacy bundles keep the
# raw-count form.
IV_MIN_BOUTS <- 5L
indicator_species <- function(d, min_total = 5) {
  if (is.null(d) || nrow(d) == 0) return(NULL)
  pb <- beetle_rate_plot_bouts(d)
  per_tn <- effort_opportunity_complete(d) && !is.null(pb) && nrow(pb) > 0
  raw <- species_only(d)            # indicators must be actual species
  raw <- raw[!is.na(raw$scientificName) & !is.na(raw$individualCount), , drop = FALSE]
  if (!nrow(raw)) return(NULL)
  tot <- tapply(raw$individualCount, raw$scientificName, sum)
  d <- if (per_tn) species_only(beetle_effort_eligible_catches(d)) else raw
  d <- d[!is.na(d$scientificName) & !is.na(d$individualCount), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  d$sample <- paste(d$siteID, d$plotID, d$year, sep = "|")
  if (per_tn) {
    pb$sample <- paste(pb$siteID, pb$plotID, pb$year, sep = "|")
    samp_tn <- tapply(pb$trapnights, pb$sample, sum)
    samp_bouts <- tapply(as.character(pb$collectDate), pb$sample, function(x) length(unique(x)))
    samp_site <- tapply(pb$siteID, pb$sample, function(x) x[1])
    d <- d[d$sample %in% names(samp_tn), , drop = FALSE]
  } else {
    samp_site <- tapply(d$siteID, d$sample, function(x) x[1])
    samp_tn <- stats::setNames(rep(100, length(samp_site)), names(samp_site))  # raw counts
    samp_bouts <- stats::setNames(rep(IV_MIN_BOUTS, length(samp_site)), names(samp_site))
  }
  n_per_site <- table(samp_site)
  n_fid_site <- table(factor(samp_site[samp_bouts >= IV_MIN_BOUTS], levels = names(n_per_site)))
  sites <- names(n_per_site)
  if (length(sites) < 2) return(NULL)
  ab <- stats::aggregate(individualCount ~ sample + scientificName + siteID, d, sum)
  ab$rate <- 100 * ab$individualCount / as.numeric(samp_tn[ab$sample])
  ab$fid_ok <- as.numeric(samp_bouts[ab$sample]) >= IV_MIN_BOUTS
  keep <- names(tot)[tot >= min_total]
  ab <- ab[ab$scientificName %in% keep, , drop = FALSE]
  if (!nrow(ab)) return(NULL)
  rows <- lapply(unique(ab$scientificName), function(sp) {
    s <- ab[ab$scientificName == sp, , drop = FALSE]
    meanab <- vapply(sites, function(g)
      sum(s$rate[s$siteID == g]) / as.numeric(n_per_site[g]), numeric(1))
    if (sum(meanab) <= 0) return(NULL)
    A <- meanab / sum(meanab)
    B <- vapply(sites, function(g) {
      nf <- as.numeric(n_fid_site[g])
      if (!is.finite(nf) || nf <= 0) return(NA_real_)
      length(unique(s$sample[s$siteID == g & s$individualCount > 0 & s$fid_ok])) / nf
    }, numeric(1))
    iv <- A * B
    if (!any(is.finite(iv))) return(NULL)
    g <- which.max(iv)
    # A site with no plot-year of IV_MIN_BOUTS collections (BARR, where the
    # season allows about 3) has no fidelity, so its IndVal is unknown but at
    # most its specificity. List the species only when its best assessed site
    # beats every unassessed site's specificity, so the indicator site named
    # here is right whatever the missing fidelity would be.
    unassessed <- !is.finite(B)
    if (any(unassessed) && max(A[unassessed]) > iv[g]) return(NULL)
    data.frame(scientificName = sp, indicator_site = sites[g],
               indval = round(100 * iv[g], 1),
               specificity = round(100 * A[g]), fidelity = round(100 * B[g]),
               total = as.integer(tot[sp]), stringsAsFactors = FALSE)
  })
  rows <- rows[!vapply(rows, is.null, logical(1))]
  if (!length(rows)) return(NULL)
  res <- do.call(rbind, rows)
  tibble::as_tibble(res[order(-res$indval), ])
}

# ---------------------------------------------------------------------------
# Environmental overlays — "compare beetle activity with environment". Ported
# from the Small Mammal Tracker (whose author wrote these as pure data/plotly
# utilities to reuse verbatim); the only beetle-specific change is the RESPONSE
# variable in the two correlation functions: monthly catch per 100 trap-nights
# (beetle CPN) instead of the mammal CPUE. See global.R ENV_LAYERS / load_site_env.
# ---------------------------------------------------------------------------

# Shift a monthly env table's dates forward by `lag` months — a driver often
# LEADS the response (a rain pulse precedes the activity it feeds).
shift_env <- function(env, lag = 0) {
  if (is.null(env) || !nrow(env)) return(env)
  env$date <- as.Date(env$date)
  lag <- as.integer(lag %||% 0)
  if (lag != 0) { lt <- as.POSIXlt(env$date); lt$mon <- lt$mon + lag; env$date <- as.Date(lt) }
  env
}

# Monthly beetle CPN time series (per ym): 100 * total individuals / trap-nights,
# where trap-nights = sum over unique (plot, bout). The response both correlation
# helpers below share.
.beetle_cpn_series <- function(d) {
  if (is.null(d) || !nrow(d) || !"ym" %in% names(d)) return(NULL)
  dd <- d[!is.na(d$ym), , drop = FALSE]
  eligible <- beetle_effort_eligible_catches(dd)
  # Same effort as every other rate: long deployments leave numerator and
  # denominator together (eligible catch already drops their beetles), and a
  # year with no carabid record leaves the denominator (beetle_rate_plot_bouts()).
  eff <- beetle_rate_plot_bouts(dd)
  if (is.null(eff) || !nrow(eff)) return(NULL)
  cap <- if (!is.null(eligible) && nrow(eligible))
    stats::aggregate(individualCount ~ ym, eligible, sum, na.rm = TRUE) else
    data.frame(ym = character(0), individualCount = numeric(0))
  eff <- stats::aggregate(trapnights ~ ym, eff, sum, na.rm = TRUE)
  m <- merge(eff, cap, by = "ym", all.x = TRUE)
  m$individualCount[is.na(m$individualCount)] <- 0
  m <- m[m$trapnights > 0, , drop = FALSE]
  if (!nrow(m)) return(NULL)
  m$cpue <- 100 * m$individualCount / m$trapnights   # name 'cpue' to match the ported code
  m$date <- as.Date(paste0(m$ym, "-01"))
  m[order(m$date), c("ym", "date", "cpue")]
}

# Collapse a monthly env table to a 12-point calendar-month climatology (mean of
# each metric across years) for the by-month activity overlay; `lag` rotates the
# months so a leading driver lines up with the activity month.
env_climatology <- function(env, layer, lag = 0) {
  meta <- ENV_LAYERS[[layer]]
  if (is.null(meta) || is.null(env) || !(meta$col %in% names(env))) return(NULL)
  e <- env; e$date <- as.Date(e$date)
  e$.v <- suppressWarnings(as.numeric(e[[meta$col]]))
  e <- e[!is.na(e$.v), , drop = FALSE]
  if (!nrow(e)) return(NULL)
  e$mon <- as.integer(format(e$date, "%m"))
  clim <- stats::aggregate(.v ~ mon, data = e, FUN = mean, na.rm = TRUE)
  lag <- as.integer(lag %||% 0)
  if (lag != 0) clim$mon <- ((clim$mon - 1 + lag) %% 12) + 1
  clim <- clim[order(clim$mon), ]
  clim$value <- round(clim$.v, 1)
  clim[, c("mon", "value")]
}

# Layout spec for an env overlay's secondary axis. Anchor at zero only for
# non-negative ("fillable") drivers; temperature gets a free axis so a negative
# winter mean isn't clamped against an artificial floor.
env_axis_spec <- function(layer, side = "right", overlaying = "y", show = TRUE) {
  meta <- ENV_LAYERS[[layer]]
  if (is.null(meta)) return(list(overlaying = overlaying, side = side, visible = FALSE))
  spec <- list(title = if (show) sprintf("%s (%s)", meta$label, meta$unit) else "",
       overlaying = overlaying, side = side,
       showgrid = FALSE, zeroline = FALSE, color = meta$color, showticklabels = show)
  if (isTRUE(meta$fillable)) spec$rangemode <- "tozero"
  spec
}

# Scan lags 0..max_lag for the strongest DESEASONALIZED correlation between this
# site's monthly beetle CPN and a lagged driver. Both series have their
# calendar-month climatology removed first, so r reflects year-to-year ANOMALIES
# (not the shared "both peak in summer" cycle, which would inflate |r|). Returns
# best lag + Pearson r, or NULL when there's too little monthly overlap.
env_corr_scan <- function(d, env, layer, max_lag = 12) {
  meta <- ENV_LAYERS[[layer]]
  if (is.null(meta) || is.null(env) || !(meta$col %in% names(env))) return(NULL)
  m <- .beetle_cpn_series(d)
  if (is.null(m) || nrow(m) < 8) return(NULL)             # honest monthly-overlap floor
  ev <- env; ev$date <- as.Date(ev$date)
  ev$.v <- suppressWarnings(as.numeric(ev[[meta$col]]))
  ev <- ev[!is.na(ev$.v), c("date", ".v"), drop = FALSE]
  if (!nrow(ev)) return(NULL)
  deseason <- function(val, date) {
    mon <- as.integer(format(date, "%m"))
    clim <- tapply(val, mon, mean, na.rm = TRUE)
    val - as.numeric(clim[as.character(mon)])
  }
  m$cpue <- deseason(m$cpue, m$date)
  ev$.v  <- deseason(ev$.v, ev$date)
  best <- list(lag = NA_integer_, r = NA_real_, n = 0L)
  for (lag in 0:max_lag) {
    e2 <- ev; lt <- as.POSIXlt(e2$date); lt$mon <- lt$mon + lag; e2$date <- as.Date(lt)
    j <- merge(m[, c("date", "cpue")], e2, by = "date")
    if (nrow(j) >= 8 && stats::sd(j$cpue, na.rm = TRUE) > 0 && stats::sd(j$.v, na.rm = TRUE) > 0) {
      r <- suppressWarnings(stats::cor(j$cpue, j$.v))
      if (!is.na(r) && (is.na(best$r) || abs(r) > abs(best$r)))
        best <- list(lag = lag, r = round(r, 2), n = nrow(j))
    }
  }
  if (is.na(best$r)) return(NULL)
  best$label <- meta$label; best$unit <- meta$unit
  best
}

# Month-matched (beetle CPN, lagged driver) pairs for the response scatter.
env_response_points <- function(d, env, layer, lag = 0) {
  meta <- ENV_LAYERS[[layer]]
  if (is.null(meta) || is.null(env) || !(meta$col %in% names(env))) return(NULL)
  m <- .beetle_cpn_series(d)
  if (is.null(m)) return(NULL)
  e <- shift_env(env, lag)
  e$.v <- suppressWarnings(as.numeric(e[[meta$col]]))
  e <- e[!is.na(e$.v), c("date", ".v"), drop = FALSE]
  j <- merge(m[, c("date", "cpue")], e, by = "date")
  if (nrow(j) < 3) return(NULL)
  j$year <- as.integer(format(j$date, "%Y"))
  names(j)[names(j) == ".v"] <- "value"
  tibble::as_tibble(j[order(j$date), c("date", "year", "value", "cpue")])
}

# Best-lag correlation for EVERY available driver, ranked by |r| — the data
# behind the "which driver does activity track best?" panel.
env_corr_all <- function(d, env, max_lag = 12) {
  if (is.null(d) || is.null(env)) return(NULL)
  rows <- lapply(names(ENV_LAYERS), function(k) {
    meta <- ENV_LAYERS[[k]]
    # require real coverage, not just one non-NA month, so a near-empty driver
    # (e.g. fruiting_pct, ~15 months) can't top the ranking on noise.
    if (!(meta$col %in% names(env)) || !env_has_min_coverage(env[[meta$col]])) return(NULL)
    sc <- env_corr_scan(d, env, k, max_lag)
    if (is.null(sc)) return(NULL)
    data.frame(layer = k, label = meta$label, color = meta$color,
               lag = sc$lag, r = sc$r, n = sc$n, stringsAsFactors = FALSE)
  })
  rows <- rows[!vapply(rows, is.null, logical(1))]
  if (!length(rows)) return(NULL)
  tibble::as_tibble(do.call(rbind, rows)[order(-abs(do.call(rbind, rows)$r)), ])
}

# Permutation null for the WHOLE driver × lag dredge ------------------------
# env_corr_all() reports the single best |r| out of (n drivers × 13 lags) ≈ 65
# candidates. With only ~8–150 monthly anomalies, the largest of that many
# correlations is sizeable even under pure noise, so a raw "Strong link" verdict
# over-claims. This asks the honest question: how often does a best-of-dredge
# correlation THIS large arise from chance alignment? We circularly rotate every
# env series in time by a random whole-month offset (preserving each driver's
# autocorrelation, its deseasonalized structure, and the drivers' shared
# collinearity) and re-run the full scan, recording the null's max |r|. The
# rotation only destroys the true temporal alignment with the beetle series.
#   p = (1 + #{null max|r| >= observed}) / (1 + #perms)
# Cyclic shifts give at most n-1 distinct permutations, so a thin series honestly
# yields a coarse, conservative p (e.g. n = 8 -> floor ~ 1/8) rather than a
# falsely precise one. Seeded so the p is stable across re-renders.
env_corr_pvalue <- function(d, env, max_lag = 12, nperm = 99, min_n = 8) {
  if (is.null(d) || is.null(env)) return(NULL)
  m <- .beetle_cpn_series(d)
  if (is.null(m) || nrow(m) < min_n) return(NULL)
  # deseasonalize a value vector by removing its per-calendar-month climatology
  deseason_vec <- function(val, dt) {
    mon  <- as.integer(format(dt, "%m"))
    clim <- tapply(val, mon, mean, na.rm = TRUE)
    val - as.numeric(clim[as.character(mon)])
  }
  midx <- function(dt) { lt <- as.POSIXlt(dt); 12L * (lt$year + 1900L) + lt$mon }  # integer month index

  bdate  <- as.Date(m$date)
  b_anom <- deseason_vec(m$cpue, bdate)
  bm     <- midx(bdate)

  ev <- env; ev$date <- as.Date(ev$date); ev <- ev[order(ev$date), , drop = FALSE]
  evm  <- midx(ev$date)
  cols <- intersect(vapply(ENV_LAYERS, function(z) z$col, character(1)), names(ev))
  # same coverage floor as env_corr_all(): a near-empty driver (e.g. fruiting_pct)
  # must not enter the dredge OR its null, so the observed best |r| and the null
  # are computed over the SAME driver set.
  cols <- cols[vapply(cols, function(cc) env_has_min_coverage(ev[[cc]]), logical(1))]
  if (!length(cols)) return(NULL)

  # Lay beetle + every driver on ONE dense monthly axis (NA for gaps), so a lag
  # is a cheap vector shift and a rotation is a cheap index permute — no merge()
  # in the inner loop. ~250x faster than re-running the full scan per permutation.
  allm <- seq.int(min(c(bm, evm)), max(c(bm, evm)))
  M    <- length(allm)
  bvec <- rep(NA_real_, M); bvec[match(bm, allm)] <- b_anom
  drivers <- lapply(cols, function(cc) {
    v <- suppressWarnings(as.numeric(ev[[cc]])); keep <- !is.na(v)
    if (!any(keep)) return(NULL)
    vec <- rep(NA_real_, M); vec[match(evm[keep], allm)] <- deseason_vec(v[keep], ev$date[keep]); vec
  })
  drivers <- drivers[!vapply(drivers, is.null, logical(1))]
  if (!length(drivers)) return(NULL)

  # strongest |r| over all (driver, lag) pairs; beetle[t] vs driver[t - lag]
  best_absr <- function(dvs) {
    best <- NA_real_
    for (vec in dvs) for (L in 0:max_lag) {
      ds <- if (L == 0) vec else c(rep(NA_real_, L), vec[seq_len(M - L)])
      ok <- is.finite(bvec) & is.finite(ds)
      if (sum(ok) >= min_n) {
        bx <- bvec[ok]; dx <- ds[ok]
        if (stats::sd(bx) > 0 && stats::sd(dx) > 0) {
          r <- abs(suppressWarnings(stats::cor(bx, dx)))
          if (is.finite(r) && (is.na(best) || r > best)) best <- r
        }
      }
    }
    best
  }
  observed <- best_absr(drivers)
  if (!is.finite(observed) || M < min_n + 1L) return(NULL)

  old <- if (exists(".Random.seed", envir = .GlobalEnv)) get(".Random.seed", envir = .GlobalEnv) else NULL
  on.exit(if (!is.null(old)) assign(".Random.seed", old, envir = .GlobalEnv), add = TRUE)
  set.seed(7L)
  shifts <- sample(seq_len(M - 1L), min(nperm, M - 1L))   # distinct non-zero circular shifts
  null_max <- vapply(shifts, function(k) {
    idx <- ((seq_len(M) - 1L + k) %% M) + 1L              # same rotation for every driver -> keeps collinearity
    best_absr(lapply(drivers, function(vec) vec[idx]))
  }, numeric(1))
  null_max <- null_max[is.finite(null_max)]
  if (!length(null_max)) return(NULL)
  list(observed  = round(observed, 2),
       p         = (1 + sum(null_max >= observed - 1e-9)) / (1 + length(null_max)),
       nperm     = length(null_max),
       n_search  = length(drivers) * (max_lag + 1L),
       n_drivers = length(drivers))
}

# Minimum non-NA months a driver must have to ENTER the dredge. A column that is
# present but near-empty (e.g. fruiting_pct: ~15 non-NA months at SRER, inherited
# verbatim from the mammal app) is not "empty" — the any(!is.na()) test passes — so
# it can still win the best-of-dredge on 15 points of noise. Requiring >= 2 years
# of monthly coverage drops that thin column from BOTH the ranking and its
# permutation null, so neither ranks a driver on a sliver of data.
ENV_MIN_MONTHS <- 24L
env_has_min_coverage <- function(v) sum(!is.na(v)) >= ENV_MIN_MONTHS

# ec_corr_color() — single source of truth for the hue of a (driver, r) pair:
# identity->hue family, direction->pole (only where sign is ALSO geometric),
# magnitude->loudness (weak links fade to the surface; |r|<0.2 -> neutral grey).
EC_CORR_POLES <- list(
  precip  = list(pos = c("#1f6fb2", "#5aa9e6"), neg = c("#b07a35", "#d8a85a")),
  temp    = list(pos = c("#d9480f", "#ff7a45"), neg = c("#2f7fb5", "#6cc4ec")),
  flower  = list(pos = c("#c2255c", "#f06595"), neg = c("#7a8a99", "#9aa7b5")),
  greenup = list(pos = c("#2b8a3e", "#69db7c"), neg = c("#9c6644", "#c08457")),
  fruit   = list(pos = c("#9c6644", "#c08457"), neg = c("#2f7fb5", "#6cc4ec"))
)
blend_hex <- function(a, b, w) {
  ca <- grDevices::col2rgb(a); cb <- grDevices::col2rgb(b)
  m <- round(ca * (1 - w) + cb * w)
  grDevices::rgb(m[1], m[2], m[3], maxColorValue = 255)
}
ec_corr_color <- function(layer, r, dark = FALSE) {
  if (length(r) != 1 || is.na(r)) return("#8a97a8")
  s <- abs(r)
  if (s < 0.2) return("#8a97a8")
  pole <- EC_CORR_POLES[[layer]]
  base <- if (is.null(pole)) (ENV_LAYERS[[layer]]$color %||% "#8a97a8")
          else (if (r >= 0) pole$pos else pole$neg)[[if (dark) 2L else 1L]]
  surf <- if (dark) "#18241f" else "#ffffff"
  w <- if (s >= 0.6) 0 else if (s >= 0.35) 0.15 else 0.40
  blend_hex(base, surf, w)
}

# Where to put each point's text label so labels of close points do not sit on
# top of each other. x and y are the plotted values; a label is about `w` of the
# x range wide and `h` of the y range tall. Each point takes the first of top,
# bottom, right, left whose label box clears every label already placed and
# every other point; with no clear side it keeps the one with the least overlap.
label_positions <- function(x, y, w = 0.13, h = 0.09) {
  n <- length(x); if (!n) return(character(0))
  nx <- (x - min(x)) / max(diff(range(x)), 1e-9); ny <- (y - min(y)) / max(diff(range(y)), 1e-9)
  side <- c("top center", "bottom center", "middle right", "middle left")
  off <- list(c(0, h), c(0, -h), c(w / 2 + 0.03, 0), c(-w / 2 - 0.03, 0))
  # a label's text is a little shorter than the step that lifts it off its point
  th <- 0.8 * h
  hit <- function(cx, cy, bx, by, bw = w, bh = th) abs(cx - bx) < (w + bw) / 2 & abs(cy - by) < (th + bh) / 2
  out <- character(n); lx <- ly <- rep(NA_real_, n)
  for (i in order(-ny, nx)) {
    cost <- vapply(seq_along(side), function(k) {
      cx <- nx[i] + off[[k]][1]; cy <- ny[i] + off[[k]][2]
      placed <- which(!is.na(lx))
      sum(hit(cx, cy, lx[placed], ly[placed])) + sum(hit(cx, cy, nx[-i], ny[-i], 0.03, 0.05)) +
        (cx < -0.02 || cx > 1.02) + 0.01 * (k - 1)
    }, numeric(1))
    k <- which.min(cost); out[i] <- side[k]; lx[i] <- nx[i] + off[[k]][1]; ly[i] <- ny[i] + off[[k]][2]
  }
  out
}
