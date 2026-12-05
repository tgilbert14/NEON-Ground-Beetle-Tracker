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
#   value (num)    the rate or index, rounded to 6 decimals so every platform
#                  writes the same bytes; filled on thin rows where it can be
#                  computed, NA only where it cannot (no trap-nights left, or
#                  under 50 individuals)
#   unit (chr)     one string per signal
#   effort (num)   trap-nights behind the value (long deployments left out); the
#                  same catch feeds both signals
#   effort_unit    "trap-nights"
#   thin (lgl)     under half the site's median trap-nights, or long deployments
#                  gave more than half the year's trap-nights (no comparable
#                  rate in the app)
#   note (chr)     why a row is thin or NA, and any long deployments left out;
#                  "" when there is nothing to say
#
# Attributes: contract, product, release, data_through, thin_rule, signals. No
# build date or time anywhere, so the same bundles always give an identical()
# object; ci/test.sh rebuilds it and fails on any difference.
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
  "A site-year is thin when its trap-nights, after leaving out plot-bouts whose traps stayed open",
  "more than 21 days, are under half the site's median year, or when such long plot-bouts gave",
  "more than half of its trap-nights.")

build_annual_signals <- function(sites = available_sites()) {
  rows <- list()
  for (s in sites) {
    d <- load_site_bundle(s)
    if (is.null(d) || !nrow(d)) next
    if (!identical(attr(d, "source") %||% "neon", "neon")) next   # demo bundles never reach the Atlas
    sy <- beetle_site_years(d)
    if (is.null(sy) || !nrow(sy)) next
    sp <- species_only(beetle_effort_eligible_catches(d))
    sp_year <- if (!is.null(sp) && nrow(sp))
      as.integer(format(as.Date(substr(as.character(sp$collectDate), 1, 10)), "%Y")) else integer(0)
    for (i in seq_len(nrow(sy))) {
      y <- as.integer(sy$year[i])
      tn <- as.numeric(sy$trapnights[i])
      thin <- isTRUE(sy$thin[i])
      notes <- character(0)
      if (thin && !is.na(sy$reason[i])) notes <- c(notes, sy$reason[i])
      nl <- as.integer(sy$long_bouts[i])
      if (nl > 0)
        notes <- c(notes, if (isTRUE(sy$unavailable[i]))
          sprintf("%d such plot-bout%s left out", nl, if (nl == 1) "" else "s")
        else sprintf("%d plot-bout%s with traps open more than %d days left out",
                     nl, if (nl == 1) "" else "s", LONG_DEPLOYMENT_DAYS))
      act <- if (is.finite(tn) && tn > 0) 100 * sy$individuals[i] / tn else NA_real_
      act_note <- notes
      if (!is.finite(act)) act_note <- c(act_note, "no trap-nights left to rate")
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
      rows[[length(rows) + 1L]] <- data.frame(
        site = s, year = y,
        signal = names(ANNUAL_SIGNALS_UNITS),
        value = round(c(act, rich), 6),
        unit = unname(ANNUAL_SIGNALS_UNITS),
        effort = if (is.finite(tn)) tn else 0,
        effort_unit = "trap-nights",
        thin = thin,
        note = c(join(act_note), join(rich_note)),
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
  cat(sprintf("annual signals written to %s: %d rows · %d sites · %d site-years (%d thin) · %.3f MB\n",
              path, nrow(sig), length(unique(sig$site)), sum(sig$signal == "beetle_activity"),
              thin_n, file.size(path) / 1e6))
}
