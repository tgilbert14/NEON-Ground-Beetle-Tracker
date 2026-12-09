#!/usr/bin/env Rscript
# The sort record of each collected trap sample (R/helpers.R
# beetle_sort_evidence(), lead decision 2026-12-09, Phase A), on made-up raw
# tables put through assemble_beetles() the way scripts/refresh_data.R builds a
# bundle. No NEON request.
#
# Site TEST, plots P1 to P3, traps N, S and W, each open 14 days (P3 in 2017 30
# days, a long deployment):
#   2013  field rows only, no sorting row (the DSNY 2013 shape)
#   2014  carabid rows at P1 N and P2 S, no bycatch row (before trap-level bycatch)
#   2016  P1 N  carabid (3) and invert bycatch          -> carabid
#         P1 S  invert bycatch only                      -> sorted_no_carabid
#         P1 W  no sorting row                           -> none
#         P2 N  vert bycatch herp only                   -> vertebrate_only
#         P2 S  carabid with individualCount 0           -> carabid, no beetle
#         P2 W  'insect bycatch', in no list             -> none (counted as neither)
#         P3    one pooled invert bycatch row, no sampleID and no trapID
#                                                        -> N, S, W sorted_no_carabid
#         a bycatch row for plot P9 trap X, which no field row holds
#         a bycatch row for P1 E, whose field record says not collected
#   2017  carabids at P1 N, P2 W and P3 S; P1 S invert bycatch with no sampleID
#         (joined by plot, trap and date)
# Each case runs on its own and the script stops at the end if any failed.
#
#   Rscript --vanilla scripts/test_sort_status.R

suppressMessages({
  library(dplyr)
  library(tibble)
})
source("R/helpers.R")

sid <- function(plot, trap, date) sprintf("TEST_%s.%s.%s", plot, trap, format(as.Date(date), "%Y%m%d"))
dates <- as.Date(c("2013-07-15", "2014-07-15", "2016-07-15", "2017-07-15"))
grid <- expand.grid(trapID = c("N", "S", "W"), plotID = c("P1", "P2", "P3"), d = seq_along(dates),
                    stringsAsFactors = FALSE)
grid$collectDate <- dates[grid$d]
field <- data.frame(
  siteID = "TEST", plotID = grid$plotID, trapID = grid$trapID, collectDate = grid$collectDate,
  sampleID = sid(grid$plotID, grid$trapID, grid$collectDate), sampleCollected = "Y",
  trappingDays = ifelse(grid$collectDate == as.Date("2017-07-15") & grid$plotID == "P3", 30, 14),
  sampleCondition = "OK", samplingImpractical = NA_character_, cupStatus = "OK",
  lidStatus = "OK", fluidLevel = "OK", stringsAsFactors = FALSE)
field$sampleCondition[field$plotID == "P3" & field$trapID == "W" &
                        field$collectDate == as.Date("2016-07-15")] <- "Sample incomplete"
field <- rbind(field, data.frame(
  siteID = "TEST", plotID = "P1", trapID = "E", collectDate = as.Date("2016-07-15"),
  sampleID = sid("P1", "E", "2016-07-15"), sampleCollected = "N", trappingDays = NA,
  sampleCondition = NA, samplingImpractical = "location flooded", cupStatus = NA,
  lidStatus = NA, fluidLevel = NA, stringsAsFactors = FALSE))

