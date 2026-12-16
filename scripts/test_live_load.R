#!/usr/bin/env Rscript
# A site downloaded live is cleaned the way a bundled site is (lead brief
# 2026-12-15). Before, fetch_neon_beetles() returned assemble_beetles() output as
# it came, without the refresh's plain columns, clean_beetle() or the source tag.
# Run on fbd9df3 with this file's tables (its loader stood in the same way), the
# live table had no date, year, ym, mon, species_level or scientificName_verbatim
# column, counted Carabus nemoralis nemoralis apart from its species, had no
# source tag and still carried the sort record.
#
# Offline: the loader is a stand-in for neonUtilities::loadByProduct that returns
# made-up tables shaped like a download (collectDate as a POSIXct time in GMT).
# No NEON request is made and no token is read. The same tables go through the
# bundle path (the refresh's plain columns, saveRDS, load_site_bundle()) and the
# live path (fetch_neon_beetles()); the two site tables must be identical().
#
#   Rscript --vanilla scripts/test_live_load.R

suppressMessages(suppressWarnings(source("global.R")))
Sys.unsetenv("NEON_TOKEN")

assert <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)

# Site LIVE, two plots, four traps open 14 days, a bout in July of 2019 and 2020.
# LIVE_002 caught nothing in 2020 (an effort anchor only). One sorting row names a
# subspecies, which the species key merges into its binomial, and one has no
# count, which is not a catch.
when <- function(x) as.POSIXct(x, tz = "GMT")
grid <- expand.grid(trapID = c("A", "B", "C", "D"), plotID = c("LIVE_001", "LIVE_002"),
                    year = c(2019L, 2020L), stringsAsFactors = FALSE)
field <- data.frame(
  siteID = "LIVE", plotID = grid$plotID, trapID = grid$trapID,
  sampleID = sprintf("%s.%s.%d0715", grid$plotID, grid$trapID, grid$year),
  collectDate = when(sprintf("%d-07-15 16:30:00", grid$year)),
  sampleCollected = "Y", trappingDays = 14, stringsAsFactors = FALSE)
sorting <- data.frame(
  siteID = "LIVE",
  plotID = c("LIVE_001", "LIVE_001", "LIVE_002", "LIVE_001", "LIVE_001"),
  sampleID = c("LIVE_001.A.20190715", "LIVE_001.B.20190715", "LIVE_002.A.20190715",
               "LIVE_001.A.20200715", "LIVE_001.C.20200715"),
  subsampleID = sprintf("SS%d", 1:5),
  collectDate = when(c(rep("2019-07-15 16:30:00", 3), rep("2020-07-15 16:30:00", 2))),
  sampleType = "carabid",
  taxonID = c("CARNEM", "PTEMEL", "CARNEM2", "CARNEM", "PTEMEL"),
  scientificName = c("Carabus nemoralis", "Pterostichus melanarius",
                     "Carabus nemoralis nemoralis", "Carabus nemoralis", "Pterostichus melanarius"),
  taxonRank = c("species", "species", "subspecies", "species", "species"),
  individualCount = c(3L, 1L, 2L, 4L, NA),
  stringsAsFactors = FALSE)
raw <- list(bet_fielddata = field, bet_sorting = sorting)

# The live path, with the stand-in loader.
calls <- list()
stand_in <- function(...) { calls[[length(calls) + 1L]] <<- list(...); raw }
live <- fetch_neon_beetles("LIVE", "2019-01-01", "2020-12-31", loader = stand_in)
assert(length(calls) == 1L && identical(calls[[1]]$dpID, NEON_DPID) && identical(calls[[1]]$site, "LIVE") &&
         identical(calls[[1]]$startdate, "2019-01") && identical(calls[[1]]$enddate, "2020-12") &&
         identical(calls[[1]]$package, "basic") && identical(calls[[1]]$token, ""),
       "fetch_neon_beetles() asks its loader once for DP1.10022.001 at LIVE, 2019-01 to 2020-12, basic, with no token here")

# The bundle path: the refresh's plain columns, saved and read back.
site_dir <- file.path(tempfile("gbt-live-"), "sites")
dir.create(site_dir, recursive = TRUE)
saveRDS(beetle_plain_columns(assemble_beetles(raw)), file.path(site_dir, "LIVE.rds"), version = 2, compress = "xz")
SITE_DIR <- site_dir   # load_site_bundle() reads SITE_DIR
bundled <- load_site_bundle("LIVE")
unlink(dirname(site_dir), recursive = TRUE)

assert(identical(live, bundled),
       "a live download and a bundle built from the same tables give identical site tables")
assert(identical(attr(live, "source"), "neon") && inherits(live$collectDate, "Date") &&
         identical(sort(unique(live$year)), c(2019L, 2020L)) && all(c("date", "mon", "ym") %in% names(live)),
       "the live table carries the source tag, a Date collectDate and the date, year, month columns")
catches <- live[live$record_type == "catch", , drop = FALSE]
assert(nrow(catches) == 4L && sum(catches$individualCount) == 10 &&
         identical(sort(unique(catches$scientificName)), c("Carabus nemoralis", "Pterostichus melanarius")) &&
         "Carabus nemoralis nemoralis" %in% catches$scientificName_verbatim,
       "the live table drops the row with no count and merges the subspecies into its species")
assert(sum(live$record_type == "effort") == 4L && sum(live$trapnights[live$record_type == "effort"]) == 4 * 4 * 14,
       "the live table has one effort anchor per plot-bout: 4 plot-bouts of 56 trap-nights")

# Every path takes the same steps: the refresh writes bundles with
# beetle_plain_columns(), and load_site_bundle() and fetch_neon_beetles() both
# end in beetle_site_table().
refresh_calls <- all.names(parse("scripts/refresh_data.R", keep.source = FALSE))
assert("beetle_plain_columns" %in% refresh_calls,
       "scripts/refresh_data.R writes each bundle's columns with beetle_plain_columns()")
assert("beetle_site_table" %in% all.names(body(load_site_bundle)) &&
         all(c("beetle_site_table", "beetle_plain_columns") %in% all.names(body(fetch_neon_beetles))) &&
         !"clean_beetle" %in% c(all.names(body(load_site_bundle)), all.names(body(fetch_neon_beetles))),
       "load_site_bundle() and fetch_neon_beetles() clean through beetle_site_table() alone")

cat("OK: a live download is cleaned as a bundled site is (identical tables from the same download), offline.\n")
