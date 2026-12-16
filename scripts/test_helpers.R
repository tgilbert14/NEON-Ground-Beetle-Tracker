#!/usr/bin/env Rscript

suppressMessages({
  library(dplyr)
  library(tibble)
})
source("R/helpers.R")

assert <- function(ok, msg) {
  if (!isTRUE(ok)) stop(msg, call. = FALSE)
}
expect_error <- function(expr, pattern) {
  msg <- tryCatch({ force(expr); NA_character_ }, error = function(e) conditionMessage(e))
  assert(!is.na(msg) && grepl(pattern, msg), paste("expected error matching", shQuote(pattern)))
}

# Two valid sampled plot-bouts (four traps, 20 trap-nights), one of which caught
# no Carabidae. P3 has a catch row but no collected field opportunity and must not
# enter any effort-normalized numerator. The first trap row is duplicated exactly
# to prove physical effort is deduplicated rather than multiplied.
field <- data.frame(
  siteID = rep("TEST", 6),
  plotID = c("P1", "P1", "P1", "P2", "P2", "P3"),
  trapID = c("A", "A", "B", "A", "B", "A"),
  sampleID = c("S1", "S1", "S2", "S3", "S4", "S5"),
  collectDate = as.Date(rep("2024-06-10", 6)),
  sampleCollected = c("Y", "Y", "Y", "Y", "Y", "N"),
  trappingDays = c(5, 5, 5, 5, 5, 5),
  stringsAsFactors = FALSE
)
sorting <- data.frame(
  siteID = c("TEST", "TEST", "TEST"),
  plotID = c("P1", "P1", "P3"),
  sampleID = c("S1", "S2", "S5"),
  subsampleID = c("SS1", "SS2", "SS3"),
  collectDate = as.Date(rep("2024-06-10", 3)),
  sampleType = c("carabid", "common carabid", "other carabid"),
  taxonID = c("T1", "T2", "T3"),
  scientificName = c("Pterostichus sp.", "Carabus nemoralis", "Amara sp."),
  taxonRank = c("genus", "species", "genus"),
  individualCount = c(3, 2, 4),
  stringsAsFactors = FALSE
)
expert <- data.frame(
  individualID = "I1",
  taxonID = "T1E",
  scientificName = "Pterostichus melanarius",
  taxonRank = "species",
  stringsAsFactors = FALSE
)
para <- data.frame(
  subsampleID = "SS1",
  individualID = "I1",
  taxonID = "T1P",
  scientificName = "Pterostichus mutus",
  taxonRank = "species",
  stringsAsFactors = FALSE
)
raw <- list(
  bet_fielddata = field,
  bet_sorting = sorting,
  bet_parataxonomistID = para,
  bet_expertTaxonomistIDProcessed = expert
)

assembled <- assemble_beetles(raw)
d <- clean_beetle(assembled)
assert(nrow(beetle_effort_rows(d)) == 2L, "zero-carabid P2 must remain an effort opportunity")
assert(effort_opportunity_complete(d), "new bundle must advertise explicit effort anchors")
assert(identical(as.numeric(effort_trapnights(d)), 20), "duplicate trap row must not inflate 20 trap-nights")
assert(all(beetle_effort_rows(d)$traps_sampled == 2L), "each valid plot-bout must contain two distinct traps")
assert(any(d$scientificName == "Pterostichus melanarius", na.rm = TRUE), "expert name must override provisional name")
assert(sum(beetle_catches(d)$individualCount) == sum(sorting$individualCount),
       "individual-level taxonomy reconciliation must conserve sorting totals")
expert_count <- d$individualCount[d$record_type == "catch" &
                                  d$scientificName %in% "Pterostichus melanarius"]
residual_count <- d$individualCount[d$record_type == "catch" &
                                    d$scientificName %in% "Pterostichus sp."]
assert(length(expert_count) == 1L && expert_count == 1,
       "one expert specimen must not relabel the entire sorting count")
assert(length(residual_count) == 1L && residual_count == 2,
       "unpinned residual count must retain sorting-level taxonomy")
assert(any(d$record_type == "catch" & d$plotID == "P3" & d$effort_status == "missing"),
       "catch with no collected opportunity must remain visible but effort-ineligible")

ct <- community_table(d)
assert(ct$individuals[ct$scientificName == "Pterostichus melanarius"] == 1,
       "expert-reconciled individual must remain visible")
assert(ct$cpn[ct$scientificName == "Pterostichus melanarius"] == 5,
       "activity-density must use all 20 trap-nights")
assert(ct$cpn[ct$scientificName == "Pterostichus sp."] == 10,
       "unpinned sorting-level individuals retain an honest coarse-ID rate")
assert(ct$cpn[ct$scientificName == "Carabus nemoralis"] == 10,
       "legacy common-carabid sampleType must be retained")
assert(is.na(ct$cpn[ct$scientificName == "Amara sp."]),
       "catch without matched effort must not receive a fabricated rate")

seas <- seasonality(d)
assert(nrow(seas) == 1L && abs(seas$cpn - 25) < 1e-10,
       "pooled activity must be 5 eligible individuals / 20 trap-nights x 100")
occ <- occupancy_table(d, min_samples = 1)
assert(attr(occ, "opportunity_complete"), "detection denominator must be opportunity-complete")
assert(attr(occ, "n_samp") == 2L, "detection denominator must include zero-carabid P2")
assert(all(occ$occ == 50), "each eligible species occurred in one of two sampled plot-bouts")

qc <- beetle_qc(d)
assert("noeffort" %in% names(qc$sets), "unmatched positive catch must remain in QC")

# Historical `other carabid` rows kept fine-scale enumerated individuals in the
# parataxonomist table, including records with a blank placeholder sorting count.
raw_historical <- raw
raw_historical$bet_sorting <- sorting[1, , drop = FALSE]
raw_historical$bet_sorting$sampleType <- "other carabid"
raw_historical$bet_sorting$individualCount <- NA
raw_historical$bet_parataxonomistID <- rbind(
  para,
  transform(para, individualID = "I2", taxonID = "T2P",
            scientificName = "Pterostichus adstrictus")
)
raw_historical$bet_expertTaxonomistIDProcessed <- NULL
historical <- resolve_beetle_catches(raw_historical)
assert(sum(historical$individualCount) == 2,
       "enumerated historical other-carabid individuals must supply the legacy count")

# Modern sorting totals remain authoritative if child pin rows conflict.
raw_overflow <- raw_historical
raw_overflow$bet_sorting$sampleType <- "carabid"
raw_overflow$bet_sorting$individualCount <- 1
modern <- resolve_beetle_catches(raw_overflow)
assert(nrow(modern) == 1L && modern$scientificName == "Pterostichus sp." &&
         modern$individualCount == 1,
       "modern pin/count conflicts must fall back to the authoritative sorting row")

# Conflicting expert rows are ambiguous; retain the para determination instead
# of allowing either expert row to relabel the specimen.
raw_ambiguous_expert <- raw
raw_ambiguous_expert$bet_expertTaxonomistIDProcessed <- rbind(
  expert,
  transform(expert, taxonID = "T1X", scientificName = "Pterostichus adstrictus")
)
ambiguous <- resolve_beetle_catches(raw_ambiguous_expert)
assert(any(ambiguous$scientificName == "Pterostichus mutus"),
       "ambiguous duplicate expert determinations must fall back to para taxonomy")
assert(!any(ambiguous$scientificName %in% c("Pterostichus melanarius", "Pterostichus adstrictus")),
       "ambiguous expert determinations must not override the specimen")

raw_zero <- raw
raw_zero$bet_sorting <- sorting[0, , drop = FALSE]
raw_zero$bet_expertTaxonomistIDProcessed <- NULL
zero_d <- clean_beetle(assemble_beetles(raw_zero))
assert(nrow(zero_d) == 2L && all(zero_d$record_type == "effort"),
       "an all-zero-carabid site still has sampled effort opportunities")
assert(is.null(community_table(zero_d)), "effort anchors must never become taxa")
assert(effort_trapnights(zero_d) == 20, "all-zero site must retain its denominator")

raw_conflict <- raw
raw_conflict$bet_fielddata$trappingDays[2] <- 6
expect_error(build_beetle_effort(raw_conflict), "conflicting effort")

legacy <- clean_beetle(data.frame(
  siteID = "TEST", plotID = "P1", collectDate = as.Date("2024-06-10"),
  taxonID = "T1", scientificName = "Carabus nemoralis", taxonRank = "species",
  individualCount = 2, trapnights = 5, stringsAsFactors = FALSE
))
assert(!effort_opportunity_complete(legacy), "legacy catch-only bundle must remain explicitly incomplete")
assert(effort_trapnights(legacy) == 5, "legacy display fallback remains readable during migration")

# Species key merge (audit item 15, 2026-10-21): subspecies and subgenus variants
# collapse to one binomial, and a species-group call with a member present at the
# site is demoted out of richness but kept in abundance.
assert(species_binomial("Pterostichus (Morphnosoma) melanarius melanarius") ==
         "Pterostichus melanarius", "subgenus and subspecies must collapse to the binomial")
merge_names <- c("Pterostichus melanarius",
                 "Pterostichus (Morphnosoma) melanarius melanarius",
                 "Harpalus pensylvanicus", "Harpalus pensylvanicus/texanus",
                 "Amara aenea/cupreolata", "Bembidion sp.")
merge_ranks <- c("species", "subspecies", "species", "speciesGroup", "speciesGroup", "genus")
merge_counts <- c(4, 3, 5, 2, 1, 6)
merge_fx <- data.frame(
  siteID = "TEST", plotID = "P1", collectDate = as.Date("2024-06-10"),
  taxonID = paste0("T", seq_along(merge_names)), scientificName = merge_names,
  taxonRank = merge_ranks, individualCount = merge_counts, trapnights = 10,
  record_type = "catch", traps_sampled = 3L, effort_records = 3L,
  effort_status = "valid_sample_collected", stringsAsFactors = FALSE)
