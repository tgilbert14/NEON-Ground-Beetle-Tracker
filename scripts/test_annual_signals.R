#!/usr/bin/env Rscript
# The Atlas feed builder (scripts/build_annual_signals.R) and the app's yearly
# series and pooled views on a made-up site, so the rule for a year with no
# ground beetle record is tested apart from the committed bundles (lead
# decisions 2026-12-06):
#
#   A site-year in which no sampled plot-bout holds a carabid record is not a
#   confirmed zero. The data cannot tell traps that caught none from samples
#   never sorted, so that year has no rate, and its plot-bouts leave every pooled
#   denominator (site rate, monthly rates, detection, accumulation). There is no
#   threshold: a year with one beetle in one plot-bout keeps its rate.
#
# Site TEST is written as a bundle the way scripts/refresh_data.R writes one,
# into a temporary data/sites, and read back through load_site_bundle(). Each
# year has three plots, one bout, four traps open 14 days: 168 trap-nights.
#   2016  no carabid record in any plot-bout     -> no value, thin, with the reason
#   2017  one beetle in one plot-bout            -> 100 x 1 / 168 = 0.595238
#   2018  75 beetles of three species            -> 100 x 75 / 168 = 44.642857
#   2023  two beetles in one plot-bout           -> 100 x 2 / 168 = 1.190476
#
# Both 2018 rows also name the 2018 trap cut and both 2023 rows the 2023 plot
# cut, in the app's own words, the labels in R/sampling_notes.R, with the
# kept-plot ratio where the site's sampling notes carry one (the suite
# convention: a note names a design change in its first year); value, effort and
# thin stay as they are, and the builder stops when a label is lost. A site names
# a design change only when it has a sampled year before it: site TST2, TEST's
# 2018 and 2023 samples alone, names no 2018 trap cut.
#
# Partial seasons (lead decision 2026-12-15). Site SEAS has one plot; a June
# bout is 40 trap-nights, July 60 and August 100, so the usual season is 200.
#   2015  June to August, no carabid record     -> no rate, not judged
#   2016, 2017  June to August                  -> full seasons
#   2018  June and July: no August bout, 100 of 200 missed (the boundary)
#                                               -> thin, value kept, note with 50%
#   2019  July and August: no June bout, 40 of 200 missed
#                                               -> note only, not thin
# Site ALLP misses one of its four core months every year, so no year is a full
# season: a month's usual is then its median over every year in the calendar, a
# skipped month counting 0 (June 40, July 80, August 40, September 40). Each
# year gets its share (0.2, 0.4, 0.2, 0.2) and none is thin.
#
#   Rscript --vanilla scripts/test_annual_signals.R

Sys.setenv(GBT_ANNUAL_SIGNALS_DRY = "1", GBT_LIVE = "0")
suppressMessages(suppressWarnings(source("scripts/build_annual_signals.R")))

assert <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)

years <- c(2016:2018, 2023L)
plots <- c("P1", "P2", "P3")
traps <- c("A", "B", "C", "D")
grid <- expand.grid(trapID = traps, plotID = plots, year = years, stringsAsFactors = FALSE)
field <- data.frame(
  siteID = "TEST", plotID = grid$plotID, trapID = grid$trapID,
  sampleID = sprintf("TEST_%s.%s.%d", grid$plotID, grid$trapID, grid$year),
  collectDate = as.Date(sprintf("%d-07-15", grid$year)),
  sampleCollected = "Y", trappingDays = 14, stringsAsFactors = FALSE)
sorting <- data.frame(
  siteID = "TEST",
  plotID = c("P2", "P1", "P2", "P3", "P1"),
  sampleID = c("TEST_P2.A.2017", "TEST_P1.A.2018", "TEST_P2.B.2018", "TEST_P3.C.2018", "TEST_P1.D.2023"),
  subsampleID = c("SS1", "SS2", "SS3", "SS4", "SS5"),
  collectDate = as.Date(c("2017-07-15", rep("2018-07-15", 3), "2023-07-15")),
  sampleType = "carabid",
  taxonID = c("CARNEM", "PTEMEL", "HARPEN", "CARNEM", "PTEMEL"),
  scientificName = c("Carabus nemoralis", "Pterostichus melanarius", "Harpalus pensylvanicus",
                     "Carabus nemoralis", "Pterostichus melanarius"),
  taxonRank = "species",
  individualCount = c(1, 30, 25, 20, 2),
  stringsAsFactors = FALSE)