srow <- function(plot, trap, date, type, name = NA_character_, rank = NA_character_, n = NA_real_,
                 sample = if (is.na(trap)) NA_character_ else sid(plot, trap, date)) {
  data.frame(siteID = "TEST", plotID = plot, trapID = trap, sampleID = sample,
             collectDate = as.Date(date), sampleType = type,
             taxonID = if (is.na(name)) NA_character_ else toupper(substr(gsub(" ", "", name), 1, 6)),
             scientificName = name, taxonRank = rank, individualCount = n, stringsAsFactors = FALSE)
}
sorting <- rbind(
  srow("P1", "N", "2014-07-15", "carabid", "Carabus nemoralis", "species", 2),
  srow("P2", "S", "2014-07-15", "carabid", "Pterostichus melanarius", "species", 1),
  srow("P1", "N", "2016-07-15", "carabid", "Carabus nemoralis", "species", 3),
  srow("P1", "N", "2016-07-15", "invert bycatch"),
  srow("P1", "S", "2016-07-15", "invert bycatch"),
  srow("P2", "N", "2016-07-15", "vert bycatch herp"),
  srow("P2", "S", "2016-07-15", "carabid", "Harpalus pensylvanicus", "species", 0),
  srow("P2", "W", "2016-07-15", "insect bycatch"),
  srow("P3", NA, "2016-07-15", "invert bycatch"),
  srow("P9", "X", "2016-07-15", "invert bycatch", sample = "TEST_P9.X.20160715"),
  srow("P1", "E", "2016-07-15", "invert bycatch"),
  srow("P1", "N", "2017-07-15", "carabid", "Carabus nemoralis", "species", 5),
  srow("P2", "W", "2017-07-15", "carabid", "Amara sp.", "genus", 2),
  srow("P3", "S", "2017-07-15", "carabid", "Pterostichus melanarius", "species", 4),
  srow("P1", "S", "2017-07-15", "invert bycatch", sample = NA_character_))
sorting$subsampleID <- sprintf("SS%02d", seq_len(nrow(sorting)))
RAW <- list(bet_fielddata = field, bet_sorting = sorting)

# assemble_beetles() with its printed lines caught.
assemble <- function(raw) {
  msgs <- character(0)
  b <- withCallingHandlers(assemble_beetles(raw), message = function(m) {
    msgs <<- c(msgs, sub("\n$", "", conditionMessage(m)))
    invokeRestart("muffleMessage")
  })
  list(bundle = b, messages = msgs)
}
evidence <- function(b) attr(b, "sort_evidence", exact = TRUE)
trap <- function(b, plot, trapID, date) {
  t <- evidence(b)$traps
  if (is.null(t)) return(NULL)
  t[t$plotID == plot & t$trapID == trapID & t$collectDate == as.Date(date), , drop = FALSE]
}
status_of <- function(b, plot, trapID, date) {
  r <- trap(b, plot, trapID, date)
  if (is.null(r) || nrow(r) != 1L) NA_character_ else r$sort_status
}

A <- assemble(RAW)
B <- A$bundle
assert <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)

