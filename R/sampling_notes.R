# ===========================================================================
# sampling_notes.R: the one source of truth for how each site was sampled.
#
# SAMPLING_NOTES holds one row per dated note:
#   site          a NEON site code, or "all"
#   start, end    dates; `end` is NA for a change that persists
#   kind          design (a new normal), gap (a year with few or no comparable
#                 visits), site (a fact about one site), method (how the app
#                 handles the data)
#   label         at most 40 characters, drawn on the trend chart
#   text          one sentence, at most 30 words
#   source_label, source_url
# The trend marks, the "How this site was sampled" view, the PDF report and the
# data zip (sampling_notes.csv) all read this table. Every row is documented by
# NEON (its DP1.10022.001 change log) or measured in the bundle; the measured
# rows are generated from the precomputed site-year table, so they follow the
# data at every refresh.
# ===========================================================================

SAMPLING_NOTES_PRODUCT_URL <- "https://data.neonscience.org/data-products/DP1.10022.001"

.note_row <- function(site, start, end, kind, label, text, source_label, source_url) {
  data.frame(site = site, start = as.Date(start), end = as.Date(end), kind = kind,
             label = label, text = text, source_label = source_label,
             source_url = source_url, stringsAsFactors = FALSE)
}

# Documented by NEON (DP1.10022.001 change log; the issue date is in the source).
SAMPLING_NOTES_DOCUMENTED <- rbind(
  .note_row("all", "2018-01-01", NA, "design", "3 traps per plot from 2018",
    "From 2018 NEON set 3 pitfall traps per plot instead of 4, for budget reasons; the rate per 100 trap-nights allows for the fewer traps.",
    "NEON DP1.10022.001 change log, January 2018", SAMPLING_NOTES_PRODUCT_URL),
  .note_row("all", "2020-03-23", "2021-12-31", "gap", "2020: COVID, few visits",
    "COVID-19 safety rules cut or cancelled NEON field sampling from March 2020 to December 2021; most sites ran about 5 bouts in 2020, against 13 in 2019.",
    "NEON DP1.10022.001 change log, January 2021; bout counts measured in the bundle", SAMPLING_NOTES_PRODUCT_URL),
  .note_row("TOOL", "2020-03-23", "2022-12-31", "gap", "Toolik quarantine, fewer visits",
    "A COVID-19 quarantine at Toolik Field Station kept NEON from completing all planned sampling in the 2020, 2021 and 2022 field seasons.",
    "NEON DP1.10022.001 change log, September 2022", SAMPLING_NOTES_PRODUCT_URL),
  .note_row("YELL", "2022-06-12", "2022-10-31", "gap", "2022: flood, few visits",
    "A flood closed the roads into Yellowstone in June 2022, and NEON halted collection there until the end of October 2022.",
    "NEON data notice on the 2022 Yellowstone flood",
    "https://www.neonscience.org/impact/observatory-blog/data-impacts-neons-yellowstone-sites-yell-blde-due-catastrophic-flooding-0"),
  .note_row("all", "2023-01-01", NA, "design", "6 plots per site from 2023",
    "From 2023 NEON samples 6 plots per site in each bout instead of 10, for resource reasons; the plots kept can move the rate, so 2023 is not directly comparable.",
    "NEON DP1.10022.001 change log, November 2023", SAMPLING_NOTES_PRODUCT_URL)
)