merge_fx <- rbind(merge_fx, data.frame(
  siteID = "TEST", plotID = "P1", collectDate = as.Date("2024-06-10"),
  taxonID = NA, scientificName = NA, taxonRank = NA, individualCount = 0,
  trapnights = 10, record_type = "effort", traps_sampled = 3L, effort_records = 3L,
  effort_status = "valid_sample_collected", stringsAsFactors = FALSE))
merged <- clean_beetle(merge_fx)
merged_catch <- merged[merged$record_type == "catch", , drop = FALSE]
assert(identical(merged_catch$scientificName_verbatim, merge_names),
       "scientificName_verbatim must preserve every published name")
assert(identical(merged_catch$taxonID, paste0("T", seq_along(merge_names))),
       "taxonID must not change in the species merge")
merged_ct <- community_table(merged)
assert(sum(merged_ct$species_level %in% TRUE) == 3L,
       "species richness must count P. melanarius, H. pensylvanicus and the Amara group once each")
assert(setequal(merged_ct$scientificName[merged_ct$species_level %in% TRUE],
                c("Pterostichus melanarius", "Harpalus pensylvanicus", "Amara aenea/cupreolata")),
       "species-level set must be the merged binomials plus the member-free group")
assert(sum(merged_ct$individuals) == sum(merge_counts),
       "total abundance must be unchanged by the species merge")
assert(merged_ct$individuals[merged_ct$scientificName == "Pterostichus melanarius"] == 7,
       "subspecies catch must merge into its species")
harp_grp <- merged_catch$scientificName == "Harpalus pensylvanicus/texanus"
assert(any(harp_grp) && all(!merged_catch$species_level[harp_grp]),
       "a species group with a member present must be demoted from species level")
assert(merged_ct$individuals[merged_ct$scientificName == "Harpalus pensylvanicus/texanus"] == 2,
       "a demoted species group must still count toward abundance")
assert(taxon_qa(merged)$species == 3L, "taxon QA must agree with the merged species count")
assert(identical(species_group_members("Amara cupreolata group"), "Amara cupreolata"),
       "a 'Genus epithet group' call must resolve to its named member")
assert(setequal(species_group_members("Harpalus paratus/pensylvanicus"),
                c("Harpalus paratus", "Harpalus pensylvanicus")),
       "slash species groups must expand every member epithet")

# 2023 design break: a trend is "statistically clear" only if it survives
# dropping the 2023 value (NEON cut plots from 10 to 6 per site that year).
# Minimal legacy-shape annual series: one plot-bout per year, 100 trap-nights,
# so catch per 100 trap-nights equals the count.
trend_fixture <- function(years, counts) {
  data.frame(siteID = "TEST", plotID = "P1",
             collectDate = as.Date(sprintf("%d-07-01", years)),
             trapnights = 100, individualCount = counts,
             scientificName = "Carabus nemoralis", stringsAsFactors = FALSE)
}
yrs_23 <- 2015:2023
noise <- c(1.2, -0.8, 0.6, -1.4, 1.0, -0.4, 0.8, -1.0, 0)
# 2015-2022: a faint drift that is not significant on its own (p ~ 0.12); the
# 2023 value 5 below 2022 tips the all-years fit to p ~ 0.03.
rest_vals <- 50 - 0.2 * (0:7) + noise[1:8]
rest_vals <- c(rest_vals, rest_vals[8] - 5)
t_rest <- annual_trend(trend_fixture(yrs_23, rest_vals))
tc_rest <- trend_call(t_rest)
assert(identical(tc_rest$kind, "fit") && tc_rest$has2023, "2023 series must be a fitted call with has2023")
assert(tc_rest$sig_all, "fixture: the all-years slope must be significant because of 2023")
assert(identical(tc_rest$n_ex2023, 8L), "n_ex2023 must count the years without 2023")
assert(isFALSE(tc_rest$clear) && isTRUE(tc_rest$rests_on_2023),
       "a slope that is significant only because of 2023 must rest on 2023, not be clear")
assert(isTRUE(all.equal(t_rest$metric, rest_vals)) && is.finite(attr(t_rest, "p_ex2023")) &&
         attr(t_rest, "p_ex2023") >= 0.05,
       "the 2023 refit must not change the plotted series")
t_steady <- annual_trend(trend_fixture(yrs_23, 100 - 8 * (yrs_23 - 2015) + noise))
tc_steady <- trend_call(t_steady)
assert(isTRUE(tc_steady$clear) && isFALSE(tc_steady$rests_on_2023) && tc_steady$slope < 0,
       "a steady decline through 2023 must stay statistically clear")
yrs_old <- 2012:2020
t_old <- annual_trend(trend_fixture(yrs_old, 100 - 8 * (yrs_old - 2012) + noise))
tc_old <- trend_call(t_old)
assert(!tc_old$has2023 && is.null(attr(t_old, "p_ex2023")),
       "a series without 2023 must not get ex-2023 attrs")
assert(identical(tc_old$clear, tc_old$sig_all) && isTRUE(tc_old$clear),
       "without 2023 the call must equal the all-years significance")
t_flat_old <- annual_trend(trend_fixture(yrs_old, 50 + noise))
assert(isFALSE(trend_call(t_flat_old)$clear), "a flat series without 2023 must not be clear")
assert(identical(trend_call(annual_trend(trend_fixture(2019:2022, c(5, 8, 9, 12))))$kind, "few"),
       "under six years must stay the 'few' call")
assert(identical(trend_call(annual_trend(trend_fixture(2016:2020, 100 - 10 * (0:4))))$kind, "few"),
       "five years is below the suite gate of six and must be the 'few' call")

# Partial seasons: a year that sampled only part of the core season is flagged
# `partial`, keeps its plotted value, and is left out of the season check.
season_fixture <- function(rows) {
  data.frame(siteID = "TEST", plotID = "P1",
             collectDate = as.Date(sprintf("%d-%02d-15", rows$year, rows$mon)),
             trapnights = 100, individualCount = rows$count,
             scientificName = "Carabus nemoralis", stringsAsFactors = FALSE)
}
full_mon <- data.frame(mon = 5:8, base = c(20, 80, 80, 20))
season_rows <- do.call(rbind, lapply(2012:2019, function(y)
  data.frame(year = y, mon = full_mon$mon, count = full_mon$base + c(1, -1, 2, -2) * ((y %% 3) - 1))))
season_rows <- rbind(season_rows, data.frame(year = 2020, mon = c(6, 7), count = c(80, 80)))
t_part <- annual_trend(season_fixture(season_rows))
assert(identical(attr(t_part, "years_partial"), 2020L) && isTRUE(t_part$partial[t_part$year == 2020]) &&
         all(t_part$partial[t_part$year != 2020] %in% FALSE),
       "a year with only two sampled months must be the only partial year")
assert(isTRUE(all.equal(t_part$cpn[t_part$year == 2020], 80)) &&
         isTRUE(all.equal(t_part$cpn[t_part$year == 2012], 100 * sum(season_rows$count[season_rows$year == 2012]) / 400)),
       "the partial flag must leave the plotted calendar-year cpn unchanged")
assert(identical(attr(t_part, "n_core"), 8L), "n_core must count the full-season years")
assert(identical(trend_call(t_part)$years_partial, 2020L) &&
         grepl("here: 2020", trend_partial_note(trend_call(t_part))),
       "the verdict must name the partial year")
# A significant all-years decline that comes only from two short final seasons
# (sampled in the low shoulder months) is apparent, not clear.
drop_rows <- do.call(rbind, lapply(2012:2017, function(y)
  data.frame(year = y, mon = full_mon$mon, count = full_mon$base + c(3, -3, 2, -2) * ((y %% 3) - 1))))
drop_rows <- rbind(drop_rows,
  data.frame(year = c(2018, 2018, 2019, 2019), mon = c(5, 8, 5, 8), count = c(19, 21, 20, 18)))
t_drop <- annual_trend(season_fixture(drop_rows))
tc_drop <- trend_call(t_drop)
assert(identical(tc_drop$kind, "fit") && isTRUE(tc_drop$sig_all) && tc_drop$slope < 0,
       "fixture: the all-years decline must be significant")
assert(identical(attr(t_drop, "years_partial"), c(2018L, 2019L)) && identical(tc_drop$n_core, 6L),
       "both short seasons must be partial, leaving six full-season years")
assert(isFALSE(tc_drop$clear) && isTRUE(tc_drop$partial_fail) && isFALSE(tc_drop$holds_core) &&
         isFALSE(tc_drop$rests_on_2023),
       "a slope that disappears without the partial years must not be clear")
assert(grepl("partial season are left out", trend_fail_clause(tc_drop)),
       "the verdict must name the failed season check")

assert(identical(tc_drop$check_season, "fail") && !grepl("cannot be confirmed", trend_fail_clause(tc_drop)),
       "a season check that ran and failed must read as a failure")

# Both exclusions together (audit wave 2 review): with 2023 in the series the
# season check refits on full-season years other than 2023. Here each check
# passes on its own (the calendar series without 2023, and the full-season
# series with 2023), but the full-season series without 2023 does not, so the
# call is not clear. The two early partial years sampled only peak months.
both_v <- 50 - 0.2 * (0:8) + noise
both_v <- c(both_v, both_v[9] - 6)
both_rows <- rbind(
  data.frame(year = rep(2012:2013, each = 2), mon = c(6, 7, 6, 7), count = 80),
  do.call(rbind, lapply(seq_along(2014:2023), function(i)
    data.frame(year = (2014:2023)[i], mon = full_mon$mon, count = full_mon$base * both_v[i] / 50))))
t_both <- annual_trend(season_fixture(both_rows))
tc_both <- trend_call(t_both)
assert(isTRUE(tc_both$sig_all) && is.finite(tc_both$p_ex2023) && tc_both$p_ex2023 < 0.05 &&
         sign(tc_both$slope_ex2023) == sign(tc_both$slope),
       "fixture: the 2023 check must pass on its own")