cases <- list(
  "a trap with only an invertebrate bycatch row is sorted_no_carabid" = function() {
    r <- trap(B, "P1", "S", "2016-07-15")
    assert(identical(status_of(B, "P1", "S", "2016-07-15"), "sorted_no_carabid"),
           "P1 S 2016 must be sorted_no_carabid")
    assert(r$bycatch_rows == 1L && r$carabid_rows == 0L && r$pooled_rows == 0L,
           "P1 S 2016 must hold one bycatch row of its own and no carabid row")
  },
  "a collected trap with no sorting row is none" = function() {
    r <- trap(B, "P1", "W", "2016-07-15")
    assert(identical(status_of(B, "P1", "W", "2016-07-15"), "none"), "P1 W 2016 must be none")
    assert(sum(unlist(r[c("carabid_rows", "bycatch_rows", "vertebrate_rows", "other_rows")])) == 0L,
           "P1 W 2016 must hold no sorting row")
  },
  "a trap with only vertebrate rows is vertebrate_only" = function() {
    assert(identical(status_of(B, "P2", "N", "2016-07-15"), "vertebrate_only"),
           "P2 N 2016 must be vertebrate_only")
  },
  "a pooled sorting row with no trapID matches by plot and date and is counted under that fallback" = function() {
    ev <- evidence(B)
    assert(!is.null(ev) && ev$matching[["plot_date"]] == 1L, "one sorting row must match by plot and date")
    for (t in c("N", "S", "W")) {
      r <- trap(B, "P3", t, "2016-07-15")
      assert(identical(status_of(B, "P3", t, "2016-07-15"), "sorted_no_carabid") && r$pooled_rows == 1L,
             sprintf("P3 %s 2016 must be sorted_no_carabid through the pooled row", t))
    }
    assert(ev$matching[["plot_trap_date"]] == 1L &&
             identical(status_of(B, "P1", "S", "2017-07-15"), "sorted_no_carabid"),
           "the 2017 bycatch row with no sampleID must join P1 S by plot, trap and date")
  },
  "a sorting row with no field row is reported" = function() {
    ev <- evidence(B)
    assert(!is.null(ev) && ev$matching[["no_field_row"]] == 1L && ev$matching[["field_not_collected"]] == 1L,
           "one row with no field row and one whose field row is not a collected sample")
    assert(sum(ev$matching) == nrow(sorting), "every sorting row must be counted under one join")
    assert(identical(sort(ev$unmatched$plotID), c("P1", "P9")), "both unmatched rows must be kept")
    assert(any(grepl("2 bet_sorting rows matched no collected trap: 1 with no field row, 1 whose field row is not a collected sample",
                     A$messages, fixed = TRUE)), "assembly must print the unmatched rows")
    source("scripts/sort_review.R", local = TRUE)
    lines <- sort_review_lines(sort_review_collect(list(TEST = ev)))
    assert(any(grepl("matched no collected trap: 1 with no field row, 1 whose field row is not a collected sample",
                     lines, fixed = TRUE)), "the review must count the unmatched rows")
    assert(any(grepl("first: TEST 2016-07-15 plot P9 trap X sample TEST_P9.X.20160715 (invert bycatch; no field row)",
                     lines, fixed = TRUE)), "the review must print the row with no field row")
  },
  "a sampleType spelling not in the lists is printed and counted as neither" = function() {
    ev <- evidence(B)
    st <- ev$sample_types
    assert(!is.null(st) && identical(st$class[st$sampleType == "insect bycatch"], "unlisted") &&
             st$rows[st$sampleType == "insect bycatch"] == 1L, "'insect bycatch' must be tallied as unlisted")
    r <- trap(B, "P2", "W", "2016-07-15")
    assert(identical(status_of(B, "P2", "W", "2016-07-15"), "none") && r$other_rows == 1L &&
             r$bycatch_rows == 0L && r$carabid_rows == 0L, "P2 W 2016 counts the row as neither")
    assert(any(grepl("'insect bycatch' 1 row", A$messages, fixed = TRUE)), "assembly must print the spelling")
    source("scripts/sort_review.R", local = TRUE)
    line <- sort_review_type_line(sort_review_collect(list(TEST = ev)))
    assert(grepl("not in the lists, counted as none of the three: insect bycatch 1$", line),
           "the review must mark the spelling as not in the lists")
  },
  "a site-year with field rows only (the DSNY 2013 shape) has trap_level_year FALSE and every trap none" = function() {
    t <- evidence(B)$traps
    t13 <- t[format(t$collectDate, "%Y") == "2013", , drop = FALSE]
    assert(nrow(t13) == 9L && all(t13$sort_status == "none") && !any(t13$trap_level_year),
           "2013: nine traps, all none, not a trap-level year")
    a <- B[B$record_type == "effort" & format(B$collectDate, "%Y") == "2013", , drop = FALSE]
    assert(nrow(a) == 3L && all(a$sort_status == "none") && identical(a$trap_level_year, rep(FALSE, 3)),
           "2013: each plot-bout anchor is none and not a trap-level year")
    assert(all(t$trap_level_year[format(t$collectDate, "%Y") %in% c("2016", "2017")]) &&
             !any(t$trap_level_year[format(t$collectDate, "%Y") == "2014"]),
           "2016 and 2017 hold bycatch rows and are trap-level years; 2014 is not")
  },
  "a carabid row with individualCount 0 is carabid and adds no beetle" = function() {
    assert(identical(status_of(B, "P2", "S", "2016-07-15"), "carabid"), "P2 S 2016 must be carabid")
    catch <- B[B$record_type == "catch", , drop = FALSE]
    assert(!any(catch$scientificName == "Harpalus pensylvanicus") && sum(catch$individualCount) == 17,
           "the zero-count row must add no catch row and no beetle (17 in all)")
  },
  "a download missing sampleCondition gives NA and one printed line, no error" = function() {
    raw <- RAW
    raw$bet_fielddata$sampleCondition <- NULL
    m <- tryCatch(assemble(raw), error = function(e) e)
    assert(!inherits(m, "error"), "assembly must not stop for a missing sampleCondition")
    t <- evidence(m$bundle)$traps
    assert(!is.null(t) && "sampleCondition" %in% names(t) && all(is.na(t$sampleCondition)),
           "sampleCondition must be kept as NA")
    hits <- grep("has no .* column", m$messages, value = TRUE)
    assert(identical(hits, "bet_fielddata has no sampleCondition column; it is kept as NA"),
           "exactly one printed line, naming sampleCondition")
    assert(identical(evidence(m$bundle)$missing_columns, c("sampleCondition", "sampleFate")),
           "the record lists the missing columns (sampleFate prints nothing)")
  },
  "nothing reads the columns for a number (step 4)" = function() {
    anchors <- B[B$record_type == "effort", , drop = FALSE]
    assert(all(c("sort_status", "trap_level_year") %in% names(B)) && !anyNA(anchors$sort_status) &&
             !anyNA(anchors$trap_level_year) && all(is.na(B$sort_status[B$record_type == "catch"])) &&
             beetle_bundle_schema(B) == 2L, "the columns must be present and filled on every effort anchor")
    plain <- B
    plain$sort_status <- NULL; plain$trap_level_year <- NULL
    attr(plain, "sort_evidence") <- NULL; attr(plain, "bundle_schema") <- NULL
    assert(beetle_bundle_schema(plain) == 1L, "a bundle without the record reads as schema 1")
    set.seed(20261209)
    scramble <- function(b) {
      b$sort_status <- sample(c(BEETLE_SORT_STATUSES, NA), nrow(b), replace = TRUE)
      b$trap_level_year <- sample(c(TRUE, FALSE, NA), nrow(b), replace = TRUE)
      ev <- attr(b, "sort_evidence")
      ev$traps$sort_status <- rev(ev$traps$sort_status)
      ev$traps$trap_level_year <- !ev$traps$trap_level_year
      attr(b, "sort_evidence") <- ev
      b
    }
    second <- function(b) { b$siteID <- "TST2"; b$plotID <- sub("^P", "Q", b$plotID); b }
    variants <- list(as_built = B, scrambled = scramble(B))
    # every pooled and yearly number the app and the Atlas feed show, from a bundle
    numbers <- function(b) {
      d <- clean_beetle(b)
      w <- filter_window(d, "2014-01-01", "2016-12-31")
      both <- dplyr::bind_rows(d, clean_beetle(second(b)))
      set.seed(1)
      list(index = site_index_row(d, "TEST"), site_years = beetle_site_years(d),
           plot_bouts = beetle_plot_bouts(d), rate_bouts = beetle_rate_plot_bouts(d),
           trapnights = effort_trapnights(d), rate_trapnights = rate_trapnights(d),
           kept = kept_plot_ratio(d), community = community_table(d), qa = taxon_qa(d),
           seasonality = seasonality(d), by_species = seasonality(d, by_species = TRUE),
           occupancy = occupancy_table(d, min_samples = 1), accumulation = accumulation_by_bout(d),
           phenology = phenology_matrix(d), rank = rank_abundance(d), trend = annual_trend(d),
           qc = beetle_qc_report(d),
           window = list(site_years = beetle_site_years(w), community = community_table(w),
                         seasonality = seasonality(w), occupancy = occupancy_table(w, min_samples = 1),
                         rate_trapnights = rate_trapnights(w)),
           matrix = community_matrix(both, min_total = 1), ordination = bray_ordination(both, 1, 2),
           indicators = indicator_species(both, min_total = 1), species_sites = species_site_table(both))
    }
    want <- numbers(plain)
    for (v in names(variants))
      assert(identical(numbers(variants[[v]]), want),
             sprintf("the %s bundle must give every number of the bundle without the columns", v))
    # The Atlas feed, from bundle files read back through load_site_bundle()
    # (global.R, sourced by the builder; it reads SITE_DIR in the global
    # environment, the way scripts/test_annual_signals.R points it).
    Sys.setenv(GBT_ANNUAL_SIGNALS_DRY = "1", GBT_LIVE = "0")
    suppressMessages(suppressWarnings(source("scripts/build_annual_signals.R")))
    feed <- function(b) {
      dir <- file.path(tempfile("gbt-sort-"), "sites"); dir.create(dir, recursive = TRUE)
      saveRDS(b, file.path(dir, "TEST.rds"), version = 2, compress = "xz")
      saveRDS(second(b), file.path(dir, "TST2.rds"), version = 2, compress = "xz")
      old <- get("SITE_DIR", envir = globalenv())
      on.exit(assign("SITE_DIR", old, envir = globalenv()))
      assign("SITE_DIR", dir, envir = globalenv())
      build_annual_signals(c("TEST", "TST2"))
    }
    want_feed <- feed(plain)
    assert(nrow(want_feed) > 0L, "the feed fixture must give rows")
    for (v in names(variants))
      assert(identical(feed(variants[[v]]), want_feed),
             sprintf("the %s bundle must give the same Atlas feed", v))
  }
)