# Rows measured in the bundle, from the precomputed site-year table (global.R,
# NATIONAL_INDEX$site_years) and the site index (kept_ratio, kept_plots).
#  * every site-year with a long deployment: a gap when long deployments leave
#    the year with no rate, a method note when only some plot-bouts were left
#    out. The wording is the effort audit's (December 2026); the cause is named
#    only where NEON documents a disruption that year (COVID-19 in 2020, the
#    Yellowstone flood in 2022), and no 2020 long deployment was collected
#    before March 23, 2020.
#  * every site-year with no carabid record in any plot-bout (NO_RECORD_REASON,
#    R/helpers.R): a gap, unless long deployments already took its rate
#  * the 2023 kept-plot ratio, where it falls outside KEPT_RATIO_BAND
measured_sampling_notes <- function(site_years, site_index = NULL,
                                    release = "NEON bundle", release_url = SAMPLING_NOTES_PRODUCT_URL) {
  rows <- list()
  src <- sprintf("Measured in the %s bundle", release)
  # Why a year has no rate: "long" or "no_record" (a table from before the
  # no-record rule has only the long-deployment kind).
  why <- if (is.null(site_years)) character(0) else if ("unavailable_why" %in% names(site_years))
    site_years$unavailable_why else ifelse(site_years$unavailable %in% TRUE, "long", NA_character_)
  if (!is.null(site_years) && nrow(site_years) && "long_bouts" %in% names(site_years)) {
    ly <- site_years[site_years$long_bouts > 0, , drop = FALSE]
    ly_why <- why[site_years$long_bouts > 0]
    for (i in seq_len(nrow(ly))) {
      s <- ly$siteID[i]; y <- ly$year[i]
      cause <- if (y == 2020L) " (COVID-19)"
               else if (identical(s, "YELL") && y == 2022L) " (the Yellowstone flood)" else ""
      if (identical(ly_why[i], "long")) {
        rows[[length(rows) + 1L]] <- .note_row(s, sprintf("%d-01-01", y), sprintf("%d-12-31", y), "gap",
          sprintf("%d: long deployments, no rate", y),
          sprintf("Most trap-nights in %d (%.0f%%) came from traps open more than 3 weeks%s; catch from those traps is not comparable, so %d has no rate.",
                  y, 100 * ly$long_share[i], cause, y),
          src, release_url)
      } else {
        n <- ly$long_bouts[i]
        rows[[length(rows) + 1L]] <- .note_row(s, sprintf("%d-01-01", y), sprintf("%d-12-31", y), "method",
          sprintf("%d: %d long deployment%s left out", y, n, if (n == 1) "" else "s"),
          sprintf("Some traps in %d stayed open more than 3 weeks%s; catch from those traps is not comparable, so it is left out of the rate.",
                  y, cause),
          src, release_url)
      }
    }
  }
  if (!is.null(site_years) && nrow(site_years)) {
    ny <- site_years[why %in% "no_record", , drop = FALSE]
    for (i in seq_len(nrow(ny))) {
      y <- ny$year[i]
      rows[[length(rows) + 1L]] <- .note_row(ny$siteID[i], sprintf("%d-01-01", y), sprintf("%d-12-31", y), "gap",
        sprintf("%d: no beetle record, no rate", y),
        sprintf("No trap has a ground beetle record in %d, and the data cannot tell traps that caught none from samples never sorted, so %d has no rate.",
                y, y),
        src, release_url)
    }
  }
  if (!is.null(site_index) && nrow(site_index) && "kept_ratio" %in% names(site_index)) {
    kr <- site_index[is.finite(site_index$kept_ratio) &
                       (site_index$kept_ratio < KEPT_RATIO_BAND[1] | site_index$kept_ratio > KEPT_RATIO_BAND[2]), , drop = FALSE]
    for (i in seq_len(nrow(kr))) {
      r <- kr$kept_ratio[i]
      np <- if ("kept_plots" %in% names(kr) && is.finite(kr$kept_plots[i])) sprintf("%d ", as.integer(kr$kept_plots[i])) else ""
      rows[[length(rows) + 1L]] <- .note_row(kr$site[i], "2023-01-01", NA, "site",
        sprintf("2023 plots: %.2fx the old rate", r),
        sprintf("The %splots NEON kept at %s in 2023 caught %.2f times the rate of all plots in 2017 to 2022, so 2023 reads %s for that reason alone.",
                np, kr$site[i], r, if (r < 1) "low" else "high"),
        src, release_url)
    }
  }
  if (!length(rows)) return(SAMPLING_NOTES_DOCUMENTED[0, , drop = FALSE])
  do.call(rbind, rows)
}

build_sampling_notes <- function(site_years = NULL, site_index = NULL, release = "NEON bundle",
                                 release_url = SAMPLING_NOTES_PRODUCT_URL) {
  out <- rbind(SAMPLING_NOTES_DOCUMENTED,
               measured_sampling_notes(site_years, site_index, release, release_url))
  kind_order <- match(out$kind, c("design", "gap", "site", "method"))
  out <- out[order(out$start, kind_order, out$site), , drop = FALSE]
  rownames(out) <- NULL
  out
}

