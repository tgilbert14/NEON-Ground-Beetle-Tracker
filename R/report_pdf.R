# ===========================================================================
# report_pdf.R — deploy-safe server-side PDF site report (Ground Beetle Tracker).
#
# A TRUE vector PDF from base grDevices + grid + ggplot2 (already deps), streamed
# by a Shiny downloadHandler. NO LaTeX, NO headless Chrome, NO extra packages.
# Composer primitives ported from the Small Mammal Tracker; content is beetle
# count-data (community / diversity / seasonality / trends) — no mark-recapture.
# Verify without Shiny:
#   Rscript -e 'source("global.R"); source("R/report_pdf.R");
#     d <- clean_beetle(readRDS("data/sites/GRSM.rds"));
#     render_beetle_report("test.pdf", d, "GRSM · Great Smoky Mountains", FALSE)'
# ===========================================================================
suppressPackageStartupMessages(library(grid))

PDF_DEV <- if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf else grDevices::pdf

# PG is DECOUPLED from DDL on purpose: the PDF prints on WHITE paper, so it must
# stay the LIGHT house palette. DDL is now the desert-NIGHT system (light text on
# dark navy) — reading those hexes here would print invisible white-on-white.
PG <- list(w = 8.5, h = 11, margin = 0.75, lineH = 0.165,
           navy = "#0C234B", forest = "#13632b", green = "#1a7f37", gold = "#c9a300",
           cardinal = "#AB0520", sky = "#2f7fb5", ink = "#1c2733", muted = "#6b7a89",
           line = "#dbe2ec", tint = "#eef5ef", zebra = "#f4f8f4")
PG$cw <- PG$w - 2 * PG$margin
PG$ch <- PG$h - 2 * PG$margin

ascii <- function(x) {
  x <- gsub("—|–", "-", x); x <- gsub("·", " | ", x); x <- gsub("≈", "~", x)
  x <- gsub("±", "+/-", x); x <- gsub("≥", ">=", x); x <- gsub("≤", "<=", x)
  x <- gsub("→", "to", x); x <- gsub("×", "x", x)
  enc2utf8(iconv(x, "UTF-8", "latin1", sub = ""))
}
gy <- function(yTop) unit(1, "npc") - unit(yTop, "in")