assert(is.finite(attr(t_both, "p_core")) && attr(t_both, "p_core") < 0.05 &&
         sign(attr(t_both, "slope_core")) == sign(tc_both$slope) && attr(t_both, "n_core") >= 6,
       "fixture: the season check with 2023 kept must pass on its own")
assert(identical(attr(t_both, "n_core_ex2023"), 9L) && attr(t_both, "p_core_ex2023") >= 0.05,
       "the season refit without 2023 must count 9 full-season years and not be significant")
assert(isFALSE(tc_both$clear) && isTRUE(tc_both$partial_fail) && identical(tc_both$check_2023, "pass") &&
         identical(tc_both$check_season, "fail"),
       "a trend that fails only with both exclusions applied must not be clear")
assert(grepl("partial season and 2023 are left out", trend_fail_clause(tc_both)),
       "the verdict must name the combined season check")
assert(is.null(attr(t_part, "n_core_ex2023")) && identical(trend_call(t_part)$season_n, 8L),
       "without 2023 the season check must use the core fit")

# A check that could not run reads as "cannot be confirmed", not as a failure:
# six years with 2023 leave five without it, too few to test.
t_six <- annual_trend(trend_fixture(2018:2023, 100 - 10 * (0:5) + noise[1:6]))
tc_six <- trend_call(t_six)
assert(isTRUE(tc_six$sig_all) && identical(tc_six$check_2023, "unconfirmed") &&
         identical(tc_six$check_season, "unconfirmed") && isFALSE(tc_six$clear),
       "six years with 2023 must leave both checks unconfirmed")
six_txt <- trend_fail_clause(tc_six)
assert(grepl("^which cannot be confirmed without the 2023 value", six_txt) &&
         grepl("too few comparable years remain$", six_txt) && !grepl("does not hold up", six_txt),
       "an unrun check must read as cannot be confirmed, not as a failure")

# Sampled-zero site (effort rows, no carabid catch): community_table() is NULL
# and the precomputed site_index row still builds, with zeros and no dominant.
# Its one year has no carabid record in any plot-bout, so it is not a confirmed
# zero (lead decision 2026-12-06): the trap-nights stay in the total and the
# pooled rate, like the year's own rate, is missing. Before the pooled rule it
# read 0 per 100 trap-nights.
zero_row <- site_index_row(zero_d, "TEST")
assert(nrow(zero_row) == 1L && zero_row$richness == 0L && zero_row$individuals == 0 &&
         zero_row$individuals_species == 0 && is.na(zero_row$dominant) &&
         identical(zero_row$years, 1L),
       "a sampled-zero bundle must give richness 0, individuals 0, no dominant, years from effort")
assert(zero_row$trapnights == 20 && is.na(zero_row$trapnights_rate) && is.na(zero_row$cpn) &&
         isTRUE(beetle_site_years(zero_d)$no_record),
       "a sampled-zero site keeps its trap-nights and, with no carabid record, has no rate (was 0)")
d_row <- site_index_row(d, "TEST")
assert(d_row$trapnights == 20 && abs(d_row$cpn - 25) < 1e-10 && d_row$individuals == 9,
       "site_index cpn counts only eligible catch over the unique effort anchors")

# Accumulation and per-species seasonality with an effort-only bout: three
# sampled plot-bouts, catch in one, so the curve runs over 3 bouts and July (a
# sampled month with no catch) reads 0 for each species.
acc_fx <- data.frame(
  siteID = "TEST", plotID = c("P1", "P1", "P1", "P2", "P1"),
  collectDate = as.Date(c("2024-06-10", "2024-06-10", "2024-06-10", "2024-06-10", "2024-07-10")),
  taxonID = c("T1", "T2", NA, NA, NA),
  scientificName = c("Carabus nemoralis", "Harpalus pensylvanicus", NA, NA, NA),
  taxonRank = c("species", "species", NA, NA, NA),
  individualCount = c(3, 2, 0, 0, 0), trapnights = 10,
  record_type = c("catch", "catch", "effort", "effort", "effort"),
  traps_sampled = 3L, effort_records = 3L,
  effort_status = "valid_sample_collected", stringsAsFactors = FALSE)
acc_d <- clean_beetle(acc_fx)
acc <- accumulation_by_bout(acc_d)
assert(!is.null(acc) && nrow(acc) == 3L && max(acc$richness) == 2,
       "accumulation must count every sampled plot-bout, including effort-only ones")
seas_sp <- seasonality(acc_d, by_species = TRUE)
jul <- seas_sp[seas_sp$mon == 7L, , drop = FALSE]
assert(nrow(jul) == 2L && all(jul$cpn == 0),
       "a sampled month with no catch of a species must read 0, not a missing row")

# ---- effort fixes on real sites from the committed bundle (December 2026) -----
# Each test names the value before the change and the value after it. The
# audit is neon-polish-2026-12/effort-audit/ground-beetle.md. The values are
# RELEASE-2026's: the bundle is pinned to one release, so they hold until a
# reviewed GBT_RELEASE bump, which re-pins them.
real_site <- function(s) {
  d <- clean_beetle(readRDS(file.path("data/sites", paste0(s, ".rds"))))
  attr(d, "source") <- "neon"
  d
}
near <- function(a, b, tol = 1e-6) length(a) == 1L && is.finite(a) && abs(a - b) < tol

# Long deployments (traps open more than 21 days per trap) leave every rate.
# CLBJ 2020: 10 such plot-bouts gave 5,370 of 5,762 trap-nights and no beetles.
# Before: 0.09 per 100 trap-nights (5 over 5,762). After: no rate for 2020; its
# normal bouts give 1.28 (5 over 392).
clbj <- real_site("CLBJ")
clbj_sy <- beetle_site_years(clbj)
c20 <- clbj_sy[clbj_sy$year == 2020L, ]
assert(c20$long_bouts == 10 && c20$trapnights_all == 5762 && c20$trapnights == 392 &&
         isTRUE(c20$unavailable) && isTRUE(c20$thin) && near(c20$cpn, 100 * 5 / 392),
       "CLBJ 2020: 10 long deployments, 392 comparable trap-nights, no rate")
clbj_tr <- annual_trend(clbj, sy = clbj_sy)
assert(is.na(clbj_tr$metric[clbj_tr$year == 2020L]) && !(2020L %in% attr(clbj_tr, "years_fit")) &&
         2020L %in% trend_call(clbj_tr)$years_thin,
       "CLBJ 2020 must have no trend value and stay out of the fit (was 0.09 per 100 trap-nights)")
# SERC 2020: 7.39 per 100 trap-nights with every bout, 13.89 on the normal bouts.
serc_sy <- beetle_site_years(real_site("SERC"))
s20 <- serc_sy[serc_sy$year == 2020L, ]
assert(isTRUE(s20$unavailable) && near(s20$cpn, 100 * 25 / 180), "SERC 2020: 25 beetles over 180 comparable trap-nights, no rate")
# YELL 2022 (the flood): 3,558 trap-nights, all long, 0 beetles. Before: a 0.00 that read as a crash.
yell_sy <- beetle_site_years(real_site("YELL"))
y22 <- yell_sy[yell_sy$year == 2022L, ]
assert(y22$trapnights_all == 3558 && y22$trapnights == 0 && isTRUE(y22$unavailable) && is.na(y22$cpn),
       "YELL 2022 has no comparable trap-nights and no rate")
# The site rate: every trap-night stays in the total, the rate drops long ones.
clbj_row <- site_index_row(clbj, "CLBJ")
assert(clbj_row$trapnights == 44156 && clbj_row$trapnights_rate == 38786 && near(clbj_row$cpn, 3.4419636),
       "CLBJ site rate is 3.44 per 100 trap-nights over 38,786 trap-nights (was 3.02 over 44,156)")
# The detection-frequency denominator loses the long plot-bouts with their catch.
assert(attr(occupancy_table(clbj), "n_samp") == 858L, "CLBJ detection frequency counts 858 plot-bouts (was 868)")
# The QC flag lists every long plot-bout, and the QC report binds it with the catch flags.
clbj_q <- beetle_qc(clbj)
lf <- Filter(function(f) f$key == "longdeploy", clbj_q$flags)
assert(length(lf) == 1L && lf[[1]]$level == "warn" && lf[[1]]$n == 10L &&
         nrow(clbj_q$sets$longdeploy) == 10L && all(clbj_q$sets$longdeploy$days_per_trap > 21),
       "CLBJ long-deployment flag: warn, 10 plot-bouts, each over 21 days per trap")
clbj_rep <- beetle_qc_report(clbj)
assert(is.data.frame(clbj_rep) && sum(clbj_rep$flag == lf[[1]]$title) == 10L,
       "the QC report carries the long-deployment rows")

# Thin years leave the fit. MLBS 2017 (956 trap-nights) and 2020 (392) are under
# half the site's median year (3,248): 5 comparable years remain. Before: 7
# years and "an apparent decline (p = 0.037)"; after: too few years to test.
mlbs_tc <- trend_call(annual_trend(real_site("MLBS")))
assert(mlbs_tc$n == 5L && setequal(mlbs_tc$years_thin, c(2017L, 2020L)),
       "MLBS: 2017 and 2020 are thin and the trend counts 5 years (was 7)")

# Range map: Harpalus pensylvanicus. STER caught more (2,733 against 2,044) and
# drew the bigger dot; per 100 trap-nights KONA is higher (8.28 against 7.66).
hp <- species_site_table(dplyr::bind_rows(real_site("KONA"), real_site("STER")))
hp <- hp[hp$scientificName == "Harpalus pensylvanicus", ]
assert(hp$individualCount[hp$siteID == "STER"] > hp$individualCount[hp$siteID == "KONA"] &&
         near(hp$cpn[hp$siteID == "KONA"], 8.2786553, 1e-6) && near(hp$cpn[hp$siteID == "STER"], 7.6631898, 1e-6),
       "range map sizes Harpalus pensylvanicus by rate: KONA 8.28 over STER 7.66")