SAMPLING_NOTES <- build_sampling_notes(
  site_years = if (exists("NATIONAL_INDEX")) NATIONAL_INDEX$site_years else NULL,
  site_index = if (exists("SITE_INDEX")) SITE_INDEX else NULL,
  release = if (exists("release_tag") && !is.na(release_tag())) release_tag() else "NEON bundle",
  release_url = if (exists("release_doi") && !is.na(release_doi())) release_doi() else SAMPLING_NOTES_PRODUCT_URL)

# This site's notes (its own rows plus the network-wide ones), oldest first.
# With `years` (the site's sampled years), a design change shows only when the
# site was sampled on both sides of it, and a dated note only inside the years.
sampling_notes_for <- function(site, notes = SAMPLING_NOTES, years = NULL) {
  if (is.null(notes) || !nrow(notes)) return(notes)
  out <- notes[notes$site %in% c("all", site %||% ""), , drop = FALSE]
  years <- years[is.finite(years)]
  if (length(years) && nrow(out)) {
    yr <- as.integer(format(out$start, "%Y"))
    keep <- ifelse(out$kind == "design", yr > min(years) & yr <= max(years),
                   yr >= min(years) & yr <= max(years))
    out <- out[keep, , drop = FALSE]
  }
  out
}

.is_documented <- function(n) !startsWith(n$source_label, "Measured")

# The trend chart's marks for one site and the plotted years:
#   $lines  one row per design change inside the years: x, label, hover
#   $bands  one row per year with a gap or no rate: year, label, hover
# A gap is banded on the calendar year it began; its sentence gives the full
# documented span. Several notes on one year share one band: the label comes
# from the site's own note when there is one, and the hover joins every note.
# `gap_years` (the years the chart cannot draw as comparable: not sampled,
# thin or no rate) limits the network-wide gaps to years where this site's
# data show one, so a site that sampled 2020 normally gets no COVID band; a
# gap documented for the site itself is always drawn.
sampling_marks <- function(site, years, notes = SAMPLING_NOTES, gap_years = NULL) {
  empty <- list(lines = data.frame(x = numeric(0), label = character(0), hover = character(0)),
                bands = data.frame(year = integer(0), label = character(0), hover = character(0)))
  years <- years[is.finite(years)]
  if (!length(years)) return(empty)
  n <- sampling_notes_for(site, notes)
  if (is.null(n) || !nrow(n)) return(empty)
  yr <- as.integer(format(n$start, "%Y"))
  lo <- min(years); hi <- max(years)
  site_extra <- n[n$kind == "site", , drop = FALSE]
  d <- n[n$kind == "design" & yr > lo & yr <= hi, , drop = FALSE]
  lines <- if (nrow(d)) {
    dy <- as.integer(format(d$start, "%Y"))
    data.frame(x = dy - 0.5, label = d$label,
               hover = vapply(seq_len(nrow(d)), function(i) {
                 extra <- site_extra$text[as.integer(format(site_extra$start, "%Y")) == dy[i]]
                 paste(c(d$text[i], extra), collapse = " ")
               }, character(1)),
               stringsAsFactors = FALSE)
  } else empty$lines
  g <- n[n$kind == "gap" & yr >= lo & yr <= hi, , drop = FALSE]
  if (!is.null(gap_years) && nrow(g))
    g <- g[g$site != "all" | as.integer(format(g$start, "%Y")) %in% gap_years, , drop = FALSE]
  bands <- if (nrow(g)) {
    gy <- as.integer(format(g$start, "%Y"))
    do.call(rbind, lapply(sort(unique(gy)), function(y) {
      gi <- g[gy == y, , drop = FALSE]
      gi <- gi[order(!.is_documented(gi)), , drop = FALSE]     # NEON's notes first
      own <- gi[gi$site != "all", , drop = FALSE]
      data.frame(year = y, label = if (nrow(own)) own$label[1] else gi$label[1],
                 hover = paste(gi$text, collapse = " "), stringsAsFactors = FALSE)
    }))
  } else empty$bands
  list(lines = lines, bands = bands)
}

# When a note applies, in words: "2018", "2020", "2020 to 2022", or with exact
# days "March 2020 to December 2021". A span of whole calendar years prints as
# years; month names come from month.name, so the locale cannot change them.
note_when <- function(start, end) {
  start <- as.Date(start); end <- as.Date(end)
  vapply(seq_along(start), function(i) {
    s <- start[i]; e <- end[i]
    if (is.na(s)) return("")
    whole <- format(s, "%m-%d") == "01-01" && (is.na(e) || format(e, "%m-%d") == "12-31")
    if (whole) {
      ys <- format(s, "%Y")
      return(if (is.na(e) || format(e, "%Y") == ys) ys else paste(ys, "to", format(e, "%Y")))
    }
    fmt <- function(x) paste(month.name[as.integer(format(x, "%m"))], format(x, "%Y"))
    if (is.na(e)) fmt(s) else paste(fmt(s), "to", fmt(e))
  }, character(1))
}