wrap_to_width <- function(txt, fontsize, width_in, fontface = 1) {
  gp <- gpar(fontsize = fontsize, fontface = fontface)
  words <- strsplit(txt, " ")[[1]]; lines <- character(0); cur <- ""
  for (w in words) {
    test <- if (nzchar(cur)) paste(cur, w) else w
    wpx <- convertWidth(grobWidth(textGrob(test, gp = gp)), "in", valueOnly = TRUE)
    if (wpx > width_in && nzchar(cur)) { lines <- c(lines, cur); cur <- w } else cur <- test
  }
  c(lines, cur)
}
draw_para <- function(txt, yTop, fontsize = 10, col = PG$ink, fontface = 1, gapAfter = 0.10) {
  for (ln in wrap_to_width(ascii(txt), fontsize, PG$cw, fontface)) {
    grid.text(ln, x = unit(0, "npc"), y = gy(yTop), just = c("left", "top"),
              gp = gpar(fontsize = fontsize, col = col, fontface = fontface))
    yTop <- yTop + PG$lineH
  }
  yTop + gapAfter
}
draw_h4 <- function(txt, yTop) {
  grid.text(ascii(txt), x = unit(0, "npc"), y = gy(yTop), just = c("left", "top"),
            gp = gpar(fontsize = 11, fontface = "bold", col = PG$forest))
  yTop + 0.24
}
draw_stat_grid <- function(cells, yTop, ncol, cellH = 0.5, gap = 0.10) {
  n <- length(cells); cwn <- 1 / ncol
  for (i in seq_len(n)) {
    r <- (i - 1) %/% ncol; cc <- (i - 1) %% ncol
    x0 <- cc * cwn; yc <- yTop + r * (cellH + gap)
    grid.rect(x = unit(x0, "npc") + unit(2, "pt"), y = gy(yc),
              width = unit(cwn, "npc") - unit(4, "pt"), height = unit(cellH, "in"),
              just = c("left", "top"), gp = gpar(fill = PG$tint, col = NA))
    grid.rect(x = unit(x0, "npc") + unit(2, "pt"), y = gy(yc),
              width = unit(3, "pt"), height = unit(cellH, "in"),
              just = c("left", "top"), gp = gpar(fill = PG$forest, col = NA))
    grid.text(ascii(cells[[i]][1]), x = unit(x0, "npc") + unit(11, "pt"), y = gy(yc + 0.12),
              just = c("left", "top"), gp = gpar(fontsize = 17, fontface = "bold", col = PG$forest))
    grid.text(ascii(cells[[i]][2]), x = unit(x0, "npc") + unit(11, "pt"), y = gy(yc + 0.40),
              just = c("left", "top"), gp = gpar(fontsize = 8.5, col = PG$muted))
  }
  yTop + ceiling(n / ncol) * (cellH + gap) + 0.04
}
draw_table <- function(cols, rows, colx, yTop, faces = rep(1, length(cols)),
                       fs = 9, rowH = 0.205, repeat_header) {
  draw_header <- function(yT) {
    for (j in seq_along(cols))
      grid.text(ascii(cols[j]), x = unit(colx[j], "npc"), y = gy(yT), just = c("left", "top"),
                gp = gpar(fontface = "bold", fontsize = fs, col = PG$forest))
    grid.lines(x = unit(c(0, 1), "npc"), y = gy(yT + 0.17), gp = gpar(col = PG$line, lwd = 1))
    yT + 0.26
  }
  yTop <- draw_header(yTop)
  for (i in seq_along(rows)) {
    if (yTop + rowH > PG$ch - 0.45) yTop <- draw_header(repeat_header())
    if (i %% 2 == 0)
      grid.rect(x = unit(0, "npc"), y = gy(yTop), width = unit(1, "npc"), height = unit(rowH, "in"),
                just = c("left", "top"), gp = gpar(fill = PG$zebra, col = NA))
    r <- rows[[i]]
    for (j in seq_along(r))
      grid.text(ascii(r[j]), x = unit(colx[j], "npc"), y = gy(yTop + 0.02), just = c("left", "top"),
                gp = gpar(fontsize = fs, fontface = faces[j]))
    yTop <- yTop + rowH
  }
  yTop + 0.12
}

theme_report <- function(base = 9) {
  ggplot2::theme_minimal(base_size = base) + ggplot2::theme(
    plot.title    = ggplot2::element_text(face = "bold", colour = PG$forest, size = base + 2),
    plot.subtitle = ggplot2::element_text(colour = PG$muted, size = base - 1),
    plot.caption  = ggplot2::element_text(colour = PG$muted, size = base - 2, hjust = 0),
    plot.title.position = "plot", plot.caption.position = "plot",
    axis.title = ggplot2::element_text(colour = PG$ink, size = base - 1),
    axis.text  = ggplot2::element_text(colour = PG$ink),
    panel.grid.minor = ggplot2::element_blank(),
    panel.grid.major = ggplot2::element_line(colour = PG$line, linewidth = 0.3),
    legend.position = "none")
}
note_gg <- function(msg = "Not enough data for this window") {
  ggplot2::ggplot() + ggplot2::annotate("text", 0, 0, label = msg, colour = PG$muted, size = 4) +
    ggplot2::theme_void()
}
scope_cap <- function(d) {
  tn <- tryCatch(effort_trapnights(d), error = function(e) NA_real_)
  tr <- tryCatch(rate_trapnights(d), error = function(e) NA_real_)
  dr <- range(d$date, na.rm = TRUE)
  # The rates use the trap-nights left after long deployments and any year with
  # no beetle record (rate_trapnights()); say so when the two totals differ, so a
  # reader dividing by the caption gets the bar.
  used <- if (is.finite(tn) && is.finite(tr) && tr < tn)
    sprintf(" (%s in the rates)", format(round(tr), big.mark = ",")) else ""
  ascii(sprintf("NEON ground-beetle pitfall trapping  |  %s to %s  |  %s trap-nights%s",
                format(dr[1], "%b %Y"), format(dr[2], "%b %Y"),
                if (is.finite(tn)) format(round(tn), big.mark = ",") else "?", used))
}