# Ordination: HARV 2022 against 2023 (6 plots, not 10). Bray-Curtis 0.423 on raw
# counts, 0.276 per 100 trap-nights.
harv_mat <- community_matrix(real_site("HARV"))
bc <- function(x, y) sum(abs(x - y)) / sum(x + y)
assert(isTRUE(attr(harv_mat, "per_tn")) && near(bc(harv_mat["HARV|2022", ], harv_mat["HARV|2023", ]), 0.276153, 1e-6),
       "HARV 2022 to 2023 Bray-Curtis is 0.276 per 100 trap-nights (0.423 on raw counts)")
# The precomputed ordination leaves out the site-years with no rate.
assert(!any(c("CLBJ|2020", "SERC|2020") %in% bray_ordination(dplyr::bind_rows(clbj, real_site("SERC")))$sample),
       "the ordination leaves out site-years with no rate")

# IndVal fidelity counts sampled plot-years with at least 5 collections, zero
# catch included. Apenes iviei at GUAN: 6 of 11 plot-years with any catch (55%)
# before; 5 of 76 plot-years with 5 or more collections (7%) after.
gl <- indicator_species(dplyr::bind_rows(real_site("GUAN"), real_site("LAJA")))
ai <- gl[gl$scientificName == "Apenes iviei", ]
assert(nrow(ai) == 1L && ai$indicator_site == "GUAN" && ai$fidelity == round(100 * 5 / 76),
       "Apenes iviei fidelity at GUAN is 7% (was 55%)")
# BARR has no plot-year with 5 collections (about 3 a season), so a species whose
# indicator site could be BARR is not named: Pterostichus tareumiut was 88.6.
bt <- indicator_species(dplyr::bind_rows(real_site("BARR"), real_site("TOOL")))
assert(!is.null(bt) && !("Pterostichus tareumiut" %in% bt$scientificName),
       "a species whose indicator site could be BARR is left out")

# The 2023 kept plots at RMNP caught 0.53 times the rate of all plots in 2017-22.
rmnp_k <- kept_plot_ratio(real_site("RMNP"))
assert(near(as.numeric(rmnp_k), 0.529747, 1e-6) && attr(rmnp_k, "n_kept") == 6L,
       "RMNP kept-plot ratio is 0.53 over 6 plots")

# The Atlas feed's rarefied richness uses the Diversity tab's formula.
srer_sp <- species_only(beetle_effort_eligible_catches(real_site("SRER")))
srer_cnt <- as.numeric(tapply(srer_sp$individualCount[srer_sp$year == 2019L],
                              srer_sp$scientificName[srer_sp$year == 2019L], sum))
rc <- rarefaction_curve(srer_cnt)
assert(all(abs(vapply(rc$n, function(n) rarefied_richness(srer_cnt, n), numeric(1)) - rc$richness) < 1e-9) &&
         is.na(rarefied_richness(c(10, 5), 50)),
       "rarefied_richness matches rarefaction_curve and is NA below n individuals")

# The committed Atlas feed (scripts/build_annual_signals.R) carries the effort
# rules: CLBJ 2020 keeps its computable value, thin, with the reason.
sig <- readRDS("data/annual_signals.rds")
assert(identical(names(sig), c("site", "year", "signal", "value", "unit", "effort", "effort_unit", "thin", "note")),
       "annual_signals.rds has the agreed columns")
# Values are rounded to 6 decimals in the feed, so they match to 1e-6.
ca <- sig[sig$site == "CLBJ" & sig$year == 2020L & sig$signal == "beetle_activity", ]
assert(nrow(ca) == 1L && near(ca$value, 100 * 5 / 392, 1e-6) && ca$effort == 392 && isTRUE(ca$thin) &&
         grepl("21 days", ca$note), "CLBJ 2020 activity: 1.28 over 392 trap-nights, thin, with its reason")
srer_act <- sig[sig$site == "SRER" & sig$signal == "beetle_activity", ]
srer_sy <- beetle_site_years(real_site("SRER"))
assert(all(srer_act$year == srer_sy$year) && all(abs(srer_act$value - srer_sy$cpn) < 1e-6) &&
         all(srer_act$effort == srer_sy$trapnights), "SRER activity in the feed equals the app's site-year rates")
sr19 <- sig[sig$site == "SRER" & sig$year == 2019L & sig$signal == "beetle_richness_rare", ]
assert(near(sr19$value, rarefied_richness(srer_cnt, 50), 1e-6), "SRER 2019 rarefied richness matches the app")
# The Atlas used to divide by the trap-nights of catch-bearing plot-bouts only
# (1,666 at SRER in 2021, 10.3 per 100). Every sampled plot-bout counts here:
# 172 beetles over 3,346 trap-nights.
sr21 <- sig[sig$site == "SRER" & sig$year == 2021L & sig$signal == "beetle_activity", ]
assert(nrow(sr21) == 1L && near(sr21$value, 100 * 172 / 3346, 1e-6) && sr21$effort == 3346,
       "SRER 2021 activity counts zero-catch plot-bouts: 5.14, not the catch-only 10.3")
# Each network-wide design change is named on the rows of its first year at every
# site with a sampled year before it, and on no other row (the suite convention,
# as the trend chart draws it): the 2018 trap cut and the 2023 plot cut.
first_year <- tapply(sig$year, sig$site, min)
for (m in list(list(2018L, "3 traps per plot from 2018"), list(2023L, "6 plots per site from 2023"))) {
  named <- grepl(m[[2]], sig$note, fixed = TRUE)
  want <- sig$year == m[[1]] & as.vector(first_year[sig$site]) < m[[1]]
  assert(any(want) && identical(named, want),
         sprintf("exactly the %d rows of sites sampled before %d name \"%s\"", m[[1]], m[[1]], m[[2]]))
}

# Feed contract neon-annual-signals-v1, item by item.
feed_types <- c(site = "character", year = "integer", signal = "character", value = "double",
                unit = "character", effort = "double", effort_unit = "character",
                thin = "logical", note = "character")
assert(identical(class(sig), "data.frame") && identical(vapply(sig, typeof, ""), feed_types),
       "feed contract 1: a plain data frame with exactly the nine columns, in order and type")
assert(!anyNA(sig[c("site", "year", "signal", "unit", "effort_unit", "thin", "note")]),
       "feed contract 2: no NA in site, year, signal, unit, effort_unit, thin or note")
pc_sy <- readRDS("data/precomputed.rds")$site_years
assert(!anyDuplicated(sig[c("site", "year", "signal")]) &&
         all(table(paste(sig$site, sig$year)) == 2L) &&
         setequal(paste(sig$site, sig$year), paste(pc_sy$siteID, pc_sy$year)),
       "feed contract 3: one row per site, year and signal, and only sampled years")
act <- sig[sig$signal == "beetle_activity", ]
rr <- sig[sig$signal == "beetle_richness_rare", ]
# A rate exists wherever trap-nights are left to rate, except in a year with no
# carabid record in any plot-bout (no_record in the precomputed site-years).
act_no_record <- paste(act$site, act$year) %in% paste(pc_sy$siteID, pc_sy$year)[pc_sy$no_record %in% TRUE]
assert(identical(is.finite(act$value), act$effort > 0 & !act_no_record) && any(act$thin & is.finite(act$value)) &&
         all(rr$value >= 1 & rr$value <= 50, na.rm = TRUE) &&
         all(grepl("under the 50 needed to rarefy", rr$note[is.na(rr$value)])),
       "feed contract 4: rates and indices, filled on thin rows wherever they can be computed")
assert(all(tapply(sig$unit, sig$signal, function(u) length(unique(u))) == 1L),
       "feed contract 5: one unit string per signal")
assert(all(is.finite(sig$effort) & sig$effort >= 0), "feed contract 6: effort finite and not negative")
fa <- attributes(sig)
one_sentence <- function(x) is.character(x) && all(nzchar(x)) && all(grepl("[.]$", x)) &&
  !any(grepl("[.] [A-Z]", x)) && !any(grepl("\u2014", x))
rel_meta <- readRDS("data/release.rds")
assert(setequal(names(fa), c("names", "class", "row.names", "contract", "product", "release",
                             "data_through", "thin_rule", "signals")) &&
         identical(fa$contract, "neon-annual-signals-v1") && identical(fa$product, "DP1.10022.001") &&
         identical(fa$release, rel_meta$release) && identical(fa$data_through, rel_meta$data_through) &&
         length(fa$thin_rule) == 1L && one_sentence(fa$thin_rule) &&
         setequal(names(fa$signals), unique(sig$signal)) && one_sentence(unname(fa$signals)),
       "feed contract 7: contract, product, release, data_through, thin_rule and signals, nothing dated")

