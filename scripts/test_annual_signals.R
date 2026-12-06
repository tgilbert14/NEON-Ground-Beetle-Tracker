#!/usr/bin/env Rscript
# The Atlas feed builder (scripts/build_annual_signals.R) and the app's yearly
# series on a made-up site, so the rule for a year with no ground beetle record
# is tested apart from the committed bundles (lead decision 2026-12-06):
#
#   A site-year in which no sampled plot-bout holds a carabid record is not a
#   confirmed zero. The data cannot tell traps that caught none from samples
#   never sorted, so that year has no rate. There is no threshold: a year with
#   one beetle in one plot-bout keeps its rate.
#
# Site TEST is written as a bundle the way scripts/refresh_data.R writes one,
# into a temporary data/sites, and read back through load_site_bundle(). Each
# year has three plots, one bout, four traps open 14 days: 168 trap-nights.
#   2016  no carabid record in any plot-bout     -> no value, thin, with the reason
#   2017  one beetle in one plot-bout            -> 100 x 1 / 168 = 0.595238
#   2018  75 beetles of three species            -> 100 x 75 / 168 = 44.642857
#
#   Rscript --vanilla scripts/test_annual_signals.R

Sys.setenv(GBT_ANNUAL_SIGNALS_DRY = "1", GBT_LIVE = "0")
suppressMessages(suppressWarnings(source("scripts/build_annual_signals.R")))

assert <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)

years <- 2016:2018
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
  plotID = c("P2", "P1", "P2", "P3"),
  sampleID = c("TEST_P2.A.2017", "TEST_P1.A.2018", "TEST_P2.B.2018", "TEST_P3.C.2018"),
  subsampleID = c("SS1", "SS2", "SS3", "SS4"),
  collectDate = as.Date(c("2017-07-15", rep("2018-07-15", 3))),
  sampleType = "carabid",
  taxonID = c("CARNEM", "PTEMEL", "HARPEN", "CARNEM"),
  scientificName = c("Carabus nemoralis", "Pterostichus melanarius", "Harpalus pensylvanicus",
                     "Carabus nemoralis"),
  taxonRank = "species",
  individualCount = c(1, 30, 25, 20),
  stringsAsFactors = FALSE)
raw <- list(bet_fielddata = field, bet_sorting = sorting)

# Write the bundle as scripts/refresh_data.R does: plain columns, a Date column.
bundle <- assemble_beetles(raw)
for (nm in names(bundle)) {
  col <- bundle[[nm]]
  bundle[[nm]] <-
    if (nm == "collectDate") as.Date(substr(as.character(col), 1, 10))
    else if (nm %in% c("individualCount", "trapnights", "traps_sampled", "effort_records")) as.numeric(as.character(col))
    else if (is.character(col) || is.factor(col)) as.character(col)
    else col
}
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

# The app's own yearly series reads the same rule.
d <- load_site_bundle("TEST")
sy <- beetle_site_years(d)
assert(identical(sy$no_record, c(TRUE, FALSE, FALSE)) && identical(sy$unavailable, c(TRUE, FALSE, FALSE)) &&
         identical(sy$record_plot_bouts, c(0L, 1L, 3L)) && is.na(sy$cpn[1]) &&
         isTRUE(abs(sy$cpn[2] - 100 / 168) < 1e-12),
       "beetle_site_years: 2016 has no record and no rate, 2017 keeps 100 x 1 / 168")
tr <- annual_trend(d, sy = sy)
tc <- trend_call(tr)
assert(is.na(tr$metric[tr$year == 2016L]) && !(2016L %in% attr(tr, "years_fit")) &&
         identical(as.integer(tc$years_no_record), 2016L) && !(2016L %in% tc$years_thin) &&
         isTRUE(abs(tr$metric[tr$year == 2017L] - 100 / 168) < 1e-9),
       "the trend leaves 2016 out as a year with no record and keeps 2017's rate")

unlink(dirname(site_dir), recursive = TRUE)
cat("OK: annual signals give a year with no beetle record no rate, and keep a year with one beetle.\n")