# Community composition bar (species-level, by catch per 100 trap-nights).
chart_community <- function(d) {
  ct <- tryCatch(community_table(d), error = function(e) NULL)
  if (is.null(ct)) return(note_gg())
  ct <- utils::head(ct[ct$species_level %in% TRUE, , drop = FALSE], 12)
  if (!nrow(ct)) return(note_gg("No species-level identifications"))
  ct$sci <- factor(ct$scientificName, levels = rev(ct$scientificName))
  ggplot2::ggplot(ct, ggplot2::aes(.data$cpn, .data$sci)) +
    ggplot2::geom_col(fill = PG$green, width = 0.72) +
    ggplot2::geom_text(ggplot2::aes(label = format(.data$individuals, big.mark = ",")),
      hjust = -0.12, size = 3, colour = PG$muted) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.18))) +
    ggplot2::labs(title = "Carabid community, most abundant first",
      subtitle = "Bar = catch per 100 trap-nights; label = individuals",
      x = "catch per 100 trap-nights", y = NULL, caption = scope_cap(d)) +
    theme_report() + ggplot2::theme(panel.grid.major.y = ggplot2::element_blank(),
      axis.text.y = ggplot2::element_text(face = "italic", colour = PG$ink))
}
# Monthly activity-density curve. The composer draws it from 1.6 to 2.9 in high;
# at 1.6 in the panel is about 0.75 in, so the y-axis title is the short unit
# the species table uses ("/100 TN") and the subtitle spells it out.
chart_season <- function(d) {
  s <- tryCatch(seasonality(d, by_species = FALSE), error = function(e) NULL)
  if (is.null(s) || !nrow(s)) return(note_gg())
  s$month <- factor(month.abb[s$mon], levels = month.abb)
  ggplot2::ggplot(s, ggplot2::aes(.data$month, .data$cpn, group = 1)) +
    ggplot2::geom_area(fill = "#cfe6d6", colour = NA) +
    ggplot2::geom_line(colour = PG$forest, linewidth = 0.9) +
    ggplot2::geom_point(colour = PG$forest, size = 1.6) +
    ggplot2::expand_limits(y = 0) +
    ggplot2::labs(title = "Seasonal activity-density", subtitle = "Mean catch per 100 trap-nights by month",
      x = NULL, y = "/100 TN", caption = scope_cap(d)) +
    theme_report()
}

FOOT <- paste(
  if (exists("release_tag") && !is.na(release_tag()))
    sprintf("Data: NEON Ground Beetles sampled from pitfall traps (DP1.10022.001), %s%s; released data only.",
            release_tag(), if (!is.na(release_doi())) paste0(", ", release_doi()) else "")
  else "Data: NEON Ground Beetles sampled from pitfall traps (DP1.10022.001).",
  "Generated by the NEON Ground Beetle Tracker - Desert Data Labs.",
  "Unofficial educational summary; not affiliated with NEON, Battelle, or NSF.")