# A year with no ground beetle record in any trap is not a confirmed zero (lead
# decision 2026-12-06): the data cannot tell traps that caught none from samples
# never sorted. DSNY 2013 (68 plot-bouts, 3,654 trap-nights in the rate) and
# OSBS 2013 (49, 2,506) have effort anchors and no carabid record. Before, each
# read 0.00 per 100 trap-nights, entered the trend and the driver card, and the
# feed sent it to the Atlas as a non-thin 0. After: no rate, with the reason.
no_record_phrase <- "cannot tell traps that caught none from samples never sorted"
nr_sys <- list()
for (nr in list(list(site = "DSNY", plot_bouts = 68, tn = 3654),
                list(site = "OSBS", plot_bouts = 49, tn = 2506))) {
  nr_d <- real_site(nr$site)
  nr_sy <- nr_sys[[nr$site]] <- beetle_site_years(nr_d)
  y13 <- nr_sy[nr_sy$year == 2013L, ]
  assert(nrow(y13) == 1L && y13$plot_bouts == nr$plot_bouts && y13$trapnights == nr$tn &&
           isTRUE(y13$record_plot_bouts == 0L) && isTRUE(y13$no_record) && isTRUE(y13$unavailable) &&
           identical(y13$unavailable_why, "no_record") && isTRUE(y13$thin) && is.na(y13$cpn) &&
           isTRUE(grepl(no_record_phrase, y13$reason, fixed = TRUE)),
         sprintf("%s 2013: no carabid record in %d plot-bouts, so no rate (was 0.00), with the reason",
                 nr$site, nr$plot_bouts))
  nr_tr <- annual_trend(nr_d, sy = nr_sy)
  nr_tc <- trend_call(nr_tr)
  assert(is.na(nr_tr$metric[nr_tr$year == 2013L]) && !(2013L %in% attr(nr_tr, "years_fit")) &&
           2013L %in% nr_tc$years_no_record && !(2013L %in% nr_tc$years_thin),
         sprintf("%s 2013 has no trend value, stays out of the fit and is named as a year with no record", nr$site))
  fa13 <- sig[sig$site == nr$site & sig$year == 2013L & sig$signal == "beetle_activity", ]
  fr13 <- sig[sig$site == nr$site & sig$year == 2013L & sig$signal == "beetle_richness_rare", ]
  assert(nrow(fa13) == 1L && is.na(fa13$value) && isTRUE(fa13$thin) && fa13$effort == nr$tn &&
           grepl(no_record_phrase, fa13$note, fixed = TRUE) &&
           nrow(fr13) == 1L && is.na(fr13$value) && isTRUE(fr13$thin),
         sprintf("the feed holds %s 2013 activity as no value, thin, with the reason (was a non-thin 0)", nr$site))
}
assert(!any(act$value[!act$thin] %in% 0),
       "no beetle_activity value the feed marks as not thin is zero")

# Partial seasons (lead decision 2026-12-15). A sampled year with no trap-nights
# in a core month of the site's season calendar (beetle_season_calendar(), the
# calendar the trend's season check reads) is a partial season, and the feed
# marks it thin when its missed months usually hold at least half the season's
# trap-nights. RELEASE-2026: 90 site-years lack a core month. 10 of them have no
# rate and are not judged; of the other 80, 21 were thin already and 59 were
# tested at 33 sites. Six of those 59 become thin; their values do not change.
# These checks fail on main fbd9df3, whose feed has no partial-season note.
part_rows <- list(); part_in <- list()
for (s in sort(unique(act$site))) {
  pd <- real_site(s)
  psy <- beetle_site_years(pd)
  ps <- beetle_partial_season(pd, psy)
  ptr <- annual_trend(pd, sy = psy)
  judged <- !is.na(ps$partial)
  # One rule: the trend's season check finds the same partial years.
  assert(identical(ps$partial[judged], ptr$partial[match(ps$year[judged], ptr$year)]),
         sprintf("%s: the feed's partial seasons are the trend's season-check partial years", s))
  part_in[[s]] <- list(sy = psy, ps = ps)
  cal <- beetle_season_calendar(pd)
  lacks <- vapply(ps$year, function(y) length(setdiff(cal$core, cal$months$mon[cal$months$year == y])) > 0, logical(1))
  part_rows[[s]] <- cbind(site = s, ps, sy_thin = psy$thin, unavailable = psy$unavailable, lacks_core = lacks,
                          cpn = psy$cpn)
}
pr <- do.call(rbind, part_rows)
fa_i <- match(paste(pr$site, pr$year), paste(act$site, act$year))
fr_i <- match(paste(pr$site, pr$year), paste(rr$site, rr$year))
assert(sum(pr$lacks_core) == 90L && sum(pr$lacks_core & pr$unavailable) == 10L && sum(pr$partial %in% TRUE) == 80L &&
         sum(pr$partial %in% TRUE & pr$sy_thin) == 21L,
       "90 site-years lack a core month: 10 have no rate and are not judged, 80 are partial seasons (21 thin already)")
was_tested <- pr$partial %in% TRUE & !pr$sy_thin & is.finite(act$value[fa_i])
assert(sum(was_tested) == 59L && length(unique(pr$site[was_tested])) == 33L,
       "59 partial seasons at 33 sites were tested before this rule")
new_thin <- pr$season_thin %in% TRUE & !pr$sy_thin
assert(identical(sort(paste(pr$site[new_thin], pr$year[new_thin])),
                 c("DELA 2017", "HEAL 2015", "KONZ 2015", "TOOL 2020", "UKFS 2015", "WREF 2020")),
       "six partial seasons become thin: DELA 2017, HEAL 2015, KONZ 2015, TOOL 2020, UKFS 2015, WREF 2020")
assert(identical(act$thin[fa_i], pr$sy_thin | pr$season_thin %in% TRUE | is.na(act$value[fa_i])) &&
         identical(rr$thin[fr_i], pr$sy_thin | pr$season_thin %in% TRUE | is.na(rr$value[fr_i])),
       "the feed's thin is the site-year rule or a partial season that missed half the usual season, on both signals")
said <- function(note, want) if (nzchar(want)) grepl(want, note, fixed = TRUE) else !grepl("partial season", note, fixed = TRUE)
assert(all(mapply(said, act$note[fa_i], pr$note)) && all(mapply(said, rr$note[fr_i], pr$note)),
       "every partial season's rows carry its note, and no other row says partial season")
k15 <- pr[pr$site == "KONZ" & pr$year == 2015L, ]
h15 <- act[act$site == "HEAL" & act$year == 2015L, ]
assert(identical(k15$season_share_missed, 0.5) && isTRUE(k15$season_thin) &&
         identical(h15$note, "partial season: no Jun, Jul bout; 68% of the usual season's trap-nights missed") &&
         isTRUE(h15$thin) && near(h15$value, pr$cpn[pr$site == "HEAL" & pr$year == 2015L], 1e-6),
       "KONZ 2015 misses exactly half the usual season and is thin; HEAL 2015 says so and keeps its value (1.27)")
assert(all(abs(act$value[fa_i] - pr$cpn) <= 1e-6, na.rm = TRUE) && identical(is.na(act$value[fa_i]), is.na(pr$cpn)),
       "no activity value changes: every row equals the site-year rate")
assert(sum(!act$thin & is.finite(act$value)) == 350L && sum(!act$thin & is.finite(act$value) & act$site != "PUUM") == 345L,
       "the feed tests 350 beetle_activity site-years, 345 without PUUM (was 356 and 351)")

# Sampling notes: every label at most 40 characters, every text one sentence of
# at most 30 words, no em dash, and the measured rows follow the bundle.
source("R/sampling_notes.R")
# The data zip's effort table gives the partial seasons too, so the card's and
# the feed's years can be read from it: they leave out a year whose status is
# not ok or that missed at least half the usual season.
for (s in names(part_in)) {
  eb_p <- effort_by_year(part_in[[s]]$sy, s, part_in[[s]]$ps)
  fa_s <- act[act$site == s, , drop = FALSE]
  eb_k <- match(fa_s$year, eb_p$year)
  assert(identical(fa_s$thin, eb_p$status[eb_k] != "ok" | eb_p$season_share_missed[eb_k] %in% NA |
                     eb_p$season_share_missed[eb_k] >= THIN_EFFORT_SHARE) &&
           identical(eb_p$partial_season[eb_k], part_in[[s]]$ps$partial[match(fa_s$year, part_in[[s]]$ps$year)]),
         sprintf("%s: effort_by_year.csv gives the feed's thin years from status and season_share_missed", s))
}
heal_eb <- effort_by_year(part_in$HEAL$sy, "HEAL", part_in$HEAL$ps)
assert(identical(heal_eb$core_months_missed[heal_eb$year == 2015L], "Jun, Jul") &&
         identical(heal_eb$season_share_missed[heal_eb$year == 2015L], 0.684) &&
         identical(heal_eb$status[heal_eb$year == 2015L], "ok") &&
         identical(names(heal_eb)[12:16], c("status", "reason", "partial_season", "core_months_missed", "season_share_missed")) &&
         identical(names(effort_by_year(part_in$HEAL$sy, "HEAL")), names(heal_eb)[1:13]),
       "effort_by_year.csv: HEAL 2015 missed Jun and Jul, 0.684 of the usual season; the table without ps keeps its 13 columns")
all_sy <- readRDS("data/precomputed.rds")$site_years
all_si <- readRDS("data/precomputed.rds")$site_index
notes <- build_sampling_notes(all_sy, all_si, release = "RELEASE-2026")
words <- lengths(strsplit(trimws(notes$text), "[[:space:]]+"))
assert(all(nchar(notes$label) <= 40L) && all(words <= 30L) &&
         !any(grepl("\u2014", c(notes$label, notes$text))) &&
         all(grepl("[.]$", notes$text)) && !any(grepl("[.] [A-Z]", notes$text)),
       "sampling notes: labels <= 40 characters, one sentence of <= 30 words, no em dash")
gaps <- notes[notes$kind == "gap" & startsWith(notes$source_label, "Measured"), ]
assert(setequal(paste(gaps$site, format(gaps$start, "%Y")),
                c(paste(c("CLBJ", "DSNY", "JERC", "ORNL", "OSBS", "SERC", "TALL"), "2020"), "YELL 2022",
                  "DSNY 2013", "OSBS 2013")),
       "the no-rate site-years are the audit's eight long-deployment years plus DSNY and OSBS 2013 (no record)")
gap13 <- gaps[gaps$site %in% c("DSNY", "OSBS") & format(gaps$start, "%Y") == "2013", ]
assert(nrow(gap13) == 2L && all(grepl("no beetle record, no rate", gap13$label, fixed = TRUE)) &&
         all(grepl(no_record_phrase, gap13$text, fixed = TRUE)),
       "the DSNY and OSBS 2013 sampling notes say there is no beetle record and why there is no rate")
kept_rows <- notes[notes$kind == "site", ]
assert(setequal(kept_rows$site, c("BARR", "MOAB", "ORNL", "PUUM", "RMNP")),
       "the 2023 kept-plot note appears at BARR, MOAB, ORNL, PUUM and RMNP")