raw <- list(bet_fielddata = field, bet_sorting = sorting)

# Write the bundle as scripts/refresh_data.R does: plain columns, a Date column.
as_bundle <- function(raw) {
  bundle <- assemble_beetles(raw)
  for (nm in names(bundle)) {
    col <- bundle[[nm]]
    bundle[[nm]] <-
      if (nm == "collectDate") as.Date(substr(as.character(col), 1, 10))
      else if (nm %in% c("individualCount", "trapnights", "traps_sampled", "effort_records")) as.numeric(as.character(col))
      else if (is.character(col) || is.factor(col)) as.character(col)
      else col
  }
  bundle
}
bundle <- as_bundle(raw)
site_dir <- file.path(tempfile("gbt-signals-"), "sites")
dir.create(site_dir, recursive = TRUE)
saveRDS(tibble::as_tibble(bundle), file.path(site_dir, "TEST.rds"), version = 2, compress = "xz")
SITE_DIR <- site_dir   # load_site_bundle() reads SITE_DIR

phrase <- "cannot tell traps that caught none from samples never sorted"
sig <- build_annual_signals("TEST")
act <- sig[sig$signal == "beetle_activity", ]
rich <- sig[sig$signal == "beetle_richness_rare", ]
assert(identical(act$year, years) && all(act$effort == 168),
       "TEST has one activity row a year, each over 168 trap-nights")

a16 <- act[act$year == 2016L, ]
assert(is.na(a16$value) && isTRUE(a16$thin) && grepl(phrase, a16$note, fixed = TRUE),
       "a year with no carabid record in any plot-bout has no activity value, is thin and says why (was 0)")
r16 <- rich[rich$year == 2016L, ]
assert(is.na(r16$value) && isTRUE(r16$thin), "that year has no rarefied richness either")

a17 <- act[act$year == 2017L, ]
assert(isTRUE(abs(a17$value - round(100 / 168, 6)) < 1e-9) && identical(a17$thin, FALSE) &&
         identical(a17$note, ""),
       "a year with one beetle in one plot-bout keeps its rate (0.595238), not thin, no note")
a18 <- act[act$year == 2018L, ]
assert(isTRUE(abs(a18$value - round(100 * 75 / 168, 6)) < 1e-9) && identical(a18$thin, FALSE),
       "a year with 75 beetles keeps its rate (44.642857)")
assert(!any(act$value %in% 0), "no activity value on the made-up site is zero")

# The 2018 trap cut, named on both 2018 rows and on no other row.
trap <- "3 traps per plot from 2018"
r18 <- rich[rich$year == 2018L, ]
assert(identical(a18$note, trap) && identical(a18$effort, 168) && identical(r18$note, trap) &&
         is.finite(r18$value) && identical(r18$thin, FALSE),
       "both 2018 rows name the 2018 trap cut and keep their values, not thin")
assert(!any(grepl(trap, sig$note[sig$year != 2018L], fixed = TRUE)),
       "only 2018 rows name the 2018 trap cut")

# The 2023 plot cut. TEST has no kept-plot note in the app's sampling notes, so
# its 2023 rows carry the design note's label alone; no other year names the cut.
cut <- "6 plots per site from 2023"
a23 <- act[act$year == 2023L, ]
r23 <- rich[rich$year == 2023L, ]
assert(isTRUE(abs(a23$value - round(100 * 2 / 168, 6)) < 1e-9) && identical(a23$thin, FALSE) &&
         identical(a23$effort, 168) && identical(a23$note, cut),
       "the 2023 activity row keeps its rate (1.190476), not thin, and its note names the 2023 plot cut")
assert(is.na(r23$value) && isTRUE(r23$thin) &&
         identical(r23$note, paste0("2 species-level individuals, under the 50 needed to rarefy; ", cut)),
       "the 2023 richness row says why it has no value, then names the 2023 plot cut")