new_page <- function(page_i, title, footer_full = FALSE) {
  grid.newpage()
  pushViewport(viewport(width = unit(PG$cw, "in"), height = unit(PG$ch, "in"), name = "content"))
  if (page_i > 1) {
    hl <- ascii(title); if (nchar(hl) > 50) hl <- paste0(substr(hl, 1, 49), "…")
    grid.text(hl, x = unit(0, "npc"), y = gy(0), just = c("left", "top"),
              gp = gpar(fontsize = 10, fontface = "bold", col = PG$forest))
    grid.text("NEON Ground Beetle Report", x = unit(1, "npc"), y = gy(0),
              just = c("right", "top"), gp = gpar(fontsize = 8.5, col = PG$muted))
    grid.lines(x = unit(c(0, 1), "npc"), y = gy(0.24), gp = gpar(col = PG$line, lwd = 1))
  }
  fl <- footer_lines(footer_full)
  for (k in seq_along(fl))
    grid.text(fl[k], x = unit(0, "npc"), y = unit((length(fl) - k) * 0.12 + 0.04, "in"),
              just = c("left", "bottom"), gp = gpar(fontsize = 7, col = PG$muted))
}
footer_lines <- function(footer_full = FALSE) {
  ftxt <- if (footer_full)
    paste(FOOT, "Hill numbers (Jost 2006); rarefaction (Hurlbert 1971); accumulation",
          "(Gotelli & Colwell 2001). Richness counts species-level IDs only; abundance keeps all taxa.") else FOOT
  wrap_to_width(ascii(ftxt), 7, PG$cw)
}
# Inches from the content bottom to the top of the footer's first line, as
# new_page() draws it: lines 0.12 in apart from 0.04 in up, in 7 pt type.
footer_height <- function(footer_full = FALSE) {
  (length(footer_lines(footer_full)) - 1) * 0.12 + 0.04 + 7 / 72
}
# Inches to keep clear above the content bottom: the footer plus a 0.09 in gap,
# and never less than 0.35 in. A closing chart held at its 1.6 in floor may run
# into this gap but never past footer_height().
footer_reserve <- function(footer_full = FALSE) {
  max(0.35, footer_height(footer_full) + 0.09)
}
# The furthest down a page the "How this site was sampled" block (heading,
# effort table, legend, dated notes) can start and still end on that page, by
# the page breaks the composer uses: a table row ends above PG$ch - 0.45
# (draw_table()), a dated note starts no lower than PG$ch - 1.0, and no line
# passes footer_reserve(). The heights are draw_h4()'s (0.24), draw_table()'s
# (0.26 header, 0.205 a row, 0.12 after) and draw_para()'s (PG$lineH a line).
sampling_block_top_max <- function(tab, note_txt) {
  lines_h <- function(txt, fs) length(wrap_to_width(ascii(txt), fs, PG$cw)) * PG$lineH
  bottom <- PG$ch - footer_reserve()
  off <- 0.24 + 0.26 + nrow(tab) * 0.205
  top <- PG$ch - 0.45 - off
  off <- off + 0.12 + lines_h(EFFORT_TABLE_LEGEND, 8.5)
  top <- min(top, bottom - off)
  off <- off + 0.14
  if (length(note_txt)) {
    off <- off + 0.24
    for (txt in note_txt) {
      top <- min(top, PG$ch - 1.0 - off)
      off <- off + lines_h(txt, 9)
      top <- min(top, bottom - off)
      off <- off + 0.06
    }
  }
  top
}
embed_chart <- function(p, yTop, height_in) {
  vp <- viewport(x = unit(0, "npc"), y = gy(yTop), width = unit(PG$cw, "in"),
                 height = unit(height_in, "in"), just = c("left", "top"))
  tryCatch(print(p, vp = vp),
           error = function(e) grid.text("(chart unavailable)", y = gy(yTop + height_in / 2),
                                          gp = gpar(col = PG$muted, fontsize = 9)))
  yTop + height_in + 0.18
}