marks <- sampling_marks("YELL", 2018:2023, notes)
assert(nrow(marks$lines) == 1L && marks$lines$label == "6 plots per site from 2023" &&
         setequal(marks$bands$year, c(2020L, 2022L)) &&
         marks$bands$label[marks$bands$year == 2022L] == "2022: flood, few visits",
       "YELL marks: the 2023 line and the 2020 and 2022 bands")
# The network-wide COVID band is drawn only where the site's 2020 was a gap:
# RMNP sampled 2020 normally (6 bouts, 2,324 trap-nights), SRER did not sample it.
assert(!(2020L %in% sampling_marks("RMNP", 2017:2023, notes, gap_years = integer(0))$bands$year) &&
         2020L %in% sampling_marks("SRER", 2016:2023, notes, gap_years = 2020L)$bands$year,
       "the COVID band follows the site's own 2020")
eb <- effort_by_year(clbj_sy, "CLBJ")
assert(eb$status[eb$year == 2020L] == "no rate" && is.na(eb$cpn_per_100_trapnights[eb$year == 2020L]) &&
         effort_table_display(eb)$Status[eb$year == 2020L] == "no rate",
       "the effort table marks CLBJ 2020 as having no rate")
for (s in names(nr_sys)) {
  nr_eb <- effort_by_year(nr_sys[[s]], s)
  assert(identical(nr_eb$status[nr_eb$year == 2013L], "no rate") &&
           is.na(nr_eb$cpn_per_100_trapnights[nr_eb$year == 2013L]) &&
           isTRUE(grepl(no_record_phrase, nr_eb$reason[nr_eb$year == 2013L], fixed = TRUE)) &&
           identical(effort_table_display(nr_eb)$Status[nr_eb$year == 2013L], "no rate"),
         sprintf("the effort table marks %s 2013 as having no rate, with the reason", s))
}

# Pooled numbers follow the same rule (lead decision 2026-12-06, second step):
# the plot-bouts of a year with no carabid record leave every pooled denominator
# and count through beetle_confirmed_plot_bouts(), and the yearly series, the
# site-years and the feed do not move. Before, DSNY and OSBS 2013 counted as
# sampled with no catch in each of these.
pooled <- list(
  list(site = "DSNY", tn = 48721, rate_tn = 39751, was_tn = 43405, elig = 2029, n_samp = 856L, was_samp = 923L,
       acc = 896L, was_acc = 964L, mon = 9L, mon_ind = 372, mon_tn = 3927, was_mon_tn = 4935,
       months = month.abb[3:10], sp = "Pasimachus sublaevis", sp_ind = 216, fid = 86, was_fid = 77),
  list(site = "OSBS", tn = 52928, rate_tn = 47086, was_tn = 49592, elig = 2176, n_samp = 995L, was_samp = 1044L,
       acc = 1015L, was_acc = 1064L, mon = 7L, mon_ind = 434, mon_tn = 8159, was_mon_tn = 9181,
       months = month.abb[3:11], sp = "Pasimachus strenuus", sp_ind = 154, fid = 79, was_fid = 71))
pool_d <- list()
for (pr in pooled) {
  pd <- pool_d[[pr$site]] <- real_site(pr$site)
  row <- site_index_row(pd, pr$site)
  assert(row$trapnights == pr$tn && effort_trapnights(pd) == pr$tn && row$trapnights_rate == pr$rate_tn &&
           near(row$cpn, 100 * pr$elig / pr$rate_tn),
         sprintf("%s site rate: %d beetles over %d trap-nights, 2013 left out (was over %d); the trap-night total keeps 2013",
                 pr$site, pr$elig, pr$rate_tn, pr$was_tn))
  assert(attr(occupancy_table(pd), "n_samp") == pr$n_samp,
         sprintf("%s detection frequency counts %d plot-bouts (was %d)", pr$site, pr$n_samp, pr$was_samp))
  assert(nrow(accumulation_by_bout(pd)) == pr$acc,
         sprintf("%s species accumulation runs over %d plot-bouts (was %d)", pr$site, pr$acc, pr$was_acc))
  se <- seasonality(pd)
  assert(near(se$cpn[se$mon == pr$mon], 100 * pr$mon_ind / pr$mon_tn),
         sprintf("%s %s rate is %d beetles over %d trap-nights (was over %d)", pr$site, month.abb[pr$mon],
                 pr$mon_ind, pr$mon_tn, pr$was_mon_tn))
  pm <- phenology_matrix(pd)
  assert(identical(month.abb[colSums(!is.na(pm$z)) > 0], pr$months) &&
           identical(pm$z[pr$sp, month.abb[pr$mon]], round(100 * pr$sp_ind / pr$mon_tn, 2)),
         sprintf("%s heatmap: %s in %s is %d over %d trap-nights (was over %d); the sampled months do not move",
                 pr$site, pr$sp, month.abb[pr$mon], pr$sp_ind, pr$mon_tn, pr$was_mon_tn))
  cs <- .beetle_cpn_series(pd)
  assert(!is.null(cs) && nrow(cs) > 0 && !any(startsWith(cs$ym, "2013")),
         sprintf("%s driver-scan series has no 2013 month (was 3)", pr$site))
  ptr <- annual_trend(pd, sy = nr_sys[[pr$site]])
  assert(is.na(ptr$cpn_core[ptr$year == 2013L]), sprintf("%s 2013 has no season-standardised value (was 0)", pr$site))
}
# The season calendar reads the same plot-bouts: at DSNY, 2013 no longer counts
# as a year with effort, so May becomes a core month and 2021 (no May bout) a
# partial season. The verdict keeps its words; its season-check p moves.
dtc <- trend_call(annual_trend(pool_d$DSNY, sy = nr_sys$DSNY))
assert(identical(as.integer(dtc$years_partial), 2021L) && dtc$n_core == 8L &&
         identical(trend_fail_clause(dtc),
                   "but it does not hold up when years with a partial season and 2023 are left out (p = 0.28)"),
       "DSNY: 2021 is a partial season and the season check reads p = 0.28 in the same words (was no partial year, p = 0.17)")
# Indicator fidelity counts plot-years with at least 5 collections; the 2013
# plot-years held no record and leave it.
piv <- indicator_species(dplyr::bind_rows(pool_d$DSNY, pool_d$OSBS))
for (pr in pooled) {
  r <- piv[piv$scientificName == pr$sp, ]
  assert(nrow(r) == 1L && r$indicator_site == pr$site && r$fidelity == pr$fid,
         sprintf("%s fidelity at %s is %d%% (was %d%%)", pr$sp, pr$site, pr$fid, pr$was_fid))
}
pss <- species_site_table(dplyr::bind_rows(pool_d$DSNY, pool_d$OSBS))
assert(all(pss$trapnights[pss$siteID == "DSNY"] == 39751) && all(pss$trapnights[pss$siteID == "OSBS"] == 47086),
       "the range map divides by the same pooled trap-nights as the site rate")
# YELL 2022 has no record too, but all 10 of its plot-bouts were long and already
# out of every rate: the site rate stays, the accumulation curve loses the 10.
yell <- real_site("YELL")
yrow <- site_index_row(yell, "YELL")
assert(yrow$trapnights_rate == 8929 && attr(occupancy_table(yell), "n_samp") == 214L &&
         nrow(accumulation_by_bout(yell)) == 214L,
       "YELL: rate trap-nights 8,929 and detection over 214 plot-bouts unchanged; accumulation over 214 (was 224)")

# ---- the no-record rule through a date window (filter_window()) -------------
# The rule judges a year on all of its plot-bouts. A window that ends before a
# year's first record, or starts after its last, must keep that year's sampled
# plot-bouts as confirmed zeros: filter_window() marks the rows on the whole
# table before it cuts them (mark_record_years()). Before this, those plot-bouts
# read as a year with no record and left every pooled denominator.
# Made-up site WIN, two plots, three traps open 14 days (42 trap-nights a
# plot-bout). 2019: no carabid on May 6 or May 20, 4 Carabus nemoralis in P1 on
# Jul 1, none on Sep 2. 2020: one bout on Jun 1, no carabid in the whole table.
win_fx <- data.frame(
  siteID = "WIN",
  plotID = c("P1", "P2", "P1", "P2", "P1", "P1", "P2", "P1", "P2", "P1", "P2"),
  collectDate = as.Date(c("2019-05-06", "2019-05-06", "2019-05-20", "2019-05-20",
                          "2019-07-01", "2019-07-01", "2019-07-01", "2019-09-02", "2019-09-02",
                          "2020-06-01", "2020-06-01")),
  taxonID = c(NA, NA, NA, NA, "T2", NA, NA, NA, NA, NA, NA),
  scientificName = c(NA, NA, NA, NA, "Carabus nemoralis", NA, NA, NA, NA, NA, NA),
  taxonRank = c(NA, NA, NA, NA, "species", NA, NA, NA, NA, NA, NA),
  individualCount = c(0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0), trapnights = 42,
  record_type = c(rep("effort", 4), "catch", rep("effort", 6)),
  traps_sampled = 3L, effort_records = 3L,
  effort_status = "valid_sample_collected", stringsAsFactors = FALSE)
win_d <- clean_beetle(win_fx)
assert(rate_trapnights(win_d) == 336 && sum(beetle_plot_bouts(win_d)$no_record) == 2L,
       "WIN, whole table: 2019's 8 plot-bouts are in the rate (336 trap-nights), 2020's 2 have no record")
win_lead <- filter_window(win_d, "2019-01-01", "2019-06-30")
assert(!any(beetle_plot_bouts(win_lead)$no_record) && identical(rate_trapnights(win_lead), 168),
       "a window that ends before 2019's first record keeps its 4 zero-catch plot-bouts in the rate: 168 trap-nights (was none)")
win_sea <- seasonality(win_lead)
assert(!is.null(win_sea) && identical(win_sea$mon, 5L) && win_sea$cpn == 0 &&
         identical(site_index_row(win_lead, "WIN")$cpn, 0) && !is.null(.beetle_cpn_series(win_lead)),
       "in that window May is a sampled month with no catch (0), and the site rate and driver series read 0, not missing")