# The review table and the run summary on the same bundle (not one of the ten,
# but the refresh prints them).
cases[["the review counts traps per site-year and keeps three lines for the summary"]] <- function() {
  source("scripts/sort_review.R", local = TRUE)
  rv <- sort_review_collect(list(TEST = evidence(B), GONE = NULL), c("TEST", "GONE"))
  sy <- rv$site_years
  r <- sy[sy$year == 2016, , drop = FALSE]
  assert(identical(rv$without, "GONE") && nrow(sy) == 4L && r$collected_traps == 9L && r$carabid == 2L &&
           r$sorted_no_carabid == 4L && r$vertebrate_only == 1L && r$none == 2L && isTRUE(r$trap_level_year),
         "TEST 2016: 9 traps, 2 carabid, 4 sorted_no_carabid, 1 vertebrate_only, 2 none, trap-level")
  csv <- tempfile(fileext = ".csv")
  sort_review_write_csv(rv, csv)
  back <- utils::read.csv(csv, stringsAsFactors = FALSE)
  assert(identical(names(back), c("siteID", "year", "collected_traps", "carabid", "sorted_no_carabid",
                                  "vertebrate_only", "none", "trap_level_year")) && nrow(back) == 4L,
         "the CSV holds one row per site-year with the four counts and the flag")
  lines <- sort_review_lines(rv)
  assert(any(lines == "  site-years with no carabid and no sorted_no_carabid trap: 1 (TEST 2013)"),
         "TEST 2013 has no carabid and no sorted_no_carabid trap")
  assert(any(lines == "  trap-level site-years with more than 10% of collected traps none: 2 (TEST 2016 22.2%, TEST 2017 55.6%)"),
         "TEST 2016 has 2 of 9 traps none and 2017 has 5 of 9")
  assert(any(lines == "  sampleCondition other than OK: Sample incomplete 1"), "one sample incomplete")
  assert(any(lines == "  DSNY 2013: not in these bundles"), "a named site-year not in the bundle says so")
  s <- sort_review_summary(rv)
  assert(length(s) == 4L && startsWith(s[1], "### ") && grepl(SORT_REVIEW_CSV_NAME, s[1], fixed = TRUE) &&
           startsWith(s[2], "- sampleType rows: ") && startsWith(s[3], "- sorting rows matched") &&
           startsWith(s[4], "- DSNY 2013: not in these bundles | OSBS 2013"),
         "the summary is a heading naming the CSV, then the sampleType, join and named site-year lines")
  s0 <- sort_review_summary(sort_review_collect(list(GONE = NULL), "GONE"))
  assert(length(s0) == 2L && startsWith(s0[2], "- none of the 1 site files carries it"),
         "with no record at all the summary says so")
}

failed <- character(0)
for (nm in names(cases)) {
  res <- tryCatch({ cases[[nm]](); NULL }, error = function(e) conditionMessage(e))
  if (is.null(res)) cat(sprintf("ok    %s\n", nm)) else {
    cat(sprintf("FAIL  %s: %s\n", nm, res))
    failed <- c(failed, nm)
  }
}
if (length(failed)) stop(sprintf("%d of %d sort-record cases failed", length(failed), length(cases)), call. = FALSE)
cat(sprintf("OK: the sort record of each collected trap passed %d cases; no number reads it.\n", length(cases)))