assert(!any(grepl(cut, sig$note[sig$year != 2023L], fixed = TRUE)),
       "only 2023 rows name the 2023 plot cut")

# A site whose first sampled year is 2018 had no design before it, so its 2018
# rows name no trap cut (the trend chart draws no 2018 line there); its 2023 rows
# still name the plot cut.
yr_b <- as.integer(format(bundle$collectDate, "%Y"))
b2 <- bundle[!is.na(yr_b) & yr_b >= 2018L, , drop = FALSE]
b2$siteID <- "TST2"
saveRDS(tibble::as_tibble(b2), file.path(site_dir, "TST2.rds"), version = 2, compress = "xz")
sig2 <- build_annual_signals("TST2")
assert(identical(sig2$year, rep(c(2018L, 2023L), each = 2L)) &&
         identical(sig2$note[sig2$year == 2018L], c("", "")) &&
         identical(sig2$note[sig2$year == 2023L],
                   c(cut, paste0("2 species-level individuals, under the 50 needed to rarefy; ", cut))),
       "a site whose first sampled year is 2018 names no 2018 trap cut, and still names the 2023 plot cut")

# Where the site's sampling notes carry the 2023 kept-plot ratio (outside 0.8 to
# 1.25), both 2023 rows carry that note's label too, in the app's words.
kept <- measured_sampling_notes(NULL, data.frame(site = "TEST", kept_ratio = 0.5, kept_plots = 6L))
assert(identical(kept$label, "2023 plots: 0.50x the old rate"), "the app labels a 0.5 kept-plot ratio")
notes_app <- SAMPLING_NOTES
SAMPLING_NOTES <- rbind(notes_app, kept)   # the builder reads SAMPLING_NOTES
sig_kept <- build_annual_signals("TEST")
SAMPLING_NOTES <- notes_app
k23 <- sig_kept[sig_kept$year == 2023L, ]
assert(identical(k23$note, c(paste0(cut, "; 2023 plots: 0.50x the old rate"),
                             paste0("2 species-level individuals, under the 50 needed to rarefy; ", cut,
                                    "; 2023 plots: 0.50x the old rate"))),
       "with a kept-plot note, both 2023 rows carry the cut and the kept-plot ratio")
same <- c("site", "year", "signal", "value", "unit", "effort", "effort_unit", "thin")
assert(identical(sig_kept[same], sig[same]) && identical(sig_kept$note[sig_kept$year != 2023L], sig$note[sig$year != 2023L]),
       "the kept-plot note changes no value, effort or thin cell and no other year's note")

# The builder stops when the sampling notes lose a design label.
SAMPLING_NOTES <- notes_app[!(notes_app$kind == "design" & format(notes_app$start, "%Y") == "2018"), , drop = FALSE]
lost <- tryCatch({ build_annual_signals("TEST"); FALSE }, error = function(e) TRUE)
SAMPLING_NOTES <- notes_app
assert(lost, "the builder stops when the sampling notes lose the 2018 design label")

# The app's own yearly series reads the same rule.
d <- load_site_bundle("TEST")
sy <- beetle_site_years(d)
assert(identical(sy$no_record, c(TRUE, FALSE, FALSE, FALSE)) && identical(sy$unavailable, c(TRUE, FALSE, FALSE, FALSE)) &&
         identical(sy$record_plot_bouts, c(0L, 1L, 3L, 1L)) && is.na(sy$cpn[1]) &&
         isTRUE(abs(sy$cpn[2] - 100 / 168) < 1e-12),
       "beetle_site_years: 2016 has no record and no rate, 2017 keeps 100 x 1 / 168")
tr <- annual_trend(d, sy = sy)
tc <- trend_call(tr)
assert(is.na(tr$metric[tr$year == 2016L]) && !(2016L %in% attr(tr, "years_fit")) &&
         identical(as.integer(tc$years_no_record), 2016L) && !(2016L %in% tc$years_thin) &&
         isTRUE(abs(tr$metric[tr$year == 2017L] - 100 / 168) < 1e-9),
       "the trend leaves 2016 out as a year with no record and keeps 2017's rate")