win_tail <- filter_window(win_d, "2019-08-01", "2019-12-31")
assert(!any(beetle_plot_bouts(win_tail)$no_record) && identical(rate_trapnights(win_tail), 84),
       "a window that starts after 2019's last record keeps its 2 zero-catch plot-bouts: 84 trap-nights (was none)")
assert(identical(rate_trapnights(filter_window(win_lead, "2019-05-01", "2019-05-10")), 84),
       "a window of a window keeps the whole table's answer: 84 trap-nights")
win_both <- filter_window(win_d, "2019-06-01", "2020-12-31")
assert(sum(beetle_plot_bouts(win_both)$no_record) == 2L && identical(rate_trapnights(win_both), 168) &&
         is.na(rate_trapnights(filter_window(win_d, "2020-01-01", "2020-12-31"))),
       "a year with no record in the whole table stays out of the rate inside any window")
assert(is.na(rate_trapnights(win_d[win_d$date <= as.Date("2019-06-30"), , drop = FALSE])),
       "rows cut without filter_window() carry no mark and are judged on their own plot-bouts")
# GUAN, RELEASE-2026: the window from its first bout to 2018-09-16 ends the day
# before 2018's first record. 100 plot-bouts of 2018 fall in it.
guan <- real_site("GUAN")
guan_w <- filter_window(guan, "2015-10-19", "2018-09-16")
guan_pb <- beetle_plot_bouts(guan_w)
guan_full <- beetle_plot_bouts(guan)
guan_full <- guan_full[as.Date(guan_full$collectDate) <= as.Date("2018-09-16"), , drop = FALSE]
assert(nrow(guan_pb) == 360L && !any(guan_pb$no_record) &&
         identical(.plot_bout_key(guan_pb)[guan_pb$no_record], .plot_bout_key(guan_full)[guan_full$no_record]) &&
         rate_trapnights(guan_w) == 18186 && near(site_index_row(guan_w, "GUAN")$cpn, 100 * 10 / 18186),
       "GUAN 2015-10-19 to 2018-09-16: 360 plot-bouts, none flagged, as in the full record; 18,186 rate trap-nights (was 100 flagged, 14,000)")
# DSNY 2013 has no record in the full record, so a window holding it alone has
# no rate, and a window starting inside it rates 2014 only.
dsny_13 <- filter_window(pool_d$DSNY, "2013-01-01", "2013-12-31")
dsny_1314 <- filter_window(pool_d$DSNY, "2013-08-01", "2014-12-31")
assert(all(beetle_plot_bouts(dsny_13)$no_record) && is.na(rate_trapnights(dsny_13)) &&
         sum(beetle_plot_bouts(dsny_1314)$no_record) == 39L && rate_trapnights(dsny_1314) == 4901,
       "DSNY: a 2013 window has no rate; 2013-08-01 to 2014-12-31 rates 2014's 4,901 trap-nights")

# A listed species with no rate: at DSNY 2013-08 to 2014-12 the one Stenocrepis
# mexicana came from a long deployment, so its rate is NA (no catch in the rated
# trap-nights), not 0. rate_text() prints it as "no rate" on the community bars
# at both widths, and leaves every other rate as it printed before.
ct_1314 <- community_table(dsny_1314)
sm <- ct_1314[ct_1314$scientificName == "Stenocrepis mexicana", ]
assert(nrow(sm) == 1L && sm$individuals == 1 && is.na(sm$cpn) && sum(is.na(ct_1314$cpn)) == 1L &&
         identical(rate_text(c(1.51, NA, 0), ""), c("1.51", "no rate", "0")) &&
         identical(rate_text(c(1.51, NA), " /100TN"), c("1.51 /100TN", "no rate")) &&
         identical(rate_text(0.03), "0.03 per 100 trap-nights"),
       "DSNY 2013-08 to 2014-12: Stenocrepis mexicana (1 individual, long deployment) has no rate and prints \"no rate\"")

# ---- the long-deployment flag's days (beetle_qc()) ---------------------------
# The flag printed "stayed open 28 to 28 days on average" when its plot-bouts
# all ran the same length (GUAN's 10 long plot-bouts; DSNY 2013's one). One
# number when the two ends round the same, and "this plot-bout" for one.
long_detail <- function(d) {
  f <- Filter(function(x) identical(x$key, "longdeploy"), beetle_qc(d)$flags)
  if (length(f) == 1L) f[[1]]$detail else NA_character_
}
ld_guan <- long_detail(guan_w); ld_dsny <- long_detail(dsny_13); ld_yell <- long_detail(yell)
assert(startsWith(ld_guan, "Traps in these plot-bouts stayed open 28 days on average (the usual bout here ran 14).") &&
         startsWith(ld_dsny, "Traps in this plot-bout stayed open 28 days on average") &&
         startsWith(ld_yell, "Traps in these plot-bouts stayed open 118 to 119 days on average") &&
         !grepl("28 to 28", paste(ld_guan, ld_dsny)),
       "long-deployment flag: one number when the ends are equal (GUAN 28, DSNY 2013's one plot-bout 28), a range when not (YELL 118 to 119)")

# ---- the PDF report in a window with no beetle (R/report_pdf.R) ------------
# The report's diversity line named "a single-species catch" whenever q0 had no
# value, so the DSNY 2013 window, which holds 68 sampled plot-bouts and no
# beetle, read as a one-species catch. It now says no ground beetle was caught.
# The composer's own paragraphs are recorded as it draws them.
source("R/report_pdf.R")
report_paras <- function(d, label) {
  said <- character(0)
  real_draw_para <- draw_para
  assign("draw_para", function(txt, ...) { said <<- c(said, txt); real_draw_para(txt, ...) }, envir = globalenv())
  on.exit(assign("draw_para", real_draw_para, envir = globalenv()), add = TRUE)
  f <- tempfile(fileext = ".pdf"); on.exit(unlink(f), add = TRUE)
  suppressWarnings(render_beetle_report(f, d, label, FALSE, site = "DSNY"))
  said
}
div_13 <- grep("^Hill numbers", report_paras(dsny_13, "DSNY 2013"), value = TRUE)
div_1314 <- grep("^Hill numbers", report_paras(dsny_1314, "DSNY 2013-2014"), value = TRUE)
genus_only <- dsny_1314; genus_only$species_level <- FALSE     # the same catch, none named to species
div_genus <- grep("^Hill numbers", report_paras(genus_only, "DSNY genus only"), value = TRUE)
assert(length(div_13) == 1L && grepl("dominant species - no ground beetle caught.", div_13, fixed = TRUE) &&
         length(div_genus) == 1L && grepl("dominant species - no beetle identified to species.", div_genus, fixed = TRUE) &&
         length(div_1314) == 1L && grepl("q0 = 18 species", div_1314, fixed = TRUE) &&
         !grepl("single-species|no ground beetle|no beetle", div_1314),
       "PDF diversity line: DSNY 2013 says no ground beetle was caught (was \"a single-species catch\"), a catch with no species-level ID says so, and 2013-08 to 2014-12 names its 18 species")

# The composer gives the closing chart (chart_season()) from 1.6 to 2.9 in. At
# 1.6 in its y-axis title "catch / 100 trap-nights" ran about 1.03 in along a
# panel about 0.75 in high, up into the subtitle (DELA and YELL page 2). Laid
# out at 1.6 in on the report's own device, the title must fit along its panel.
season_fit <- function(d, h = 1.6) {
  f <- tempfile(fileext = ".pdf"); PDF_DEV(f, width = PG$cw, height = h)
  on.exit({ grDevices::dev.off(); unlink(f) }, add = TRUE)
  g <- ggplot2::ggplotGrob(chart_season(d))
  fixed <- vapply(seq_along(g$heights), function(i) grid::unitType(g$heights[i]) != "null", logical(1))
  panel <- h - sum(grid::convertHeight(g$heights[fixed], "in", valueOnly = TRUE))
  yl <- g$grobs[[which(g$layout$name == "ylab-l")]]$children[[1]]
  c(panel = panel, title = grid::convertWidth(grid::grobWidth(grid::textGrob(yl$label, gp = yl$gp)), "in", valueOnly = TRUE))
}
fit_dela <- season_fit(real_site("DELA")); fit_yell <- season_fit(yell)
assert(fit_dela[["title"]] <= fit_dela[["panel"]] && fit_yell[["title"]] <= fit_yell[["panel"]],
       sprintf("PDF closing chart at 1.6 in: the y-axis title (%.2f in) fits along the panel (%.2f in) at DELA and YELL",
               fit_dela[["title"]], fit_dela[["panel"]]))

# ---- the site's stated climate driver (R/climate.R) --------------------------
# The lead driver comes from the site's climate setting through the stated
# table, never from a search. Thin years are not used.
source("R/climate.R")
clim_b <- climate_load("data/climate.rds")
clim_feed <- readRDS("data/annual_signals.rds")
clim_feed <- clim_feed[clim_feed$signal == "beetle_activity", ]
clim_card <- function(s) {
  f <- clim_feed[clim_feed$site == s & !clim_feed$thin & is.finite(clim_feed$value), c("year", "value")]
  t <- climate_driver_test(clim_b, s, "beetle_activity", f, explore = c(precip_gs = 0L, temp_spring = 0L), nperm = 300L)
  list(test = t, lines = climate_card_lines(t, "Beetle catch rate", "ground beetles"))
}
cs <- clim_card("SRER"); ch <- clim_card("HARV")
assert(identical(cs$test$setting$setting, "monsoon_desert") &&
        identical(cs$test$links$driver[cs$test$links$role == "lead"], "precip_monsoon") &&
        grepl("Expected main driver: July to September rain", cs$lines$driver, fixed = TRUE),
      "Santa Rita's beetle card states July to September rain as the expected main driver")