# ---- the composer ----------------------------------------------------------
# `site` (the NEON code) picks the full-record effort table (global.R
# site_years_for()) and the dated notes (R/sampling_notes.R) for page 3.
render_beetle_report <- function(file, d, label, is_demo = FALSE, env = NULL, site = NULL) {
  PDF_DEV(file, width = PG$w, height = PG$h, onefile = TRUE)
  on.exit(grDevices::dev.off(), add = TRUE)

  qa <- tryCatch(taxon_qa(d), error = function(e) NULL)
  ct <- tryCatch(community_table(d), error = function(e) NULL)
  spct <- if (!is.null(ct)) ct[ct$species_level %in% TRUE, , drop = FALSE] else NULL
  counts <- if (!is.null(spct)) spct$individuals else numeric(0)
  hn <- tryCatch(hill_numbers(counts), error = function(e) list(q0 = NA, q1 = NA, q2 = NA, even = NA))
  tn <- tryCatch(effort_trapnights(d), error = function(e) NA_real_)
  dr <- range(d$date, na.rm = TRUE)
  n_ind <- if (!is.null(ct)) sum(ct$individuals) else 0
  n_sp  <- if (!is.null(spct)) nrow(spct) else 0

  # ---------- PAGE 1 ----------
  new_page(1, label)
  grid.text("NEON Ground Beetle Tracker", x = unit(0, "npc"), y = gy(0.0), just = c("left", "top"),
            gp = gpar(fontsize = 20, fontface = "bold", col = PG$forest))
  sub <- ascii(sprintf("%s   |   %s to %s%s", label, format(dr[1], "%b %Y"), format(dr[2], "%b %Y"),
                       if (is_demo) "   |   DEMO (illustrative)" else ""))
  grid.text(sub, x = unit(0, "npc"), y = gy(0.34), just = c("left", "top"),
            gp = gpar(fontsize = 10.5, col = PG$muted))
  y <- 0.72
  y <- draw_stat_grid(list(
    c(format(n_sp, big.mark = ","), "species (species-level)"),
    c(format(n_ind, big.mark = ","), "individuals caught"),
    c(if (is.na(hn$q1)) "-" else format(round(hn$q1, 1)), "q1 effective species"),
    c(if (is.finite(tn)) format(round(tn), big.mark = ",") else "-", "trap-nights")), y, ncol = 4)

  y <- draw_h4("Diversity", y)
  # q0 has no value when no beetle is identified to species: in a window with
  # no catch at all (DSNY 2013) that is no ground beetle caught.
  even_word <- if (is.na(hn$q0)) {
                 if (n_ind > 0) "no beetle identified to species" else "no ground beetle caught"
               } else if (is.na(hn$even)) "a single-species catch"
               else if (hn$even >= 0.6) "an even community"
               else if (hn$even >= 0.35) "a moderately uneven community"
               else "a community dominated by a few species"
  y <- draw_para(sprintf(paste("Hill numbers are effective species counts (q0 >= q1 >= q2): q0 = %s species,",
    "q1 = %s common species, q2 = %s dominant species - %s. Evenness (q1/q0) = %s."),
    if (is.na(hn$q0)) "-" else as.integer(hn$q0), if (is.na(hn$q1)) "-" else round(hn$q1, 1),
    if (is.na(hn$q2)) "-" else round(hn$q2, 1), even_word, if (is.na(hn$even)) "-" else hn$even),
    y, 9.5, gapAfter = 0.06)
  if (!is.null(qa))
    y <- draw_para(sprintf(paste("Of %s individuals, %s%% are not resolved to one species (genus or family IDs,",
      "or species-group calls whose member species is already counted); richness counts the",
      "%s species-level taxa only, abundance keeps every beetle trapped."),
      format(qa$ind_total, big.mark = ","), qa$pct_ind_higher, format(qa$species, big.mark = ",")),
      y, 8.5, PG$muted, gapAfter = 0.12)
  y <- embed_chart(chart_community(d), y, height_in = 4.3)

  # ---------- PAGE 2 ----------
  new_page(2, label); y <- 0.5
  y <- draw_h4("Species recorded", y)
  if (!is.null(spct) && nrow(spct)) {
    occ <- tryCatch(occupancy_table(d), error = function(e) NULL)
    sp_show <- utils::head(spct, 16)
    rows <- lapply(seq_len(nrow(sp_show)), function(i) {
      o <- if (!is.null(occ)) occ$occ[match(sp_show$scientificName[i], occ$scientificName)] else NA
      c(sp_show$scientificName[i], format(sp_show$individuals[i], big.mark = ","),
        if (is.na(sp_show$cpn[i])) "-" else as.character(sp_show$cpn[i]),
        if (is.na(o)) "-" else paste0(o, "%"))
    })
    rh <- function() { new_page(2, label); 0.5 }
    y <- draw_table(c("Species", "Individuals", "/100 TN", "Detected"), rows,
                    colx = c(0.00, 0.50, 0.68, 0.85), yTop = y, faces = c(3, 1, 1, 1), repeat_header = rh)
    more_n <- nrow(spct) - nrow(sp_show)
    if (more_n > 0) y <- draw_para(sprintf("+ %d more species recorded", more_n), y, 9, PG$muted, 3)
    # The no-record clause prints only when this report's rows hold a plot-bout
    # of a year with no beetle record in any trap, as the caption's "(N in the
    # rates)" prints only when the rates leave trap-nights out.
    pb <- tryCatch(beetle_plot_bouts(d), error = function(e) NULL)
    no_rec <- !is.null(pb) && any(pb$no_record %in% TRUE)
    y <- draw_para(paste("Catch per 100 trap-nights (/100 TN) uses every valid collected trap opportunity except",
      if (no_rec) paste("traps left open more than 3 weeks and the traps of a year with no beetle record in any trap.",
                        "Detected is the share of those plot x bouts with a catch,")
      else "traps left open more than 3 weeks. Detected is the share of sampled plot x bouts with a catch,",
      "not detection-corrected occupancy; a plot x bout is 4 traps before 2018 and 3 after."), y, 8.5, PG$muted)
  } else y <- draw_para("No species-level identifications in this window.", y, 9.5, PG$muted)

  # seasonality + trend
  y <- draw_h4("Seasonality", y)
  s <- tryCatch(seasonality(d, by_species = FALSE), error = function(e) NULL)
  if (!is.null(s) && nrow(s)) {
    pk <- s$mon[which.max(s$cpn)]; thr <- 0.2 * max(s$cpn, na.rm = TRUE)
    act <- month.abb[sort(s$mon[s$cpn >= thr])]
    y <- draw_para(sprintf("Activity peaks in %s; the active window (months >= 20%% of peak catch) spans %s.",
      month.name[pk], if (length(act)) paste(act, collapse = ", ") else month.abb[pk]), y, 9.5, gapAfter = 0.06)
  } else y <- draw_para("Not enough monthly data to characterise seasonality.", y, 9.5, PG$muted)

  y <- draw_h4("Inter-annual trend", y)
  # One trend implementation: call the same annual_trend() the dashboard uses,
  # including its under-6-years guard, so the report and the app never disagree
  # (and a no-effort bundle falls back to raw counts instead of emitting nothing).
  # The full-record effort table sets the thin and no-rate years, as in the app.
  sy <- if (!is.null(site) && exists("site_years_for")) site_years_for(site) else NULL
  if (is.null(sy)) sy <- tryCatch(beetle_site_years(d), error = function(e) NULL)
  tr <- tryCatch(annual_trend(d, sy = sy), error = function(e) NULL)
  if (!is.null(tr) && nrow(tr) >= 2) {
    tc <- trend_call(tr)
    thin_txt <- trend_thin_note(tc, grey = FALSE)
    ny <- tc$n; sl <- attr(tr, "slope"); pv <- attr(tr, "p"); pct <- attr(tr, "pct_per_yr")
    metric_txt <- if (identical(attr(tr, "metric_kind"), "count")) "raw catch (no effort data)"
                  else "effort-adjusted catch per 100 trap-nights"
    if (is.null(sl) || !is.finite(sl) || ny < 6) {
      appdir <- if (!is.null(sl) && is.finite(sl)) {
        if (sl > 0) "an apparent rise" else if (sl < 0) "an apparent decline" else "little change"
      } else "no fittable trend"
      y <- draw_para(paste(sprintf(paste("Across %d years, %s shows %s. %d years is too few to test reliably -",
        "read the direction, not the decimal."), ny, metric_txt, appdir, ny), thin_txt %||% ""),
        y, 9.5, gapAfter = 0.06)
    } else {
      # Same three-way call as the in-app verdict (trend_call()): a trend is
      # "statistically clear" only if it also holds without the 2023 value and
      # with partial-season years left out. The dated design changes are on
      # page 3, from R/sampling_notes.R.
      pcttxt <- if (is.finite(pct) && abs(pct) <= 40) sprintf(" (%+.0f%%/yr)", pct) else ""
      txt <- if (isTRUE(tc$clear)) {
        sprintf("Across %d years, %s is %s%s - statistically clear, %s.",
          ny, metric_txt, if (sl > 0) "rising" else "declining", pcttxt, fmt_p(pv))
      } else if (isTRUE(tc$sig_all)) {
        sprintf("Across %d years, %s shows an apparent %s (%s%s), %s.",
          ny, metric_txt, if (sl > 0) "rise" else "decline",
          if (is.finite(pct) && abs(pct) <= 40) sprintf("~%+.0f%%/yr, ", pct) else "", fmt_p(pv),
          trend_fail_clause(tc))
      } else {
        ptxt <- if (is.finite(pv)) sprintf("not distinguishable from no change, %s", fmt_p(pv, 2))
                else "not testable"
        paste0(sprintf("Across %d years, %s is roughly flat%s - %s.", ny, metric_txt, pcttxt, ptxt),
          if (isTRUE(tc$masked_by_2023))
            sprintf(" Without the 2023 value the series reads as %s, %s.",
              if (tc$slope_ex2023 > 0) "rising" else "declining", fmt_p(tc$p_ex2023)) else "")
      }
      pnote <- trend_partial_note(tc)
      if (!is.null(pnote)) txt <- paste(txt, pnote)
      if (!is.null(thin_txt)) txt <- paste(txt, thin_txt)
      y <- draw_para(txt, y, 9.5, gapAfter = 0.06)
    }
    # the printed twin of the trend chart's dashed lines and bands
    y <- draw_para(paste0("Page 3 gives this site's effort by year and NEON's dated changes to the sampling",
      if (!is.null(sy) && 2023L %in% sy$year) ", including the 2023 cut from 10 plots to 6." else "."),
      y, 9, PG$muted, gapAfter = 0.06)
  } else y <- draw_para("Fewer than two years in this window - no trend.", y, 9.5, PG$muted)

  # environmental driver (if env available)
  if (!is.null(env)) {
    rk <- tryCatch(env_corr_all(d, env), error = function(e) NULL)
    if (!is.null(rk) && nrow(rk)) {
      top <- rk[1, ]
      pv <- tryCatch(env_corr_pvalue(d, env), error = function(e) NULL)
      y <- draw_h4("Environmental driver", y)
      # carry the selection-visibility text the live banner shows (matched n,
      # search space, permutation p) into the static report, which travels
      # without the interactive caveats.
      ptxt <- if (!is.null(pv) && is.finite(pv$p)) {
        if (pv$p < 0.05)
          sprintf(", permutation p = %s across the %d driver-by-lag combinations searched",
                  if (pv$p < 0.01) "<0.01" else sprintf("%.2f", pv$p), pv$n_search)
        else
          sprintf(", but permutation p = %.2f across the %d driver-by-lag combinations searched - not distinguishable from chance",
                  pv$p, pv$n_search)
      } else sprintf(", best of %d driver-by-lag combinations searched", nrow(rk) * 13L)
      y <- draw_para(sprintf(paste("Beetle activity tracks %s most closely (deseasonalized r = %.2f at a %d-month lag,",
        "n = %d months%s). A correlation, not a cause - a lead worth investigating."),
        top$label, top$r, top$lag, top$n, ptxt), y, 9.5, PG$muted)
    }
  }
  # Page 3 is the printed twin of the app's "How this site was sampled" view:
  # effort by year from the bundle and the site's dated notes
  # (R/sampling_notes.R). Read here, before the closing chart is placed.
  eb <- if (exists("effort_by_year")) effort_by_year(sy, site) else NULL
  tab <- if (!is.null(eb)) effort_table_display(eb, times = "x") else NULL
  if (!is.null(tab) && !nrow(tab)) tab <- NULL
  notes <- if (!is.null(tab)) sampling_notes_for(site %||% "", years = eb$year[eb$status != "not sampled"])
  note_txt <- if (!is.null(notes) && nrow(notes))
    sprintf("%s. %s (%s)", note_when(notes$start, notes$end), notes$text, notes$source_label) else character(0)

  # The closing chart takes the room left above the footer reserve, at most
  # 2.9 in and at least 1.6 in. When a 1.6 in chart would reach the footer, it
  # moves to the top of page 3 and takes the room the effort table and the dated
  # notes leave there (sampling_block_top_max()), from 1.6 to 2.9 in. When they
  # do not fit beside a 1.6 in chart, the report runs onto a fourth page anyway
  # and the chart takes its full 2.9 in.
  chart_moved <- y + 1.6 > PG$ch - footer_height()
  if (chart_moved) {
    new_page(3, label); y <- 0.5
    room <- if (is.null(tab)) PG$ch - footer_reserve() - y
            else sampling_block_top_max(tab, note_txt) - 0.18 - y
    if (room < 1.6) room <- 2.9
  } else room <- PG$ch - footer_reserve() - y
  y <- embed_chart(chart_season(d), y, height_in = min(2.9, max(1.6, room)))

  # ---------- PAGE 3: how this site was sampled ----------
  if (!is.null(tab)) {
    if (!chart_moved) { new_page(3, label); y <- 0.5 }
    y <- draw_h4("How this site was sampled", y)
    rh <- function() { new_page(3, label); 0.5 }
    rows <- lapply(seq_len(nrow(tab)), function(i) as.character(unlist(tab[i, ])))
    y <- draw_table(names(tab), rows, colx = c(0.00, 0.10, 0.27, 0.38, 0.62), yTop = y,
                    repeat_header = rh)
    y <- draw_para(EFFORT_TABLE_LEGEND, y, 8.5, PG$muted, gapAfter = 0.14)
    if (length(note_txt)) {
      y <- draw_h4("Dated notes", y)
      for (txt in note_txt) {
        if (y > PG$ch - 1.0) { new_page(4, label); y <- 0.5 }
        y <- draw_para(txt, y, 9, gapAfter = 0.06)
      }
    }
  }
  invisible(file)
}