# The pooled views read the same rule (beetle_confirmed_plot_bouts()): 2016's
# three plot-bouts leave every pooled denominator. 78 beetles over 504 of the
# 672 trap-nights; before, over all 672 (11.607143).
row <- site_index_row(d, "TEST")
assert(row$trapnights == 672 && row$trapnights_rate == 504 && isTRUE(abs(row$cpn - 100 * 78 / 504) < 1e-12),
       "the site rate is 100 x 78 / 504 = 15.476190, 2016 left out (was 100 x 78 / 672 = 11.607143)")
assert(attr(occupancy_table(d), "n_samp") == 9L && nrow(accumulation_by_bout(d)) == 9L,
       "detection frequency and species accumulation count 9 plot-bouts (was 12)")
se <- seasonality(d)
assert(identical(se$mon, 7L) && isTRUE(abs(se$cpn - 100 * 78 / 504) < 1e-12) &&
         is.na(tr$cpn_core[tr$year == 2016L]),
       "the July rate is 100 x 78 / 504 and 2016 has no season-standardised value (was 0)")

# ---- partial seasons ------------------------------------------------------------
# One plot; each bout is one trap sample per trap. `plan` lists the months each
# year sampled; `days` and `traps` give a month's trap-nights; a year in
# `sorted` has one beetle in its first bout, any other year no carabid record.
season_site <- function(code, plan, days, traps, sorted) {
  bouts <- do.call(rbind, lapply(names(plan), function(y)
    data.frame(year = as.integer(y), mon = plan[[y]], stringsAsFactors = FALSE)))
  field <- do.call(rbind, lapply(seq_len(nrow(bouts)), function(i) {
    m <- as.character(bouts$mon[i]); tr <- LETTERS[seq_len(traps[[m]])]
    data.frame(siteID = code, plotID = "P1", trapID = tr,
               sampleID = sprintf("%s_P1.%s.%d%02d", code, tr, bouts$year[i], bouts$mon[i]),
               collectDate = as.Date(sprintf("%d-%02d-15", bouts$year[i], bouts$mon[i])),
               sampleCollected = "Y", trappingDays = days[[m]], stringsAsFactors = FALSE)
  }))
  first <- bouts[!duplicated(bouts$year) & bouts$year %in% sorted, , drop = FALSE]
  sorting <- data.frame(siteID = code, plotID = "P1",
                        sampleID = sprintf("%s_P1.A.%d%02d", code, first$year, first$mon),
                        subsampleID = sprintf("SS%d", seq_len(nrow(first))),
                        collectDate = as.Date(sprintf("%d-%02d-15", first$year, first$mon)),
                        sampleType = "carabid", taxonID = "CARNEM", scientificName = "Carabus nemoralis",
                        taxonRank = "species", individualCount = 1, stringsAsFactors = FALSE)
  saveRDS(tibble::as_tibble(as_bundle(list(bet_fielddata = field, bet_sorting = sorting))),
          file.path(site_dir, paste0(code, ".rds")), version = 2, compress = "xz")
  load_site_bundle(code)
}

d_seas <- season_site("SEAS", plan = list(`2015` = 6:8, `2016` = 6:8, `2017` = 6:8, `2018` = 6:7, `2019` = 7:8),
                      days = c(`6` = 10, `7` = 15, `8` = 20), traps = c(`6` = 4, `7` = 4, `8` = 5),
                      sorted = 2016:2019)
ps <- beetle_partial_season(d_seas)
assert(identical(attr(ps, "core"), 6:8) && identical(ps$year, 2015:2019) &&
         identical(ps$partial, c(NA, FALSE, FALSE, TRUE, TRUE)) &&
         isTRUE(all.equal(ps$season_share_missed, c(NA, 0, 0, 100 / 200, 40 / 200))) &&
         identical(ps$season_thin, c(NA, FALSE, FALSE, TRUE, FALSE)) &&
         identical(ps$months_missed, c(NA, "", "", "Aug", "Jun")),
       "SEAS: June to August are core; 2018 misses August (100 of 200), 2019 June (40 of 200), 2015 has no rate and is not judged")