assert(identical(ch$lines$tier, "none") && grepl("No weather driver is stated", ch$lines$driver, fixed = TRUE),
      "a forest site's beetle card states no weather driver")
assert(!grepl("drives|causes|explains", paste(unlist(cs$lines), collapse = " ")),
      "the card never says drives, causes or explains")
# A year with no beetle record has no value in the feed, so the driver card never
# pairs it: DSNY and OSBS 2013 each entered the card as 0.00 before.
for (s in c("DSNY", "OSBS")) {
  nr_links <- clim_card(s)$test$links
  assert(!is.null(nr_links) && nrow(nr_links) > 0L && all(nr_links$n > 0L) &&
           !any(grepl("(^|,)2013(,|$)", nr_links$years)),
         sprintf("the %s driver card pairs no 2013 value", s))
}
# The card reads the feed's thin flag, so a partial season that missed half the
# usual season leaves it: HEAL has 8 years (was 9, with 2015). JORN and SRER have
# no such year and read as before at the card's 2,000 shuffles (these two hold
# on main fbd9df3 too, by design).
card_full <- function(s) {
  f <- clim_feed[clim_feed$site == s & !clim_feed$thin & is.finite(clim_feed$value), c("year", "value")]
  climate_driver_test(clim_b, s, "beetle_activity", f, explore = c(precip_gs = 0L, temp_spring = 0L, precip_winter = 0L))$links
}
heal_links <- card_full("HEAL")
assert(all(heal_links$n == 8L) && !any(grepl("(^|,)2015(,|$)", heal_links$years)),
       "the HEAL driver card leaves 2015 out (a partial season that missed 68% of the usual season): 8 years, was 9")
for (cc in list(list("JORN", 8L, -0.19, 0.65), list("SRER", 7L, -0.22, 0.59))) {
  L <- card_full(cc[[1]]); L <- L[L$role == "lead", ]
  assert(nrow(L) == 1L && L$n == cc[[2]] && round(L$r, 2) == cc[[3]] && round(L$p, 2) == cc[[4]],
         sprintf("the %s driver card still reads n = %d, r = %.2f, p = %.2f", cc[[1]], cc[[2]], cc[[3]], cc[[4]]))
}
lp <- label_positions(c(248, 258, 24, 455), c(-3.9, -4.2, -4.2, 23.8))
assert(lp[1] != lp[2] && identical(label_positions(10, 3), "top center"),
      "label_positions puts the years of close points on different sides")

# A statistic stays on one line of the page (climate layer 2026-12-4). The
# layer returns the card's sentences as plain text; climate_nbsp() puts a
# no-break space beside the "=" in "r = " and "p = " and between a number and
# its degrees C, so a phone does not break a statistic from its value. The call
# goes where a line becomes HTML in server.R: each card line, the modal's
# setting line and the "in context" sentence. The line under "Why this driver"
# is table text with no statistic and stays as the table has it. These checks
# read server.R and fail on main 0b3f55c, where the five lines print the plain
# text.
card_fields <- c("setting", "driver", "caveat", "note", "pixel_caveat")
fn_of <- function(e) if (is.call(e) && is.name(e[[1]])) as.character(e[[1]]) else ""
ln_refs <- function(e, parent = "") {
  if (!is.call(e)) return(NULL)
  if (identical(e[[1]], as.name("$")) && identical(e[[2]], as.name("ln")) &&
      as.character(e[[3]]) %in% card_fields) {
    return(data.frame(field = as.character(e[[3]]), parent = parent))
  }
  out <- NULL
  for (i in seq_along(e)[-1L]) {
    if (!identical(e[[i]], quote(expr = ))) out <- rbind(out, ln_refs(e[[i]], fn_of(e)))
  }
  out
}
calls_where <- function(e, keep) {
  if (!is.call(e)) return(list())
  out <- if (keep(e)) list(e) else list()
  for (i in seq_along(e)[-1L]) {
    if (!identical(e[[i]], quote(expr = ))) out <- c(out, calls_where(e[[i]], keep))
  }
  out
}
server_exprs <- parse("server.R", keep.source = FALSE)
refs <- do.call(rbind, lapply(server_exprs, ln_refs))
shown <- refs[refs$parent != "is.null", , drop = FALSE]
assert(!is.null(refs) && nrow(shown) == 4L && all(shown$parent == "climate_nbsp") &&
         sum(shown$field == "setting") == 2L && all(c("driver", "caveat") %in% shown$field),
       sprintf("server.R: the card's setting, driver and caveat lines and the modal's setting line pass through climate_nbsp() (%d of %d)",
               sum(shown$parent == "climate_nbsp"), nrow(shown)))
context_p <- unlist(lapply(server_exprs, calls_where, function(e) {
  identical(e[[1]], quote(tags$p)) && identical(e[["class"]], "clim-context")
}), recursive = FALSE)
assert(length(context_p) == 1L && {
         a <- as.list(context_p[[1]])[-1L]
         a <- a[if (is.null(names(a))) TRUE else names(a) != "class"]
         length(a) == 1L && identical(fn_of(a[[1]]), "climate_nbsp")
       },
       "server.R: the \"in context\" sentence in the driver modal passes through climate_nbsp()")
nbsp_calls <- unlist(lapply(server_exprs, calls_where, function(e) identical(fn_of(e), "climate_nbsp")),
                     recursive = FALSE)
assert(length(nbsp_calls) == 11L &&
         !any(grepl("why_row|reason", vapply(nbsp_calls, function(e) paste(deparse(e), collapse = " "), ""))),
       sprintf("server.R: climate_nbsp() is called once at each of the eleven render lines (five in the driver card and its dialog, six below) and never on the \"Why this driver\" text (%d calls)",
               length(nbsp_calls)))

# The same holds outside the driver card (2026-12-09). The trend verdict, the
# driver scan's "best of 39 driver x lag, p = 0.59" line and the luck sentence in
# its honest note print "r = " and "p = " as HTML, and at 320 to 390 px a phone
# put the value on the next line (Range.getClientRects(): 15 split at SRER,
# DSNY and JORN on main dc4c7bd). Each sentence passes through climate_nbsp()
# where it becomes HTML; fmt_p() and trend_fail_clause() stay plain text for
# the PDF and the checks above. These checks fail on main dc4c7bd.
render_of <- function(id) {
  target <- call("$", as.name("output"), as.name(id))
  hit <- unlist(lapply(server_exprs, calls_where, function(e)
    length(e) == 3L && identical(e[[1]], as.name("<-")) && identical(e[[2]], target)), recursive = FALSE)
  if (length(hit) == 1L) hit[[1]][[3]] else NULL
}
html_args_using <- function(r, sym) Filter(function(a) sym %in% all.names(a),
  lapply(calls_where(r, function(e) identical(fn_of(e), "HTML") && length(e) >= 2L), function(e) e[[2]]))
stat_sprintf <- function(e) identical(fn_of(e), "sprintf") && length(e) >= 2L && is.character(e[[2]]) &&
  grepl("(^|[^[:alnum:]_.])[rp] = ", e[[2]], perl = TRUE)
tv_html <- html_args_using(render_of("trendVerdict"), "body")
assert(length(tv_html) == 1L && identical(fn_of(tv_html[[1]]), "climate_nbsp"),
       "server.R: the trend verdict passes its sentence through climate_nbsp() where it becomes HTML")
ec_html <- html_args_using(render_of("envCorrNote"), "ptxt")
assert(length(ec_html) == 1L && identical(fn_of(ec_html[[1]]), "climate_nbsp"),
       "server.R: the driver scan's \"best of ... p = \" line passes through climate_nbsp() where it becomes HTML")
hn_note <- render_of("envHonestNote")
hn_stat <- calls_where(hn_note, stat_sprintf)
hn_wrap <- calls_where(hn_note, function(e) identical(fn_of(e), "climate_nbsp") && length(e) == 2L && stat_sprintf(e[[2]]))
assert(length(hn_stat) == 3L && length(hn_wrap) == 3L,
       sprintf("server.R: each of the honest note's three luck sentences passes through climate_nbsp() (%d of %d)",
               length(hn_wrap), length(hn_stat)))
# The climate layer of 2026-12-15 also binds <, >, and the two or-equal signs
# beside r and p. The driver scan's dimmed line, "shuffle test p >= 0.05" with
# the or-equal sign, became HTML without climate_nbsp() and split at 390 px at
# SRER, JORN and DSNY on main fbd9df3 (3 of 51 statistics on screen at 320, 375
# and 390 px). It now passes through it once. This check fails on fbd9df3.
ds_sub <- render_of("envDredgeSub")
ds_wrap <- calls_where(ds_sub, function(e) identical(fn_of(e), "climate_nbsp") && length(e) == 2L &&
  is.character(e[[2]]) && grepl("shuffle test p ≥ 0.05", e[[2]], fixed = TRUE))
assert(length(ds_wrap) == 1L,
       "server.R: the driver scan's \"shuffle test p >= 0.05\" line passes through climate_nbsp() where it becomes HTML")
# The data zip passes the partial seasons to its effort table and says the rule.
zip_eby <- calls_where(render_of("reportCsv"), function(e) identical(fn_of(e), "effort_by_year"))
str_consts <- function(e) if (is.character(e)) e else if (is.call(e))
  unlist(lapply(as.list(e)[-1], function(x) if (identical(x, quote(expr = ))) NULL else str_consts(x)))
zip_txt <- paste(str_consts(render_of("reportCsv")), collapse = " ")
assert(length(zip_eby) == 1L && "beetle_partial_season" %in% all.names(zip_eby[[1]][["ps"]]) &&
         grepl("partial season", zip_txt, fixed = TRUE) && grepl("season_share_missed of 0.5 or more", zip_txt, fixed = TRUE),
       "server.R: the data zip's effort_by_year.csv carries each year's partial season and its README states the rule")

cat("OK: Ground Beetle effort, zero-catch, taxonomy, detection, QC, legacy and climate-driver contracts passed.\n")