# The site's effort in each year from its first to its last sampled year, from
# beetle_site_years() (a year with no plot-bout in the bundle says so). One
# table feeds the "How this site was sampled" view, the PDF report and
# effort_by_year.csv in the data zip. The rate is blank where the year has none.
# With `ps` (beetle_partial_season() for the same site, as the data zip passes
# it) the table also gives each year's partial season: partial_season,
# core_months_missed ("Jun, Jul") and season_share_missed (0 to 1), all NA where
# the year was not sampled or has no rate. The seasonal climate card and the
# Atlas feed leave out a year whose status is not ok or whose
# season_share_missed is at least THIN_EFFORT_SHARE.
effort_by_year <- function(sy, site = NULL, ps = NULL) {
  if (is.null(sy) || !nrow(sy)) return(NULL)
  yrs <- seq(min(sy$year), max(sy$year))
  i <- match(yrs, sy$year)
  status <- ifelse(is.na(i), "not sampled",
            ifelse(sy$unavailable[i] %in% TRUE, "no rate",
            ifelse(sy$thin[i] %in% TRUE, "thin", "ok")))
  cpn <- sy$cpn[i]
  cpn[status %in% c("no rate", "not sampled")] <- NA_real_
  reason <- sy$reason[i]
  reason[is.na(i)] <- "No sampled plot-bout in the bundle"
  reason[is.na(reason)] <- ""
  out <- data.frame(
    siteID = site %||% (if ("siteID" %in% names(sy)) sy$siteID[1] else NA_character_),
    year = yrs,
    plots_per_bout = sy$plots[i],
    traps_per_plot = sy$traps_per_plot[i],
    bouts = sy$bouts[i],
    plot_bouts = sy$plot_bouts[i],
    long_deployments = sy$long_bouts[i],
    trapnights_all = sy$trapnights_all[i],
    trapnights_used = sy$trapnights[i],
    individuals_used = sy$individuals[i],
    cpn_per_100_trapnights = round(cpn, 3),
    status = status,
    reason = reason,
    stringsAsFactors = FALSE)
  if (is.null(ps)) return(out)
  k <- match(yrs, ps$year)
  out$partial_season <- ps$partial[k]
  out$core_months_missed <- ps$months_missed[k]
  out$season_share_missed <- round(ps$season_share_missed[k], 3)
  out
}

# The five display columns (the modal and the PDF): Year, Plots x traps, Bouts,
# Trap-nights used, Status. `times` is the multiplication sign to print.
effort_table_display <- function(eb, times = "×") {
  if (is.null(eb) || !nrow(eb)) return(NULL)
  num <- function(x) ifelse(is.na(x), "", formatC(round(x), format = "d", big.mark = ","))
  pt <- ifelse(is.na(eb$plots_per_bout), "",
        ifelse(is.na(eb$traps_per_plot), paste(eb$plots_per_bout, "plots"),
               paste(eb$plots_per_bout, times, eb$traps_per_plot)))
  tn <- ifelse(is.na(eb$trapnights_used), "",
        ifelse(eb$trapnights_all > eb$trapnights_used,
               paste(num(eb$trapnights_used), "of", num(eb$trapnights_all)), num(eb$trapnights_used)))
  long <- ifelse(eb$long_deployments %in% 0 | is.na(eb$long_deployments), "",
                 sprintf("%d long left out", as.integer(eb$long_deployments)))
  st <- ifelse(eb$status == "ok", long,
        ifelse(eb$status == "thin" & nzchar(long), paste0("thin; ", long), eb$status))
  data.frame(Year = eb$year, `Plots x traps` = pt, Bouts = num(eb$bouts),
             `Trap-nights used` = tn, Status = st, check.names = FALSE, stringsAsFactors = FALSE)
}

EFFORT_TABLE_LEGEND <- paste(
  "Plots x traps is the usual bout. Trap-nights used leave out traps open more than 3 weeks.",
  "Thin years (under half this site's median) and years with no rate are left out of the trend.")