sig_s <- build_annual_signals("SEAS")
act_s <- sig_s[sig_s$signal == "beetle_activity", ]
rich_s <- sig_s[sig_s$signal == "beetle_richness_rare", ]
part18 <- "partial season: no Aug bout (50% of the usual season's trap-nights missed)"
assert(isTRUE(act_s$thin[act_s$year == 2018L]) && isTRUE(abs(act_s$value[act_s$year == 2018L] - 1) < 1e-9) &&
         act_s$effort[act_s$year == 2018L] == 100 &&
         identical(act_s$note[act_s$year == 2018L], paste0(part18, "; ", trap)),
       "a partial season that missed half the usual season's trap-nights is thin, keeps its value (100 x 1 / 100) and says so before the 2018 trap cut")
assert(identical(act_s$thin[act_s$year == 2019L], FALSE) &&
         isTRUE(abs(act_s$value[act_s$year == 2019L] - round(100 / 160, 6)) < 1e-9) &&
         identical(act_s$note[act_s$year == 2019L], "partial season: no Jun bout"),
       "a partial season that missed a fifth of the usual season is noted, not thin")
assert(identical(act_s$thin[act_s$year %in% 2016:2017], c(FALSE, FALSE)) &&
         identical(act_s$note[act_s$year %in% 2016:2017], c("", "")),
       "full seasons are not thin and have no note")
a15 <- act_s[act_s$year == 2015L, ]
assert(is.na(a15$value) && isTRUE(a15$thin) && grepl(phrase, a15$note, fixed = TRUE) &&
         !grepl("partial season", a15$note, fixed = TRUE),
       "a year with no rate keeps its own reason and is not called a partial season")
assert(identical(rich_s$thin, c(TRUE, TRUE, TRUE, TRUE, TRUE)) &&
         identical(grepl("partial season", rich_s$note, fixed = TRUE), c(FALSE, FALSE, FALSE, TRUE, TRUE)) &&
         startsWith(rich_s$note[rich_s$year == 2018L], part18),
       "the richness rows carry the same partial-season notes")
# The trend's season check reads the same calendar and leaves out both partial
# years; the feed marks thin only the one that missed half the season.
tr_s <- annual_trend(d_seas)
assert(identical(tr_s$partial, c(NA, FALSE, FALSE, TRUE, TRUE)) &&
         identical(as.integer(trend_call(tr_s)$years_partial), c(2018L, 2019L)),
       "SEAS: the trend's season check leaves out 2018 and 2019")

d_allp <- season_site("ALLP", plan = list(`2016` = 7:9, `2017` = c(6L, 8L, 9L), `2018` = c(6L, 7L, 9L), `2019` = 6:8),
                      days = c(`6` = 10, `7` = 20, `8` = 10, `9` = 10), traps = c(`6` = 4, `7` = 4, `8` = 4, `9` = 4),
                      sorted = 2016:2019)
pa <- beetle_partial_season(d_allp)
assert(identical(attr(pa, "core"), 6:9) && identical(pa$partial, rep(TRUE, 4)) &&
         isTRUE(all.equal(pa$season_share_missed, c(40, 80, 40, 40) / 200)) &&
         identical(pa$season_thin, rep(FALSE, 4)),
       "ALLP: with no full season, a month's usual is its median over every year (0 where skipped): shares 0.2, 0.4, 0.2, 0.2")
sig_a <- build_annual_signals("ALLP")
assert(identical(sig_a$thin[sig_a$signal == "beetle_activity"], rep(FALSE, 4)) &&
         identical(sig_a$note[sig_a$signal == "beetle_activity" & sig_a$year == 2017L], "partial season: no Jul bout"),
       "ALLP: every year is a partial season with a note, none thin")

unlink(dirname(site_dir), recursive = TRUE)
cat("OK: annual signals give a year with no beetle record no rate, keep a year with one beetle,",
    "name the 2018 trap cut and the 2023 plot cut on their first year's rows, and mark a partial",
    "season thin when it missed half the usual season's trap-nights.\n")
