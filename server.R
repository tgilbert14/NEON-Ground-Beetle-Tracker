# ===========================================================================
# NEON Ground Beetle Tracker — server.R
# Data flow + all outputs (community, diversity, seasonality, biogeography).
# ===========================================================================

function(input, output, session) {

  # ---- small plot helpers -------------------------------------------------
  # is the dark theme active? Driven by the top-bar input_dark_mode("colorMode").
  # Reading it inside the shared plot helpers makes every chart that calls them
  # take a reactive dependency on the toggle, so they re-render on theme switch.
  is_dark <- function() identical(input$colorMode, "dark")

  # The page's own font stack (global.R rubik_stack). A bare "Rubik" made every
  # chart fall back to the browser's serif for visitors without Rubik installed.
  plot_font <- "Rubik, system-ui, -apple-system, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif"
  plotly_theme <- function(p, legend = TRUE) {
    dark <- is_dark()
    ink  <- if (dark) "#e7efe9" else "#1f2a30"
    grid <- if (dark) "rgba(220,235,225,0.10)" else "rgba(31,42,48,0.08)"
    zero <- if (dark) "rgba(220,235,225,0.22)" else "rgba(31,42,48,0.15)"
    legc <- if (dark) "#bcd0c4" else "#344049"
    p %>% plotly::layout(
      paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
      font = list(color = ink, family = plot_font),
      xaxis = list(gridcolor = grid, zerolinecolor = zero),
      yaxis = list(gridcolor = grid, zerolinecolor = zero),
      margin = list(l = 55, r = 30, t = 36, b = 46),
      showlegend = legend,
      legend = list(bgcolor = "rgba(0,0,0,0)", orientation = "h", x = 0.5, xanchor = "center",
                    y = -0.16, font = list(color = legc)),
      hoverlabel = list(bgcolor = if (dark) "rgba(14,29,64,0.96)" else "rgba(20,144,134,0.96)",
                        bordercolor = if (dark) "#36d98a" else "#ffd24a",
                        font = list(color = "#fff", family = plot_font, size = 13))) %>%
      plotly::config(displayModeBar = FALSE, responsive = TRUE)
  }
  note_plot <- function(msg, icon = "\U0001FAB2") {
    plotly::plot_ly(type = "scatter", mode = "markers") %>% plotly::layout(
      paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
      xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
      annotations = list(list(text = paste0(icon, "<br>", msg), showarrow = FALSE,
        font = list(color = if (is_dark()) "#9fb0a6" else "#6b7a85", size = 15, family = plot_font),
        align = "center"))) %>%
      plotly::config(displayModeBar = FALSE)
  }

  # A chart's own width, steadied (the Small Mammal Tracker pattern, its PR #111).
  # A chart that reads its width straight from session$clientData is redrawn on
  # every pixel of change, and each redraw swaps the chart for the loader. A
  # scrollbar that comes and goes with the chart moves the width by about 17 px,
  # so the chart can flash several times a second. So a width is taken once, and
  # replaced only when it moves by 24 px or more; a hidden chart (width 0) keeps
  # its last width. Priority 100 sets it before a chart renders in the same flush.
  chart_widths <- reactiveValues()
  for (id in c("commBar", "trendPlot")) local({
    key <- id; input_name <- paste0("output_", id, "_width")
    observe({
      x <- session$clientData[[input_name]]
      if (is.null(x) || !is.finite(x) || x <= 0) return()
      cur <- isolate(chart_widths[[key]])
      if (is.null(cur) || abs(x - cur) >= 24) chart_widths[[key]] <- x
    }, priority = 100)
  })
  chart_width <- function(id) chart_widths[[id]]

  rv <- reactiveValues(data = NULL, label = NULL, pal = NULL, ctx = NULL)
  # Debounce the lag slider so dragging 0→12 doesn't fire 12 plotly re-renders.
  envLag_d <- debounce(reactive(input$envLag), 250)

  # ---- memoized heavy computes -------------------------------------------
  # Each depends only on the loaded data/env, NOT on is_dark(), so the plots read
  # the cached result and the dark-mode toggle becomes a pure recolor: it no
  # longer re-runs community_table (read by ~5 outputs), the 5x13 env dredge
  # (formerly 3x per load), or the permutation-averaged accumulation curve.
  ct_rx    <- reactive({ d <- rv$data; if (is.null(d)) NULL else community_table(d) })
  env_rank <- reactive({ d <- rv$data; e <- rv$env
    if (is.null(d) || is.null(e)) NULL else tryCatch(env_corr_all(d, e), error = function(x) NULL) })
  env_pval <- reactive({ d <- rv$data; e <- rv$env
    if (is.null(d) || is.null(e)) NULL else tryCatch(env_corr_pvalue(d, e), error = function(x) NULL) })
  accum_rx <- reactive({ d <- rv$data; if (is.null(d)) NULL else accumulation_by_bout(d) })

  # ---- cascading state -> site picker ------------------------------------
  .states <- state_choices()
  # SRER (Santa Rita Experimental Range, Arizona desert) is the suite's settled demo
  # site, so every NEON app opens its pickers on the same place. Fall back to the
  # richest bundled site only when SRER is not bundled. The site-change auto-load
  # (below) then drives every subsequent pick.
  .firstSite <- if ("SRER" %in% available_sites()) "SRER"
                else if (!is.null(SITE_INDEX) && nrow(SITE_INDEX))
                  SITE_INDEX$site[which.max(SITE_INDEX$richness)] else NULL
  .firstState <- if (!is.null(.firstSite)) neon_sites$state[neon_sites$site == .firstSite][1]
                 else unname(.states)[1]
  rv$pendingSite <- .firstSite
  updateSelectInput(session, "stateSel", choices = .states, selected = .firstState)
  observeEvent(input$stateSel, {
    sites <- sites_in_state(input$stateSel)
    # Consume the pending site only on the firing whose state actually holds it, so
    # an early firing for another state cannot drop the boot or restore target.
    if (!is.null(rv$pendingSite) && rv$pendingSite %in% sites) {
      sel <- rv$pendingSite; rv$pendingSite <- NULL
    } else sel <- if (length(sites)) sites[[1]] else NULL
    updateSelectInput(session, "site", choices = sites, selected = sel)
  }, ignoreNULL = TRUE)

  # ---- compare-site picker (optional second site to contrast) -------------
  # "(no comparison)" is COMPARE_NONE (global.R): first in every refill and the
  # value to fall back on. Every read of input$compareSite goes through
  # compare_site() (global.R), which reads that value, "" (Backspace) and
  # anything that is not a bundled site as no comparison.
  .siteChoices <- function(exclude = NULL) {
    sc <- available_sites(); sc <- sc[sc != (exclude %||% "")]
    labs <- vapply(sc, function(s) { m <- neon_sites[neon_sites$site == s, ]
      if (nrow(m)) sprintf("%s · %s", s, m$name) else s }, character(1))
    c(COMPARE_NONE, stats::setNames(sc, labs))
  }
  updateSelectInput(session, "compareSite", choices = .siteChoices(.firstSite),
                    selected = unname(COMPARE_NONE))
  # A site switch keeps the comparison unless it names the new site itself.
  observeEvent(input$site, {
    keep <- compare_site(input$compareSite, setdiff(available_sites(), input$site)) %||%
      unname(COMPARE_NONE)
    updateSelectInput(session, "compareSite", choices = .siteChoices(input$site), selected = keep)
  }, ignoreInit = TRUE)

  output$siteBio <- renderUI({
    req(input$site); b <- site_bio(input$site)
    if (is.null(b)) return(NULL)
    div(class = "site-bio", bs_icon("info-circle-fill"), span(b))
  })

  shinyjs::hide("mainTabsWrap")

  # ---- load a site --------------------------------------------------------
  # snap = TRUE (a freshly picked site) resets the date window to THAT site's real
  # coverage, since a fixed default would silently hide data for sites whose years
  # fall outside it. snap = FALSE (the Load button) honours the user's window but
  # still auto-widens rather than scolding if it excludes every record.
  load_site <- function(site, snap = FALSE) {
    if (is.null(site) || site == "") return(invisible())
    if (isTRUE(rv$loading)) return(invisible())     # ignore re-taps / overlapping loads
    rv$loading <- TRUE

    # Visible feedback the moment a load starts. shiny::Progress flushes over the
    # websocket immediately (unlike showNotification) so the bar shows even during a
    # synchronous bundle read and persists through a slow live pull. on.exit()
    # guarantees the bar closes, the button re-enables, and the guard clears on
    # every return path below.
    shinyjs::disable("loadBtn")
    prog <- shiny::Progress$new(session)
    on.exit({ prog$close(); shinyjs::enable("loadBtn"); rv$loading <- FALSE }, add = TRUE)
    prog$set(message = sprintf("Loading %s…", site), value = 0.15)

    d0 <- load_site_bundle(site)
    if (is.null(d0) || !nrow(d0)) {
      # try a live fetch when no bundle/demo exists
      if (LIVE_FETCH) {
        prog$set(value = 0.35, message = sprintf("Downloading %s from NEON…", site),
                 detail = "first live pull can take a minute")
        d0 <- tryCatch(fetch_neon_beetles(site, input$dateRange[1], input$dateRange[2]),
                       error = function(e) { showNotification(paste("NEON fetch failed:",
                         conditionMessage(e)), type = "error"); NULL })
      }
      if (is.null(d0) || !nrow(d0)) {
        showNotification(sprintf("No beetle data bundled for %s yet. Run scripts/refresh_data.R to pull it.", site),
                         type = "warning")
        return(invisible())
      }
    }
    prog$set(value = 0.7, detail = "summarising the community…")
    src <- attr(d0, "source") %||% "neon"

    cover <- range(d0$date, na.rm = TRUE)
    if (snap) {
      win <- cover
      updateDateRangeInput(session, "dateRange", start = cover[1], end = cover[2])
    } else {
      win <- as.Date(c(input$dateRange[1], input$dateRange[2]))
    }
    d <- filter_window(d0, win[1], win[2])
    if (is.null(d) || !nrow(d)) {
      d <- d0      # never dead-end on an empty window — show the site's full range
      updateDateRangeInput(session, "dateRange", start = cover[1], end = cover[2])
      showNotification(sprintf("No records in that window. Showing %s's full range (%s–%s).",
        site, format(cover[1], "%Y"), format(cover[2], "%Y")), type = "message")
    }
    attr(d, "source") <- src
    rv$data  <- d
    rv$pal   <- make_species_pal(d)
    rv$label <- site_label(site); rv$siteCode <- site
    y1 <- format(min(d$date, na.rm = TRUE), "%Y"); y2 <- format(max(d$date, na.rm = TRUE), "%Y")
    rv$ctx <- paste0(site, " · ", if (y1 == y2) y1 else paste0(y1, "–", y2))
    # co-located environmental overlays for THIS site (reused from the mammal app)
    rv$env <- load_site_env(site)
    ch <- env_layer_choices(rv$env)
    # Default the overlay to NONE. The driver dredge ranks the single best of
    # ~n-drivers x 13-lags candidates, so auto-drawing the #1 hit on every load
    # paints a correlation that is usually just the largest of many noise draws
    # (p-hacking by default). Only pre-select a driver when the permutation null
    # says the best-of-dredge link beats chance (p < 0.05); otherwise the user
    # picks a driver deliberately and reads it as the lead-to-investigate it is.
    rk0  <- tryCatch(env_corr_all(d, rv$env), error = function(e) NULL)
    pv0  <- tryCatch(env_corr_pvalue(d, rv$env), error = function(e) NULL)
    sig0 <- !is.null(pv0) && is.finite(pv0$p) && pv0$p < 0.05
    sel0 <- if (sig0 && !is.null(rk0) && nrow(rk0)) rk0$layer[1] else "none"
    lag0 <- if (sig0 && !is.null(rk0) && nrow(rk0)) as.integer(rk0$lag[1]) else 0L
    updateSelectInput(session, "envLayer", choices = ch, selected = if (sel0 %in% ch) sel0 else "none")
    updateSliderInput(session, "envLag", value = lag0)
    prog$set(value = 1, detail = "done")
    # Close any open site popup before its map goes to 0 px: a popup left open on a
    # hidden Leaflet map starts an auto-pan loop. The leaflet proxy cannot do
    # this (it removes only addPopups() layers, not marker-bound popups), so the
    # client helper gbtClosePopups() (ui.R) calls closePopup() on every map.
    shinyjs::runjs("if(window.gbtClosePopups){window.gbtClosePopups();}")
    shinyjs::show("mainTabsWrap"); shinyjs::show("loadedHero"); shinyjs::hide("splash"); shinyjs::hide("splashHome")
    updateQueryString(paste0("?site=", site), mode = "replace", session = session)  # shareable URL
    rv$restoreReq <- NULL   # a restore is fulfilled; a later manual pick is unaffected
    session$sendCustomMessage("gbt_remember", site)   # persist last site for next visit
    session$sendCustomMessage("beetleSite", list(site = site))  # name the site in pin-export filenames
  }
  # The Load button re-applies the current (possibly narrowed) date window.
  observeEvent(input$loadBtn, load_site(input$site, snap = FALSE))
  # Picking a site (directly, via the state cascade, or via a map tap that drives
  # the dropdowns) auto-loads it — one mental model, no "why is nothing happening".
  # ignoreInit keeps the intro splash visible on first launch.
  # Skip the ONE boot-time auto-load so a new visitor lands on the national picker
  # map (the flagship front door, on par with the Small Mammal Tracker); every later
  # pick — dropdown change, map tap, or the remembered-site restore — loads normally.
  # The skip applies only to the boot default: if a deep link or remembered-site
  # restore (rv$restoreReq) lands first, the first input$site change IS that request
  # and loads, whichever message arrives first.
  # Priority 100 runs this load before the outputs. hillPlot, seasonPlot and
  # trendPlot read input$site beside rv$data, which load_site() sets; at priority 0
  # Shiny ran a plot or this observer first by chance, and a plot that ran first was
  # invalidated again in the same flush. If the browser had reported that plot
  # hidden in the same message, its first value still went out and Shiny 1.14's
  # browser refused the whole flush (Water Chemistry on a phone, 2026-12-06).
  # scripts/test_setter_priority.R keeps it above 0.
  observeEvent(input$site, {
    if (!isTRUE(rv$siteReady)) {
      rv$siteReady <- TRUE
      if (!identical(input$site, rv$restoreReq)) return(invisible())
    }
    load_site(input$site, snap = TRUE)
  }, ignoreInit = TRUE, ignoreNULL = TRUE, priority = 100)

  # ---- the site-choice popup + "About this site" card ----------------------
  # Tapping a dot on the picker map no longer auto-loads. It opens a small popup
  # anchored on the dot offering a CLEAR choice: "Explore this site" (loads the
  # record) or "About this site" (an instant info card). Mirrors the flagship
  # Small Mammal app's picker. The Explore button sets input$siteExplore; the
  # observer below runs the SAME load path the dropdown cascade uses.
  site_popup_html <- function(row) {
    code  <- row$site[1]
    nm    <- htmltools::htmlEscape(row$name[1] %||% code)
    where <- htmltools::htmlEscape(paste(stats::na.omit(c(as.character(row$state[1]),
      { m <- neon_sites[neon_sites$site == code, ]; if (nrow(m)) paste("NEON", m$domain[1]) else NA })),
      collapse = " · "))
    dom <- if (!is.na(row$dominant[1]))
      sprintf("<div class='pm-pop-sp'>Dominant: <i>%s</i></div>", htmltools::htmlEscape(row$dominant[1])) else ""
    demo <- if (identical(row$source[1], "demo"))
      "<div class='sp-years'><b>demo data</b></div>" else ""
    htmltools::HTML(sprintf(
      "<div class='pm-pop site-pop'>
         <div class='pm-pop-t'>\U0001FAB2 %s <span class='sp-code'>(%s)</span></div>
         <div class='pm-pop-s'>%s</div>
         <div class='pm-pop-n'><b>%s</b> species &middot; <b>%s</b> individuals</div>
         %s%s
         <div class='sp-actions'>
           <button type='button' class='sp-btn sp-go' onclick=\"Shiny.setInputValue('siteExplore','%s',{priority:'event'});\">Explore this site &rarr;</button>
           <button type='button' class='sp-btn sp-info' onclick=\"Shiny.setInputValue('siteInfo','%s',{priority:'event'});\">About this site</button>
         </div>
       </div>",
      nm, htmltools::htmlEscape(code), where, row$richness[1] %||% "?", fmt_int(row$individuals[1] %||% 0),
      dom, demo, code, code))
  }

  site_info_modal <- function(code) {
    row <- if (!is.null(SITE_INDEX)) SITE_INDEX[SITE_INDEX$site == code, ] else NULL
    m   <- neon_sites[neon_sites$site == code, ]
    if (is.null(row) || !nrow(row))
      return(labelled_modal(title = "Site info", label_id = "gbt-siteinfo-title",
                            easyClose = TRUE, footer = modalButton("Close"),
                            p("No details are available for this site.")))
    dash <- function(x) if (length(x) == 0 || is.na(x) || !nzchar(as.character(x))) "\u2013" else as.character(x)
    coords <- if (nrow(m) && !is.na(m$lat[1]) && !is.na(m$lng[1]))
      sprintf("%.3f, %.3f", m$lat[1], m$lng[1]) else "\u2013"
    stat <- function(v, lab) div(class = "si-stat",
      div(class = "si-stat-n", if (is.na(v)) "\u2013" else format(v, big.mark = ",")),
      div(class = "si-stat-l", lab))
    labelled_modal(label_id = "gbt-siteinfo-title",
      title = HTML(sprintf("\U0001FAB2 %s <span class='si-code'>(%s)</span>",
                           htmltools::htmlEscape(row$name[1] %||% code), htmltools::htmlEscape(code))),
      easyClose = TRUE, size = "m",
      footer = tagList(
        modalButton("Close"),
        tags$button(type = "button", class = "btn btn-primary",
          onclick = sprintf("Shiny.setInputValue('siteExplore','%s',{priority:'event'});", code),
          HTML("Explore this site&rsquo;s data &rarr;"))),
      div(class = "site-info",
        div(class = "si-sec",
          div(class = "si-h", "Where"),
          div(class = "si-row", dash(row$state[1]),
              if (nrow(m)) HTML(sprintf(" · NEON %s", dash(m$domain[1]))) else NULL),
          if (nrow(m) && !is.na(m$bio[1])) div(class = "si-row si-bio", m$bio[1]),
          div(class = "si-coords", "\U0001F4CD ", coords)),
        div(class = "si-sec",
          div(class = "si-h", "What’s been collected"),
          div(class = "si-stats",
            stat(row$richness[1], "species"),
            stat(row$individuals[1], "individuals")),
          div(class = "si-row si-star", "Dominant: ", tags$i(dash(row$dominant[1])))),
        if (identical(row$source[1], "demo"))
          div(class = "si-sec", div(class = "si-row si-bio", "Showing demo data for this site."))))
  }

  # ---- splash national PICKER map (the flagship front door) ----------------
  # Every dot is the same size (radius_metric = NULL): sizing by richness would read
  # as a cross-site ranking, which the science contract keeps HELD. Colour = total
  # individuals caught (forest sequential ramp).
  # Tapping a marker opens the Explore | About choice popup; the load comes from
  # the popup's Explore button (input$siteExplore), which runs the SAME cascade as
  # the dropdowns — no race, dropdowns and charts can't disagree.
  local({
    st <- picker_site_table
    if (!is.null(st) && nrow(st)) {
      # Colour = total individuals, a heavy-tailed count one outlier (STER ~24.8k)
      # washes out under a raw-linear ramp. Ramp over log1p(individuals) clamped to robust p5/p95
      # so the bulk of sites spread across the full ramp and the single giant pins
      # to the dark end instead of flattening everyone else to pale green.
      iv  <- suppressWarnings(as.numeric(st$individuals)); iv[!is.finite(iv)] <- 0
      liv <- log1p(iv)
      ql  <- stats::quantile(liv[liv > 0], c(0.05, 0.95), na.rm = TRUE)
      dom <- if (is.finite(diff(ql)) && diff(ql) > 0) as.numeric(ql) else range(liv)
      pal <- leaflet::colorNumeric(c("#d6f3e4", "#36d98a", "#1f8a5a"),
                                   domain = dom, na.color = "#c9d3bb")
      pal_clamp <- function(x) pal(pmin(pmax(log1p(pmax(0, x)), dom[1]), dom[2]))
      mapPickerServer("picker", site_table = st, radius_metric = NULL,
        color_fn = function(s) pal_clamp(ifelse(is.finite(s$individuals), s$individuals, 0)),
        label_fn = function(r) sprintf(
          "<b>%s</b> · %s, %s<br><b>%s</b> species · <b>%s</b> individuals<br>dominant: <i>%s</i>%s",
          r$site, htmltools::htmlEscape(r$name %||% r$site), htmltools::htmlEscape(r$state %||% ""),
          r$richness %||% "?", fmt_int(r$individuals %||% 0), htmltools::htmlEscape(r$dominant %||% "?"),
          if (identical(r$source, "demo")) "<br><b>demo data</b>" else ""),
        popup_fn = site_popup_html)
    }
  })

  # "Explore this site" (popup button OR About-modal footer) -> load it. Same body
  # the old picked()/marker_click observer used: drive the pickers, the cascade /
  # input$site observer does the single load.
  observeEvent(input$siteExplore, {
    removeModal()
    s <- input$siteExplore; if (is.null(s) || !nzchar(s)) return()
    m <- neon_sites[neon_sites$site == s, ]; if (!nrow(m)) return()
    # land on the Overview no matter which tab the jump came from (e.g. Search),
    # so "Go to this site" always shows the site's single-site profile.
    nav_select("tabs", "overview", session = session)
    # Same site already selected: updateSelectInput with an unchanged value fires
    # nothing, so load it directly.
    if (identical(input$site, s)) load_site(s, snap = TRUE)
    else if (identical(input$stateSel, m$state)) updateSelectInput(session, "site", selected = s)
    else { rv$pendingSite <- s; updateSelectInput(session, "stateSel", selected = m$state) }
  })
  # "About this site" -> instant info card (no bundle load)
  observeEvent(input$siteInfo, showModal(site_info_modal(input$siteInfo)))

  # Restore the last-used site (localStorage) or a ?site=SRER URL param on connect.
  observeEvent(input$restore_site, {
    s <- input$restore_site
    if (is.null(s) || !(s %in% available_sites())) return()
    rv$restoreReq <- s   # lets the one-shot boot skip on input$site pass this request
    m <- neon_sites[neon_sites$site == s, ]
    if (!nrow(m)) return()
    if (identical(input$site, s)) load_site(s, snap = TRUE)        # already selected: nothing would fire
    else if (identical(input$stateSel, m$state))
      updateSelectInput(session, "site", selected = s)            # same state → triggers auto-load
    else {
      rv$pendingSite <- s
      updateSelectInput(session, "stateSel", selected = m$state)  # cascade → site → auto-load
    }
  }, once = TRUE)

  # Optional comparison site, loaded over its full coverage. Effort-normalised
  # metrics (catch per 100 trap-nights) keep the contrast fair across year spans.
  # compareSel() is the compared site's code, or NULL for no comparison
  # (compare_site() in global.R); the charts' series names read it too.
  compareSel <- reactive(compare_site(input$compareSite))
  compareData <- reactive({
    s <- compareSel(); if (is.null(s)) return(NULL)
    d <- load_site_bundle(s)
    if (is.null(d) || !nrow(d)) return(NULL)
    d
  })

  # Picking a comparison only changes the Diversity & Seasonality charts, so say
  # at once what is being compared; there is no submit button. Picking "(no
  # comparison)" or clearing the field (compareSel() is NULL) says nothing.
  observeEvent(compareSel(), {
    showNotification(sprintf("Comparing %s vs %s, shown on the Diversity & Seasonality tabs.",
      input$site, compareSel()), type = "message", duration = 5)
  }, ignoreInit = TRUE)

  # ---- Surprise me: hop to a random site (fun, low-friction exploration) ---
  do_surprise <- function() {
    pool <- setdiff(available_sites(), input$site %||% "")
    if (!length(pool)) pool <- available_sites()
    if (!length(pool)) return()
    s <- if (length(pool) == 1) pool else sample(pool, 1)
    m <- neon_sites[neon_sites$site == s, ]
    if (!nrow(m)) return()
    if (identical(input$stateSel, m$state)) updateSelectInput(session, "site", selected = s)
    else { rv$pendingSite <- s; updateSelectInput(session, "stateSel", selected = m$state) }
  }
  observeEvent(input$surpriseBtn, do_surprise())
  observeEvent(input$welcomeSurprise, { removeModal(); do_surprise() })

  # ---- first-visit welcome (once per browser; gated client-side) -----------
  # Shared by the first-visit gate AND the top-bar "How it works" button.
  welcome_modal <- function() labelled_modal(
    title = NULL, label_id = "gbt-welcome-title", easyClose = TRUE, footer = NULL,
    div(class = "welcome",
      div(class = "welcome-bug", `aria-hidden` = "true", "\U0001FAB2"),
      h2(id = "gbt-welcome-title", "Welcome to the Ground Beetle Tracker"),
      p("Explore ground-beetle (Carabidae) biodiversity across ",
        tags$b(sprintf("%d NEON sites", if (!is.null(SITE_INDEX)) nrow(SITE_INDEX) else 0L), .noWS = "after"),
        ": who lives where, how diverse each site is, when beetles are active, and whether they're holding steady. NEON is the National Ecological Observatory Network, a US program that takes the same ecological measurements the same way at field sites across the country, year after year, and publishes the data for anyone to use."),
      tags$ul(class = "welcome-list",
        tags$li(tags$b("Tap a site on the map"), " to explore it, or pick one from the Browse-all list."),
        tags$li(tags$b("Use the panel below the map"), " to pick a site by name or narrow the date window."),
        tags$li(tags$b("Compare two sites"), " to contrast a desert with a forest.")),
      div(class = "welcome-cta",
        actionButton("welcomeSurprise", tagList(bs_icon("shuffle"), " Surprise me"), class = "btn-success"),
        modalButton("Pick a site \U2192"))))
  observeEvent(input$first_visit, showModal(welcome_modal()), once = TRUE)

  output$srcNote <- renderUI({
    if (is.null(rv$data)) return(NULL)
    if (identical(attr(rv$data, "source"), "demo"))
      div(class = "env-source env-demo", bs_icon("info-circle-fill"),
          tags$span(HTML(" <b>Demo data</b>, illustrative, <b>not</b> NEON records. Run <code>scripts/refresh_data.R</code> to bundle the real product.")))
    else
      div(class = "env-source env-real", bs_icon("patch-check-fill"),
          tags$span(" NEON ground-beetle records for this site."))
  })

  # ---- splash + hero ------------------------------------------------------
  output$splash <- renderUI({
    if (!is.null(rv$data)) return(NULL)
    if (is.null(SITE_INDEX)) return(NULL)
    n <- nrow(SITE_INDEX)
    thr <- release_through_label("%B %Y"); rel <- release_tag()
    div(class = "splash",
      p(class = "splash-sub", sprintf("%d NEON site%s with released beetle data%s%s.",
        n, if (n == 1) "" else "s",
        if (!is.na(thr)) paste0(" through ", thr) else "",
        if (!is.na(rel)) sprintf(" (%s)", rel) else "")))
  })

  output$heroStats <- renderUI({
    d <- rv$data; if (is.null(d)) return(NULL)
    # A date window can hold sampled traps and no ground beetle at all (DSNY
    # 2013): community_table() is then NULL. The band still draws with its
    # controls, and a line in place of the tiles says what the window holds.
    ct <- ct_rx()
    tn <- effort_trapnights(d)
    bouts <- length(unique(paste(d$plotID, d$collectDate)))
    is_demo <- identical(attr(d, "source") %||% "neon", "demo")
    stat <- function(v, l) div(class = "hero-stat", div(class = "hs-v", v), div(class = "hs-l", l))
    div(
      # context band: which site is loaded + the two controls that have to stay
      # reachable in the loaded view — "change site" (back to the picker map) and
      # the report download (PDF). Mirrors the flagship Small Mammal hero band.
      div(class = "hero-site",
        bs_icon("broadcast-pin"), span(class = "hero-site-label", rv$label %||% rv$siteCode),
        if (isTRUE(is_demo)) span(class = "demo-pill", bs_icon("stars"), " DEMO"),
        span(class = "hero-site-range", sub("^.*·\\s*", "", rv$ctx %||% "")),   # years; the label names the site
        actionLink("changeSite", tagList(bs_icon("arrow-left-circle"), " change site"),
                   class = "hero-change"),
        downloadLink("reportPdf", tagList(bs_icon("file-earmark-arrow-down"), " report (PDF)"),
                     class = "hero-report"),
        downloadLink("reportCsv", tagList(bs_icon("filetype-csv"), " data + codebook"),
                     class = "hero-report")),
      if (is.null(ct)) {
        div(class = "trend-verdict trend-info hero-empty", bs_icon("info-circle"),
          span(class = "verdict-text", sprintf(
            "This date window holds %s sampled trap bout%s%s and no ground beetle record.",
            fmt_int(bouts), if (bouts == 1) "" else "s",
            if (is.finite(tn)) sprintf(" (%s trap-nights)", fmt_int(round(tn))) else "")))
      } else {
        sp <- ct[ct$species_level %in% TRUE, , drop = FALSE]   # richness = species only
        hn <- hill_numbers(sp$individuals)
        div(class = "hero-stats",
          stat(fmt_int(sum(ct$individuals)), "individuals"),
          stat(nrow(sp), "species"),
          stat(hn$q1, "effective species (q1)"),
          stat(fmt_int(bouts), "trap bouts"),
          stat(fmt_int(round(tn)), "trap-nights"))
      })
  })

  # "Change site" (hero band) -> drop the loaded data and re-show the picker map.
  observeEvent(input$changeSite, {
    rv$data <- NULL; rv$pal <- NULL; rv$ctx <- NULL; rv$env <- NULL
    shinyjs::hide("mainTabsWrap"); shinyjs::hide("loadedHero")
    shinyjs::show("splashHome"); shinyjs::show("splash")
    # the picker map was hidden while a site was loaded; nudge it to recompute
    # size now that it's visible again so it never paints blank/half-width.
    session$sendCustomMessage("kickMaps", list())
  })

  # "How it works" (top bar) -> the same welcome dialog the first visit shows.
  observeEvent(input$help, showModal(welcome_modal()))

  # "How this site was sampled" (the link at the end of every effort caption):
  # the loaded site's effort by year, measured from the bundle, and its dated
  # notes from R/sampling_notes.R, each with its source. The full record, not
  # the date window, so the table matches the trend chart's grey years.
  observeEvent(input$howSampled, {
    site <- rv$siteCode %||% input$site %||% ""
    sy <- site_years_for(site)
    if (is.null(sy) && !is.null(rv$data)) sy <- tryCatch(beetle_site_years(rv$data), error = function(e) NULL)
    eb <- effort_by_year(sy, site)
    tab <- effort_table_display(eb)
    notes <- sampling_notes_for(site, years = if (!is.null(eb)) eb$year[eb$status != "not sampled"] else NULL)
    nm <- neon_sites$name[neon_sites$site == site][1]
    table_ui <- if (is.null(tab) || !nrow(tab)) p(class = "reveal-intro", "No effort records for this site.") else
      tagList(
        div(class = "qc-cap-scroll how-sampled-table", tags$table(class = "inspect-tbl",
          tags$thead(tags$tr(lapply(sub("Plots x traps", "Plots × traps", names(tab)), tags$th))),
          tags$tbody(lapply(seq_len(nrow(tab)), function(i)
            tags$tr(class = if (eb$status[i] != "ok") "how-sampled-flag",
              lapply(names(tab), function(cc) tags$td(tab[[cc]][i]))))))),
        p(class = "qa-cite effort-caption", sub("Plots x traps", "Plots × traps", EFFORT_TABLE_LEGEND)))
    notes_ui <- if (is.null(notes) || !nrow(notes)) NULL else tagList(
      h5(class = "how-sampled-head", "Dated notes"),
      tags$ul(class = "how-sampled-notes", lapply(seq_len(nrow(notes)), function(i) tags$li(
        tags$b(note_when(notes$start[i], notes$end[i]), .noWS = "after"), ". ", notes$text[i], " ",
        tags$span(class = "how-sampled-src",
          if (nzchar(notes$source_url[i] %||% ""))
            tags$a(href = notes$source_url[i], target = "_blank", rel = "noopener", notes$source_label[i])
          else notes$source_label[i])))))
    showModal(labelled_modal(label_id = "gbt-sampled-title",
      title = sprintf("How %s was sampled", if (!is.na(nm)) paste0(site, " (", nm, ")") else site),
      easyClose = TRUE, size = "l", footer = modalButton("Close"),
      div(class = "how-sampled",
        p(class = "reveal-intro", "Trapping effort in each year, measured from the bundle, then the dated changes that affect this site's numbers."),
        table_ui, notes_ui)))
  })

  # ---- Overview: community bar -------------------------------------------
  # ---- server-side PDF site report ----------------------------------------
  output$reportPdf <- downloadHandler(
    filename = function() sprintf("NEON-beetles-%s-%s.pdf",
      rv$siteCode %||% "site", format(Sys.Date(), "%Y%m%d")),
    content = function(file) {
      d <- rv$data; req(d)
      is_demo <- identical(attr(d, "source") %||% "neon", "demo")
      render_beetle_report(file, d, rv$label %||% (rv$siteCode %||% "Site"), is_demo, rv$env,
                           site = rv$siteCode)
    }
  )

  # ---- tidy long-table export, bundled with a codebook + provenance --------
  # The loaded site's taxon catches plus explicit sampled-opportunity anchors and
  # a derived catch-per-100-trap-nights contribution. Loads straight into R/pandas.
  # We ship it as a .zip carrying the data,
  # a column codebook, and a README provenance stamp so the download is
  # self-documenting (a researcher can use it cold). When no zip binary exists
  # (some minimal images), we fall back to the plain tidy CSV — never error.
  .zip_available <- function() nzchar(Sys.which(Sys.getenv("R_ZIPCMD", "zip")))
  .build_export_df <- function(d) {
    tn <- suppressWarnings(as.numeric(d$trapnights))
    dpt <- days_per_trap(tn, d$traps_sampled)
    long <- long_deployment(tn, d$traps_sampled)
    out <- data.frame(
      siteID                 = d$siteID %||% (rv$siteCode %||% NA_character_),
      plotID                 = d$plotID,
      collectDate            = as.character(d$date),
      year                   = d$year,
      month                  = d$mon,
      record_type            = d$record_type,
      sampled_opportunity    = d$sampled_opportunity,
      effort_status          = d$effort_status,
      traps_sampled          = d$traps_sampled,
      effort_records         = d$effort_records,
      days_per_trap          = round(dpt, 2),
      long_deployment        = long,
      taxonID                = d$taxonID,
      scientificName         = d$scientificName,
      scientificName_verbatim = d$scientificName_verbatim %||% d$scientificName,
      taxonRank              = d$taxonRank,
      species_level          = d$species_level,
      individualCount        = d$individualCount,
      trapnights             = tn,
      # A long deployment's catch is not comparable with a two-week bout, so it
      # gets no rate here, as in every chart (LONG_DEPLOYMENT_DAYS).
      cpn_per_100_trapnights = ifelse(d$record_type == "catch" & !is.na(tn) & tn > 0 & !long,
                                      round(100 * d$individualCount / tn, 3), NA_real_),
      source                 = attr(d, "source") %||% "neon",
      stringsAsFactors = FALSE)
    out[order(out$collectDate, -out$individualCount), , drop = FALSE]
  }
  # The rate column every smaller CSV (QC flags, reveals) carries next to its
  # count and effort: catch per 100 trap-nights of the row's plot x bout, empty
  # on a long deployment, plus the days per trap that decide it.
  .with_rate <- function(st) {
    if (is.null(st) || !nrow(st) || !all(c("individualCount", "trapnights") %in% names(st))) return(st)
    tn <- suppressWarnings(as.numeric(st$trapnights))
    ts <- if ("traps_sampled" %in% names(st)) st$traps_sampled else rep(NA_real_, nrow(st))
    if (!"days_per_trap" %in% names(st)) st$days_per_trap <- round(days_per_trap(tn, ts), 2)
    long <- long_deployment(tn, ts) |
      (is.na(ts) & is.finite(st$days_per_trap) & st$days_per_trap > LONG_DEPLOYMENT_DAYS)
    st$cpn_per_100_trapnights <- ifelse(is.finite(tn) & tn > 0 & !long,
                                        round(100 * as.numeric(st$individualCount) / tn, 3), NA_real_)
    st
  }
  output$reportCsv <- downloadHandler(
    filename = function() sprintf("NEON-beetles-%s-%s.%s",
      rv$siteCode %||% "site", format(Sys.Date(), "%Y%m%d"),
      if (.zip_available()) "zip" else "csv"),
    content = function(file) {
      d <- rv$data; req(d)
      out <- .build_export_df(d)
      cb  <- beetle_export_codebook()
      if (!setequal(names(out), cb$column))   # drift guard: codebook ↔ data columns
        warning("CSV export codebook out of sync: ",
                paste(setdiff(names(out), cb$column), collapse = ", "))
      site <- rv$siteCode %||% "site"
      if (!.zip_available()) { utils::write.csv(out, file, row.names = FALSE, na = ""); return(invisible()) }

      base <- sprintf("NEON-beetles-%s-%s", site, format(Sys.Date(), "%Y%m%d"))
      tmp  <- tempfile("gbtcsv"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
      f_data <- file.path(tmp, paste0(base, ".csv"))
      f_cb   <- file.path(tmp, paste0(base, "-codebook.csv"))
      f_rm   <- file.path(tmp, "README.txt")
      utils::write.csv(out, f_data, row.names = FALSE, na = "")
      utils::write.csv(cb,  f_cb,   row.names = FALSE, na = "")
      # second CSV: the co-located monthly environment (precip / temp / green-up,
      # each with an _n coverage column), bundled with its own codebook rows, so a
      # researcher can reproduce the env overlays alongside the beetle counts.
      env_df  <- tryCatch(beetle_env_export(rv$env), error = function(e) NULL)
      env_csv <- env_cb_csv <- NULL
      if (!is.null(env_df) && nrow(env_df)) {
        env_csv    <- file.path(tmp, paste0(base, "-environment.csv"))
        env_cb_csv <- file.path(tmp, paste0(base, "-environment-codebook.csv"))
        utils::write.csv(env_df, env_csv, row.names = FALSE, na = "")
        utils::write.csv(beetle_env_codebook(env_df), env_cb_csv, row.names = FALSE, na = "")
      }
      # How the site was sampled: effort and rate by year (the table behind the
      # trend's grey years) and the dated notes, both from R/sampling_notes.R.
      sy <- site_years_for(site)
      if (is.null(sy)) sy <- tryCatch(beetle_site_years(d), error = function(e) NULL)
      # and each year's partial season, by the rule the climate card's years follow
      eby <- effort_by_year(sy, site, ps = tryCatch(beetle_partial_season(d, sy), error = function(e) NULL))
      sn <- sampling_notes_for(site, years = if (!is.null(eby)) eby$year[eby$status != "not sampled"] else NULL)
      f_eby <- file.path(tmp, "effort_by_year.csv")
      f_sn  <- file.path(tmp, "sampling_notes.csv")
      utils::write.csv(if (is.null(eby)) data.frame(note = "No effort records for this site.") else eby,
                       f_eby, row.names = FALSE, na = "")
      sn_out <- if (is.null(sn) || !nrow(sn)) data.frame(note = "No dated notes for this site.") else
        data.frame(site = sn$site, start = as.character(sn$start), end = as.character(sn$end),
                   kind = sn$kind, label = sn$label, text = sn$text,
                   source_label = sn$source_label, source_url = sn$source_url, stringsAsFactors = FALSE)
      utils::write.csv(sn_out, f_sn, row.names = FALSE, na = "")
      win <- tryCatch(as.character(as.Date(c(input$dateRange[1], input$dateRange[2]))),
                      error = function(e) c(NA, NA))
      writeLines(c(
        "NEON Ground Beetle Tracker · data export",
        "========================================",
        sprintf("Site:         %s", rv$label %||% site),
        "Data product: NEON DP1.10022.001 (Ground beetles sampled from pitfall traps)",
        sprintf("Coverage:     %s", rv$ctx %||% ""),
        sprintf("Date window:  %s to %s", win[1], win[2]),
        sprintf("Rows:         %d", nrow(out)),
        sprintf("Source:       %s", attr(d, "source") %||% "neon"),
        sprintf("Release:      %s%s; provisional records not included%s",
                if (!is.na(release_tag())) release_tag() else "NEON released data",
                if (!is.na(release_doi())) sprintf(" (%s)", release_doi()) else "",
                if (!is.na(release_through())) sprintf("; data through %s", format(release_through())) else ""),
        sprintf("Exported:     %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
        "",
        "Files",
        "-----",
        sprintf("%s.csv          catch rows plus one explicit effort row per sampled plot x bout", base),
        sprintf("%s-codebook.csv column dictionary (name, type, units, definition)", base),
        if (!is.null(env_csv)) sprintf("%s-environment.csv          co-located monthly env (precip / temp / green-up), one row per month", base) else NULL,
        if (!is.null(env_csv)) sprintf("%s-environment-codebook.csv  column dictionary for the environment table", base) else NULL,
        "effort_by_year.csv   effort and rate by year for the whole record: plots_per_bout and",
        "                     traps_per_plot (medians), bouts, plot_bouts, long_deployments,",
        "                     trapnights_all, trapnights_used, individuals_used,",
        "                     cpn_per_100_trapnights, status (ok, thin, no rate, not sampled), reason,",
        "                     partial_season, core_months_missed, season_share_missed",
        "sampling_notes.csv   dated notes for this site (design changes, gaps, measured effects),",
        "                     one sentence each with its source",
        "",
        "Method notes",
        "------------",
        "- Effort anchors come from distinct bet_fielddata trapID records with sampleCollected=Y,",
        "  including sampled plot x bouts with zero Carabidae; they are never taxon observations.",
        "- Effort-normalised catch uses all valid attempted trap-nights, without conditioning",
        "  on positive catch. Per-trap-night effort absorbs the 2018 change from 4 to 3 traps",
        "  per plot.",
        sprintf("- A plot x bout whose traps stayed open more than %d days on average", LONG_DEPLOYMENT_DAYS),
        "  (long_deployment = TRUE; the usual bout is 14 days) is left out of every rate, its",
        "  catch and its trap-nights alike. A year where such traps gave more than half the",
        "  trap-nights has no rate. A year with under half the site's median trap-nights is",
        "  thin. Both are left out of the trend fit (effort_by_year.csv, status).",
        "- A year with no ground beetle record in any trap has no rate either: the data cannot",
        "  tell traps that caught none from samples never sorted (effort_by_year.csv, reason).",
        "  Its effort rows stay in this file and in the trap-night totals, and they are left out",
        "  of every pooled rate, detection share and indicator value.",
        "- A sampled year with no bout in one or more core months (the months with trap-nights",
        "  in at least 75% of the site's years) is a partial season (effort_by_year.csv,",
        "  core_months_missed). The trend's season check leaves out every partial season. The",
        "  seasonal climate card and the Atlas feed leave out one that missed at least half the",
        "  usual season's trap-nights (season_share_missed of 0.5 or more), as well as every year",
        "  whose status is not ok.",
        "- In 2023 NEON cut sampling from 10 plots to 6, and the plots it kept can catch more",
        "  or fewer beetles than the old set, so the 2023 value is not directly comparable",
        "  with earlier years (sampling_notes.csv).",
        "- scientificName collapses subspecies and subgenus variants to the binomial; the",
        "  published name is kept in scientificName_verbatim.",
        "- scientificName reconciles parataxonomist IDs with authoritative expert IDs;",
        "  species_level flags binomial resolution (Hoekman et al. 2017, Ecosphere 8(4):e01744).",
        "- Richness / diversity / ordination / indicators use species_level == TRUE only;",
        "  total abundance keeps every beetle trapped.",
        "",
        "An educational data-exploration tool by Desert Data Labs. Not affiliated with",
        "NEON, Battelle, or the NSF.",
        "",
        sprintf("Citation: %s", release_citation()),
        "License: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/); aggregated and derived by this app."
      ), f_rm)
      zip_files <- c(f_data, f_cb, env_csv, env_cb_csv, f_eby, f_sn, f_rm)
      zip_files <- zip_files[!vapply(zip_files, is.null, logical(1))]
      ok <- tryCatch({
        utils::zip(file, files = zip_files, flags = "-j -q")
        file.exists(file) && file.size(file) > 0
      }, error = function(e) FALSE)
      if (!isTRUE(ok)) utils::write.csv(out, file, row.names = FALSE, na = "")  # last-ditch
    }
  )

  # ---- QC: data-quality review flags (site-level) -------------------------
  # Ranked "verify, not wrong" flags + the exact offending rows. Each flag is
  # clickable -> an inspector table; per-flag CSV + full QC-report CSV download.
  # Green reassurance on the clean path. Mirrors the bird/mosquito QC contract.
  qc_rx <- reactive({ d <- rv$data; req(d); beetle_qc(d) })
  qc_icon <- function(level) switch(level,
    high = "exclamation-octagon-fill", warn = "exclamation-triangle-fill",
    info = "info-circle-fill", "check-circle-fill")

  output$qcReview <- renderUI({
    d <- rv$data; req(d)
    q <- qc_rx(); qf <- q$flags
    flags_ui <- if (length(qf))
      tagList(
        div(class = "qc-flags", lapply(qf, function(f) div(
          class = paste0("qc-flag qc-flag-", f$level, " qc-flag-click"),
          role = "button", tabindex = "0",
          # Enter/Space reach this click through the one delegated keydown handler in ui.R.
          onclick = sprintf("Shiny.setInputValue('beetleQcInspect','%s',{priority:'event'})", f$key),
          bs_icon(qc_icon(f$level)),
          div(class = "qcf-body",
            div(class = "qcf-title", f$title, tags$span(class = "qcf-n", f$n)),
            div(class = "qcf-detail", f$detail)),
          tags$span(class = "qcf-go", bs_icon("chevron-right"))))),
        div(class = "qcf-hint", bs_icon("hand-index-thumb"),
            " Tap a flag to list the exact records behind it."),
        div(class = "qc-toolbar",
          downloadButton("qcReportCsv", "Download QC report (CSV)", class = "btn-outline-secondary btn-sm")),
        uiOutput("beetleQcInspector"))
    else
      div(class = "qc-flag qc-flag-ok", bs_icon("check-circle-fill"),
        div(class = "qcf-body",
          div(class = "qcf-title", "No data-quality flags for this site"),
          div(class = "qcf-detail",
            "The dominant species is native, IDs are mostly resolved to species, effort is recorded, and no single species swamps the catch. Nothing here needs a second look.")))
    div(class = "qc-review",
      p(class = "qc-lede", "Flags to verify, not errors."),
      flags_ui)
  })

  output$beetleQcInspector <- renderUI({
    key <- input$beetleQcInspect; q <- qc_rx()
    req(!is.null(key), key %in% names(q$sets))
    st <- q$sets[[key]]; req(!is.null(st), nrow(st))
    f  <- Filter(function(x) x$key == key, q$flags)[[1]]
    st <- .with_rate(st)
    show <- intersect(c("siteID", "plotID", "collectDate", "year", "taxonID",
      "scientificName", "taxonRank", "species_level", "individualCount", "trapnights",
      "traps_sampled", "days_per_trap", "cpn_per_100_trapnights"), names(st))
    head_n <- min(nrow(st), 200L); sv <- st[seq_len(head_n), show, drop = FALSE]
    div(class = "qc-inspector",
      div(class = "qci-head", bs_icon(qc_icon(f$level)),
        tags$b(sprintf(" %s \U00B7 %d record%s", f$title, f$n, if (f$n == 1) "" else "s")),
        downloadButton("qcSubsetCsv", "Download these", class = "btn-outline-secondary btn-sm qci-dl")),
      div(class = "qc-cap-scroll", tags$table(class = "inspect-tbl",
        tags$thead(tags$tr(lapply(show, tags$th))),
        tags$tbody(lapply(seq_len(nrow(sv)), function(i)
          tags$tr(lapply(show, function(cc) tags$td(format(sv[[cc]][i])))))))),
      if (nrow(st) > head_n)
        p(class = "qc-cap-note", sprintf("Showing first %d of %d. Download for the full list.", head_n, nrow(st))))
  })

  output$qcSubsetCsv <- downloadHandler(
    filename = function() sprintf("NEON-beetles_QC-%s_%s_%s.csv",
      input$beetleQcInspect %||% "flag", rv$siteCode %||% "site", format(Sys.Date(), "%Y%m%d")),
    content = function(file) {
      q <- qc_rx(); st <- q$sets[[input$beetleQcInspect]]; req(!is.null(st))
      st <- cbind(site = rv$siteCode %||% NA_character_,
                  flag = input$beetleQcInspect %||% NA_character_, .with_rate(st))
      utils::write.csv(st, file, row.names = FALSE, na = "")
    }, contentType = "text/csv")

  output$qcReportCsv <- downloadHandler(
    filename = function() sprintf("NEON-beetles_QC-report_%s_%s.csv",
      rv$siteCode %||% "site", format(Sys.Date(), "%Y%m%d")),
    content = function(file) {
      rep <- beetle_qc_report(rv$data)
      if (is.null(rep)) rep <- data.frame(note = "No data-quality flags for this site.")
      else rep <- cbind(site = rv$siteCode %||% NA_character_, .with_rate(rep))
      utils::write.csv(rep, file, row.names = FALSE, na = "")
    }, contentType = "text/csv")

  # ---- clickable member-reveals: tap a chart element -> the exact records ----
  # behind it, in a modal table, with a per-reveal CSV. Reuses the QC inspector
  # table look (.inspect-tbl). Two streams: a community bar -> that SPECIES' rows;
  # an ordination point -> that site x year community (top taxa).
  reveal_cols <- c("siteID", "plotID", "collectDate", "year", "taxonID",
    "scientificName", "taxonRank", "individualCount", "trapnights", "traps_sampled")
  records_table_ui <- function(st, cap = NULL) {
    show <- intersect(reveal_cols, names(st))
    head_n <- min(nrow(st), 200L); sv <- st[seq_len(head_n), show, drop = FALSE]
    tagList(
      if (!is.null(cap)) div(class = "reveal-intro", HTML(cap)),
      div(class = "qc-cap-scroll", tags$table(class = "inspect-tbl",
        tags$thead(tags$tr(lapply(show, tags$th))),
        tags$tbody(lapply(seq_len(nrow(sv)), function(i)
          tags$tr(lapply(show, function(cc) tags$td(format(sv[[cc]][i])))))))),
      if (nrow(st) > head_n)
        p(class = "qc-cap-note", sprintf("Showing first %d of %d. Download for the full list.", head_n, nrow(st))))
  }

  # (a) COMMUNITY BAR -> that species' records ------------------------------
  revealTaxon <- reactiveVal(NULL)
  # Wait for the raw browser event before reading event_data(). Calling
  # event_data() as the observer trigger runs before renderPlotly() has recorded
  # event_register(), which emits a misleading not-registered warning at startup.
  observeEvent(session$rootScope()$input[["plotly_click-commBar"]], {
    ev <- plotly::event_data("plotly_click", source = "commBar", priority = "event")
    sp <- ev$customdata
    d <- rv$data
    if (is.null(sp) || !length(sp) || is.na(sp) || is.null(d)) return()
    sp <- as.character(sp)[1]; revealTaxon(sp)
    st <- d[!is.na(d$scientificName) & d$scientificName == sp, , drop = FALSE]
    if (!nrow(st)) return()
    st <- st[order(st$collectDate), , drop = FALSE]
    ind <- sum(st$individualCount, na.rm = TRUE)
    nb  <- length(unique(st$collectDate)); np <- length(unique(st$plotID))
    intro <- if (is_introduced(sp))
      " This is an <b>introduced</b> European carabid here, not native fauna." else ""
    cap <- sprintf("<b><i>%s</i></b> at %s: <b>%s</b> individuals across <b>%d</b> sampling bout%s and <b>%d</b> plot%s.%s",
      htmltools::htmlEscape(sp), rv$siteCode %||% "this site", fmt_int(ind),
      nb, if (nb == 1) "" else "s", np, if (np == 1) "" else "s", intro)
    showModal(labelled_modal(label_id = "gbt-reveal-title",
      title = HTML(sprintf("\U0001FAB2 Records for <i>%s</i>", htmltools::htmlEscape(sp))),
      easyClose = TRUE, size = "l",
      footer = tagList(
        downloadButton("revealTaxonCsv", "Download (CSV)", class = "btn-outline-secondary btn-sm"),
        modalButton("Close")),
      records_table_ui(st, cap)))
  })
  output$revealTaxonCsv <- downloadHandler(
    filename = function() sprintf("NEON-beetles_%s_%s_%s.csv",
      gsub("[^A-Za-z0-9]+", "-", revealTaxon() %||% "species"),
      rv$siteCode %||% "site", format(Sys.Date(), "%Y%m%d")),
    content = function(file) {
      d <- rv$data; sp <- revealTaxon(); req(!is.null(d), !is.null(sp))
      st <- d[!is.na(d$scientificName) & d$scientificName == sp,
              intersect(reveal_cols, names(d)), drop = FALSE]
      utils::write.csv(.with_rate(st), file, row.names = FALSE, na = "")
    }, contentType = "text/csv")

  # (b) ORDINATION POINT -> that site x year community --------------------------
  # The ordination is a NATIONAL precompute (x/y/sample/site only), so member taxa
  # for an arbitrary site are not in-session. When the clicked sample is the LOADED
  # site we show its top taxa for that year from rv$data (+ CSV); otherwise we honour
  # the honesty rule and just label the site x year with a "load it to explore" note.
  revealOrd <- reactiveVal(NULL)
  observeEvent(session$rootScope()$input[["plotly_click-ordPlot"]], {
    ev <- plotly::event_data("plotly_click", source = "ordPlot", priority = "event")
    samp <- ev$customdata
    if (is.null(samp) || !length(samp) || is.na(samp)) return()
    samp <- as.character(samp)[1]; revealOrd(samp)
    parts <- strsplit(samp, "\\|")[[1]]
    scode <- parts[1]; syear <- suppressWarnings(as.integer(parts[2]))
    d <- rv$data
    loaded <- !is.null(d) && identical(scode, rv$siteCode %||% "")
    body <- if (loaded) {
      st <- d[!is.na(d$year) & d$year == syear & d$species_level %in% TRUE, , drop = FALSE]
      if (!nrow(st)) {
        div(class = "reveal-intro",
          HTML(sprintf("No species-level records for <b>%s</b> in <b>%d</b> in the loaded window.", scode, syear)))
      } else {
        ct <- stats::aggregate(individualCount ~ scientificName, st, sum)
        ct <- ct[order(-ct$individualCount), , drop = FALSE]
        cap <- sprintf("<b>%s \U00B7 %d</b> community: <b>%d</b> species-level taxa, <b>%s</b> individuals. Top taxa below.",
          scode, syear, nrow(ct), fmt_int(sum(ct$individualCount)))
        topn <- utils::head(ct, 25); names(topn) <- c("Species", "Individuals")
        tagList(div(class = "reveal-intro", HTML(cap)),
          div(class = "qc-cap-scroll", tags$table(class = "inspect-tbl",
            tags$thead(tags$tr(tags$th("Species"), tags$th("Individuals"))),
            tags$tbody(lapply(seq_len(nrow(topn)), function(i)
              tags$tr(tags$td(tags$em(topn$Species[i])), tags$td(fmt_int(topn$Individuals[i]))))))))
      }
    } else {
      div(class = "reveal-intro",
        HTML(sprintf("This point is the <b>%s \U00B7 %d</b> community. It isn't the site you have loaded, so its member taxa aren't in this session.", scode, syear)),
        div(class = "reveal-cta", bs_icon("hand-index-thumb"),
          HTML(sprintf(" Load <b>%s</b> (tap it on the map, or pick it under 'change site') to explore its community.", scode))))
    }
    showModal(labelled_modal(label_id = "gbt-reveal-title",
      title = sprintf("\U0001F4CD %s \U00B7 %s community", scode, parts[2]),
      easyClose = TRUE, size = "l",
      footer = tagList(
        if (loaded) downloadButton("revealOrdCsv", "Download (CSV)", class = "btn-outline-secondary btn-sm"),
        modalButton("Close")),
      body))
  })
  output$revealOrdCsv <- downloadHandler(
    filename = function() sprintf("NEON-beetles_community_%s_%s.csv",
      gsub("\\|", "-", revealOrd() %||% "sample"), format(Sys.Date(), "%Y%m%d")),
    content = function(file) {
      d <- rv$data; samp <- revealOrd(); req(!is.null(d), !is.null(samp))
      parts <- strsplit(samp, "\\|")[[1]]; syear <- suppressWarnings(as.integer(parts[2]))
      st <- d[!is.na(d$year) & d$year == syear & d$species_level %in% TRUE,
              intersect(reveal_cols, names(d)), drop = FALSE]
      utils::write.csv(.with_rate(st), file, row.names = FALSE, na = "")
    }, contentType = "text/csv")

  # "answer up front" banner for the Overview — the community-composition story
  output$overviewVerdict <- renderUI({
    d <- rv$data; req(d)
    ct <- ct_rx(); req(!is.null(ct), nrow(ct))
    sp <- ct[ct$species_level %in% TRUE, , drop = FALSE]
    if (!nrow(sp)) return(NULL)
    top <- sp[which.max(sp$individuals), ]
    share <- round(100 * top$individuals / sum(sp$individuals))
    cls <- if (share >= 50) "trend-flat" else "trend-up"   # one species dominating = amber, not "good"
    div(class = paste("trend-verdict", cls), bs_icon("bar-chart-line-fill"),
      span(class = "verdict-text",
        HTML(sprintf(" <b>%d</b> carabid species identified here. Most abundant: <b><i>%s</i></b>, <b>%d%%</b> of named individuals (%s).",
          nrow(sp), htmltools::htmlEscape(top$scientificName), share, rate_text(top$cpn))),
        # When the #1 species is an introduced European carabid, a clickable marker so
        # "most abundant" isn't read as intact native fauna (the caveat is behind the dot).
        if (is_introduced(top$scientificName)) introduced_marker(top$scientificName) else NULL))
  })

  # Phone-width flag for the community chart, from its steadied width. A
  # reactiveVal only invalidates when the flag flips, so resizing the window does
  # not redraw the chart. Priority 99 sets the flag after the width (100) and
  # before the chart renders, so a phone's first draw is already the narrow one.
  commNarrow <- reactiveVal(FALSE)
  observe(commNarrow(isTRUE((chart_width("commBar") %||% 1000) < 560)), priority = 99)

  output$commBar <- renderPlotly({
    d <- rv$data; req(d)
    ct <- ct_rx(); if (is.null(ct) || !nrow(ct)) return(note_plot("No community data"))
    ct <- ct[ct$species_level %in% TRUE, , drop = FALSE]   # name species, not genera
    if (!nrow(ct)) return(note_plot("No species-level identifications yet"))
    # Cap the bar list to the top species so a long tail of singletons doesn't
    # squash every bar into a hairline. The remaining species are pooled into one
    # on-figure note (they are still in the diversity metrics + the data export).
    # A phone-width chart gets fewer, thicker bars and fewer axis ticks.
    narrow <- commNarrow()
    TOPN <- if (narrow) 12L else 25L
    ct <- ct[order(dplyr::desc(ct$individuals)), , drop = FALSE]
    n_more <- max(0L, nrow(ct) - TOPN)
    more_ind <- if (n_more > 0) sum(ct$individuals[(TOPN + 1):nrow(ct)]) else 0
    ct <- utils::head(ct, TOPN)
    ct <- ct[order(ct$individuals), ]   # plotly bars: bottom = first
    # Phones: abbreviate the genus ("D. robustus") so the names leave room for the
    # bars (unless two species would share a label), and print the rate without
    # its unit; the unit moves into the note under the chart.
    ct$ylab <- ct$scientificName
    if (narrow) {
      short <- sub("^(\\S)\\S*\\s+", "\\1. ", ct$scientificName)
      clash <- short %in% short[duplicated(short)]
      ct$ylab[!clash] <- short[!clash]
    }
    # A species with no rate (all its catch is left out of the rates) says so.
    ct$lbl <- rate_text(ct$cpn, if (narrow) "" else " /100TN")
    ct$rate_hover <- rate_text(ct$cpn, none = "no rate: its catch here is left out of every rate")
    pal <- rv$pal
    cols <- unname(pal[ct$scientificName]); cols[is.na(cols)] <- DDL$forest
    # source="commBar" + customdata=~scientificName arms a click stream the server
    # observer below turns into a "records behind this species" modal + CSV.
    p <- plot_ly(ct, x = ~individuals, y = ~factor(ylab, levels = ylab),
            type = "bar", orientation = "h",
            source = "commBar", customdata = ~scientificName,
            marker = list(color = cols),
            text = ~lbl, textposition = "outside", cliponaxis = FALSE,
            hovertemplate = ~paste0("<b>", scientificName, "</b><br>",
              individuals, " individuals · ", bouts, " bouts<br>",
              rate_hover, "<br><i>click to list this species' records</i><extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::event_register("plotly_click") %>%
      plotly::layout(xaxis = c(list(title = "individuals", tickangle = 0),
                               if (narrow) list(nticks = 4)),
                     yaxis = list(title = "", automargin = TRUE),  # fits names; shrinks on phones
                     margin = list(l = 10, r = if (narrow) 44 else 92,
                                   b = if (narrow) (if (n_more > 0) 92 else 74)
                                       else if (n_more > 0) 64 else 40)) %>%
      plotly::add_annotations(text = rv$ctx, x = 1, y = 1.04, xref = "paper", yref = "paper",
        xanchor = "right", showarrow = FALSE,
        font = list(color = if (is_dark()) "#9fb0a6" else "#6b7a89", size = 11))
    note <- if (narrow)
      paste(c("Bar labels: per 100 trap-nights",
              if (n_more > 0) sprintf("+ %d more species (%s individuals)", n_more, fmt_int(more_ind))),
            collapse = "<br>")
    else if (n_more > 0)
      sprintf("+ %d more species pooled (%s individuals). All are in the Diversity tab and the data export",
              n_more, fmt_int(more_ind))
    if (!is.null(note))
      p <- p %>% plotly::add_annotations(text = note,
        x = if (narrow) 1 else 0, xanchor = if (narrow) "right" else "left",
        align = if (narrow) "right" else "left",
        y = if (narrow) -0.15 else -0.12, yanchor = if (narrow) "top" else "auto",
        xref = "paper", yref = "paper", showarrow = FALSE,
        font = list(color = if (is_dark()) "#9fb0a6" else "#6b7a89", size = if (narrow) 11 else 11.5))
    p
  })

  output$meetBeetles <- renderUI({
    d <- rv$data; req(d)
    ct <- ct_rx(); req(!is.null(ct))
    ct <- utils::head(ct[ct$species_level %in% TRUE, , drop = FALSE], 6)
    if (!nrow(ct)) return(NULL)
    cards <- lapply(seq_len(nrow(ct)), function(i) {
      sp <- ct$scientificName[i]
      div(class = "meet-card",
        div(class = "meet-ico", "\U0001FAB2"),
        div(class = "meet-body",
          div(class = "meet-name", sp,
            if (is_introduced(sp)) introduced_marker(sp) else NULL),
          div(class = "meet-stat", sprintf("%s individuals · %s",
              fmt_int(ct$individuals[i]), rate_text(ct$cpn[i]))),
          local({ b <- beetle_blurb(sp); if (!is.na(b)) div(class = "meet-blurb", b) })))
    })
    div(class = "meet-grid", cards)
  })

  # ---- detection frequency: sampled bouts with a catch (not occupancy) -------
  output$occupancyPlot <- renderPlotly({
    d <- rv$data; req(d)
    oc <- occupancy_table(d)
    if (is.null(oc) || !nrow(oc)) return(note_plot("Not enough sampled plot×bout opportunities<br>for detection frequency", "\U0001F4CD"))
    n_samp <- attr(oc, "n_samp")
    oc <- utils::head(oc, 12); oc <- oc[order(oc$occ), ]
    cols <- unname(rv$pal[oc$scientificName]); cols[is.na(cols)] <- DDL$forest
    plot_ly(oc, x = ~occ, y = ~factor(scientificName, levels = scientificName),
            type = "bar", orientation = "h", marker = list(color = cols),
            text = ~paste0(occ, "%"), textposition = "outside",
            hovertemplate = ~paste0("<b>", scientificName, "</b><br>caught in ", present,
              " of ", n_samp, " sampling bouts (", occ, "%)<extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = "% of sampled bouts detected", range = c(0, 100)),
                     yaxis = list(title = "", automargin = TRUE), margin = list(l = 10, r = 55)) %>%
      plotly::add_annotations(text = rv$ctx, x = 1, y = 1.04, xref = "paper", yref = "paper",
        xanchor = "right", showarrow = FALSE,
        font = list(color = if (is_dark()) "#9fb0a6" else "#6b7a89", size = 11))
  })

  # ---- phenology heatmap: each species' own activity window -----------------
  output$phenoHeat <- renderPlotly({
    d <- rv$data; req(d)
    pm <- phenology_matrix(d)
    if (is.null(pm)) return(note_plot("Not enough species-level catch<br>for a phenology heatmap"))
    dark <- is_dark()
    scale <- if (dark) list(c(0, "#16231d"), c(0.5, "#2e7d4e"), c(1, "#7fe0a3"))
             else      list(c(0, "#f1f7f2"), c(0.5, "#5aa873"), c(1, "#0f5325"))
    yrs <- suppressWarnings(range(d$year, na.rm = TRUE))
    # the subtitle rides ON the figure (survives a screenshot) so a pooled cell
    # is never mistaken for a single year; shading is anchored at 0 but its top
    # is per-site (this site's busiest cell), noted in the info-pop. It is the
    # chart's title, placed from the figure's own left edge (xref "container"):
    # as an annotation at the plot area's left edge it began after the species
    # names and ran 83 px off a 390 px screen. On two lines at 11 px it fits the
    # 204 px chart of a 320 px screen. plotly draws a two-line title one line
    # higher than a one-line one, so pad t = 14 keeps its top inside the figure,
    # and a top margin of 72 keeps it clear of the month labels, which a phone
    # turns upright. Title automargin is off: it moves a two-line title up again.
    sub <- if (all(is.finite(yrs)))
      sprintf("monthly avg /100 trap-nights<br>%s pooled",
              if (yrs[1] == yrs[2]) yrs[1] else paste0(yrs[1], "\U2013", yrs[2]))
      else "monthly avg /100 trap-nights"
    plot_ly(x = pm$months, y = pm$species, z = pm$z, type = "heatmap",
            colorscale = scale, zmin = 0, xgap = 1, ygap = 1,
            hovertemplate = "<b>%{y}</b><br>%{x}: %{z} per 100 trap-nights<extra></extra>",
            colorbar = list(title = list(text = "/100TN", font = list(size = 11)), thickness = 12)) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = "", side = "top", tickfont = list(size = 11)),
                     yaxis = list(title = "", automargin = TRUE, autorange = "reversed"),
                     margin = list(l = 10, t = 72),
                     title = list(text = sub, x = 0, xref = "container", xanchor = "left",
                       y = 1, yref = "container", yanchor = "top",
                       pad = list(l = 4, t = 14), font = list(size = 11, color = if (dark) "#9fb0a6" else "#6b7a89")))
  })

  # ---- rank-abundance (Whittaker): the dominance/evenness shape -------------
  output$rankAbundance <- renderPlotly({
    d <- rv$data; req(d)
    ra <- rank_abundance(d)
    ra <- if (is.null(ra)) NULL else ra[is.finite(ra$rel) & ra$rel > 0, , drop = FALSE]   # log axis drops 0/NA silently
    if (is.null(ra) || nrow(ra) < 2) return(note_plot("Too few species<br>for a rank-abundance curve"))
    col <- if (is_dark()) "#36d98a" else DDL$forest
    # per-point pin card (tap-to-pin via pincards.js): the species at this rank +
    # its share/abundance. data-tag keys the pin so duplicate taps just pulse it.
    ra$tip <- pin_card_html(
      title = ra$scientificName,
      lines = sprintf("#%d most abundant \U00B7 %s%% of named individuals (%s)",
                      ra$rank, ra$rel, fmt_int(ra$individuals)),
      tag = ra$scientificName)
    plot_ly(ra, x = ~rank, y = ~rel, type = "scatter", mode = "lines+markers",
            customdata = ~tip,
            line = list(color = col, width = 2), marker = list(color = col, size = 6),
            hovertemplate = ~paste0("#", rank, "  <b>", scientificName, "</b><br>",
              rel, "% of species-level individuals (", individuals, ")<extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = "species rank (most → least abundant)"),
                     # one tick per decade (0.01, 0.1, 1, 10, 100), not plotly's 2 and 5 minors
                     yaxis = list(title = "% of species-level individuals (log)", type = "log", dtick = 1))
  })

  # ---- Diversity ----------------------------------------------------------
  # species-level abundance vector — the input every richness metric must use
  sp_counts <- function(d) {
    ct <- community_table(d); if (is.null(ct)) return(numeric(0))
    ct$individuals[ct$species_level %in% TRUE]
  }

  # data-quality note: how much of the catch is named to species vs. higher taxa
  output$qaNote <- renderUI({
    d <- rv$data; req(d)
    qa <- attr(ct_rx(), "qa")
    # PUUM: NEON withholds some state-listed species names, so richness is a floor.
    puum <- if (identical(rv$siteCode, "PUUM"))
      " At PUUM (Hawaii) NEON reports some state-listed species only above species rank, so richness here is a floor." else ""
    if (is.null(qa) || qa$higher_taxa == 0)
      return(div(class = "qa-note qa-clean", bs_icon("patch-check-fill"),
        span(class = "verdict-text",
          HTML(sprintf(" All %d taxa here are identified to species, so richness counts are clean.%s", qa$species %||% 0, puum)))))
    div(class = "qa-note qa-flag", bs_icon("funnel-fill"), span(class = "verdict-text",
      HTML(sprintf(" Richness counts <b>%d species</b> over <b>%s individuals</b> identified to species. %d name%s not resolved to a single species (genus or family IDs, or a species-group call whose member species is already counted) cover %s individuals, %.1f%% of the catch. They are <b>excluded from richness, diversity and ordination</b> (they'd otherwise inflate the species count) but still counted in total abundance.%s <span class='qa-cite'>(NEON beetle design: Hoekman et al. 2017)</span>",
        qa$species, fmt_int(qa$ind_total - qa$ind_higher),
        qa$higher_taxa, if (qa$higher_taxa == 1) "" else "s",
        fmt_int(qa$ind_higher), qa$pct_ind_higher, puum))))
  })

  output$hillPlot <- renderPlotly({
    d <- rv$data; req(d)
    hn <- hill_numbers(sp_counts(d))
    if (is.na(hn$q0)) return(note_plot("Not enough data for diversity<br><span style='font-size:13px'>try a wider date window via change site</span>"))
    qlab <- c("q0\nrichness", "q1\ncommon", "q2\ndominant")
    cmp <- compareData()
    if (!is.null(cmp)) {                       # two-site grouped comparison
      cs <- compareSel()                       # the compared site's code
      hb <- hill_numbers(sp_counts(cmp))
      # Hill q0/q1/q2 scale with sample size and are NOT rarefied here, and the
      # compare site loads over its FULL coverage while the main site honours the
      # date window — so put each side's individuals + year span on the figure,
      # making the asymmetry visible instead of reading as a fair diversity contest.
      nA <- sum(sp_counts(d)); nB <- sum(sp_counts(cmp))
      span <- function(x) { yr <- suppressWarnings(range(x$year, na.rm = TRUE))
        if (!all(is.finite(yr))) "" else if (yr[1] == yr[2]) as.character(yr[1]) else paste0(yr[1], "\U2013", yr[2]) }
      cap <- sprintf("%s: %s ind \U00B7 %s     %s: %s ind \U00B7 %s.   Richness (q0) rises with sample size; sites are not rarefied to equal n",
        input$site, fmt_int(nA), span(d), cs, fmt_int(nB), span(cmp))
      return(plot_ly() %>%
        add_trace(x = qlab, y = c(hn$q0, hn$q1, hn$q2), type = "bar", name = input$site,
                  marker = list(color = "#36d98a"), text = round(c(hn$q0, hn$q1, hn$q2), 1),
                  textposition = "outside", cliponaxis = FALSE,
                  hovertemplate = paste0("<b>", input$site, "</b><br>%{x}: %{y:.2f}<extra></extra>")) %>%
        add_trace(x = qlab, y = c(hb$q0, hb$q1, hb$q2), type = "bar", name = cs,
                  marker = list(color = "#d98a3c"), text = round(c(hb$q0, hb$q1, hb$q2), 1),
                  textposition = "outside", cliponaxis = FALSE,
                  hovertemplate = paste0("<b>", cs, "</b><br>%{x}: %{y:.2f}<extra></extra>")) %>%
        plotly_theme() %>%
        plotly::layout(barmode = "group", xaxis = list(title = ""),
                       yaxis = list(title = "effective species"), margin = list(t = 56),
                       annotations = list(list(text = cap, x = 0, y = 1.16, xref = "paper", yref = "paper",
                         xanchor = "left", showarrow = FALSE,
                         font = list(size = 10.5, color = if (is_dark()) "#9fb0a6" else "#6b7a89")))))
    }
    df <- data.frame(q = qlab, v = c(hn$q0, hn$q1, hn$q2))
    plot_ly(df, x = ~q, y = ~v, type = "bar",
            marker = list(color = c("#36d98a", "#6ef0b0", "#a8f0cf")),
            text = ~round(v, 1), textposition = "outside", cliponaxis = FALSE,
            hovertemplate = ~paste0("%{x}: %{y:.2f} effective species<extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = ""), yaxis = list(title = "effective species"),
                     margin = list(t = 44))
  })

  output$hillNote <- renderUI({
    d <- rv$data; req(d)
    hn <- hill_numbers(sp_counts(d))
    if (is.na(hn$even)) return(NULL)
    word <- if (hn$even >= 0.6) "an even community" else if (hn$even >= 0.35)
              "a moderately uneven community" else "a community dominated by a few species"
    div(class = "hill-note", bs_icon("info-circle"),
      HTML(sprintf(" Evenness q1/q0 = <b>%.2f</b>, %s.", hn$even, word)))
  })

  # plain-English verdict banner (same pattern as the Trends banner)
  output$diversityVerdict <- renderUI({
    d <- rv$data; req(d)
    hn <- hill_numbers(sp_counts(d))
    if (is.na(hn$q0)) return(NULL)
    even_word <- if (is.na(hn$even)) "a single-species catch"
                 else if (hn$even >= 0.6) "an even community"
                 else if (hn$even >= 0.35) "a moderately uneven community"
                 else "a community dominated by a few species"
    cls <- if (is.na(hn$even) || hn$even < 0.35) "trend-flat"
           else if (hn$even >= 0.6) "trend-up" else "trend-info"
    div(class = paste("trend-verdict", cls), bs_icon("diagram-3-fill"), span(class = "verdict-text",
      HTML(sprintf(" <b>%d</b> beetle species here: q1 = <b>%.1f</b> common, q2 = <b>%.1f</b> dominant, %s.",
        as.integer(hn$q0), hn$q1, hn$q2, even_word))))
  })

  output$rarePlot <- renderPlotly({
    d <- rv$data; req(d)
    rc <- rarefaction_curve(sp_counts(d))
    if (is.null(rc)) return(note_plot("Not enough individuals to rarefy<br><span style='font-size:13px'>try a wider date window via change site</span>"))
    plot_ly() %>%
      add_trace(x = rc$n, y = rc$hi, type = "scatter", mode = "lines",
                line = list(width = 0), showlegend = FALSE, hoverinfo = "skip") %>%
      add_trace(x = rc$n, y = rc$lo, type = "scatter", mode = "lines", fill = "tonexty",
                fillcolor = "rgba(19,99,43,0.14)", line = list(width = 0),
                name = "\U00B11 SD, an independence approximation (an upper bound on the Heck et al. 1975 variance)",
                hoverinfo = "skip") %>%
      add_trace(x = rc$n, y = rc$richness, type = "scatter", mode = "lines",
                line = list(color = "#36d98a", width = 3), name = "expected species",
                hovertemplate = paste0("%{x} individuals<br>%{y:.1f} species",
                  "<br><span style='font-size:11px'>band: \U00B11 SD, an independence approximation<br>(an upper bound on the Heck et al. 1975 variance)</span><extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = "individuals sampled"),
                     yaxis = list(title = "expected species"))
  })

  output$accumPlot <- renderPlotly({
    d <- rv$data; req(d)
    ac <- accum_rx()
    if (is.null(ac)) return(note_plot("Not enough bouts for accumulation<br><span style='font-size:13px'>try a wider date window via change site</span>"))
    plot_ly() %>%
      add_trace(x = ac$bouts, y = ac$richness + ac$sd, type = "scatter", mode = "lines",
                line = list(width = 0), showlegend = FALSE, hoverinfo = "skip") %>%
      add_trace(x = ac$bouts, y = pmax(0, ac$richness - ac$sd), type = "scatter",
                mode = "lines", fill = "tonexty", fillcolor = "rgba(47,127,181,0.14)",
                line = list(width = 0), name = "±1 SD", hoverinfo = "skip") %>%
      add_trace(x = ac$bouts, y = ac$richness, type = "scatter", mode = "lines+markers",
                line = list(color = "#43b8e8", width = 3), marker = list(size = 5),
                name = "species found",
                hovertemplate = "after %{x} sampled plot-bouts<br>%{y:.1f} species<extra></extra>") %>%
      plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = "sampled plot-bouts"),
                     yaxis = list(title = "cumulative species"))
  })

  # ---- Trends (inter-annual) ----------------------------------------------
  # The site's full-record site-year table (precomputed) sets the thin and
  # unavailable flags, so they do not move with the date window.
  trend_data <- reactive({ d <- rv$data; req(d); annual_trend(d, sy = site_years_for(rv$siteCode)) })

  output$trendVerdict <- renderUI({
    t <- trend_data()
    if (is.null(t) || nrow(t) < 2) return(NULL)
    tc <- trend_call(t); n <- tc$n      # years in the fit (thin and unavailable years left out)
    slope <- attr(t, "slope"); p <- attr(t, "p"); pct <- attr(t, "pct_per_yr")
    thin_txt <- trend_thin_note(tc)
    thin_tail <- if (!is.null(thin_txt)) paste0(" ", thin_txt) else ""
    if (is.null(slope) || is.null(p) || !is.finite(slope)) {
      return(div(class = "trend-verdict trend-flat", bs_icon("dash-circle"), span(class = "verdict-text",
        HTML(sprintf(" Only %d comparable years of data, too few to fit a trend yet.%s", n, thin_tail)))))
    }
    # Under 6 years (the suite standard) a regression p-value is noise: show the
    # apparent direction but don't dress it up with a decimal.
    if (n < 6) {
      appdir <- if (slope > 0) "an apparent rise" else if (slope < 0) "an apparent decline" else "little change"
      pcttxt <- if (is.finite(pct) && abs(pct) <= 40) sprintf(" (~%+.0f%%/yr)", pct) else ""
      return(div(class = "trend-verdict trend-flat", bs_icon("dash-circle"), span(class = "verdict-text",
        HTML(sprintf(" Over %d years, catch-per-effort shows <b>%s</b>%s, but %d years is too few to test reliably; read the direction, not the decimal.%s%s",
          n, appdir, pcttxt, n,
          if (identical(attr(t, "metric_kind"), "count")) " <i>(raw counts, no effort data)</i>" else "",
          thin_tail)))))
    }
    clear <- isTRUE(tc$clear)
    dir <- if (!clear) "flat" else if (slope > 0) "up" else "down"
    icon <- switch(dir, up = "arrow-up-right-circle-fill",
                   down = "arrow-down-right-circle-fill", flat = "dash-circle")
    pcttxt <- if (is.finite(pct) && abs(pct) <= 40) sprintf(" (~%+.0f%%/yr)", pct) else ""
    raw_txt <- if (identical(attr(t, "metric_kind"), "count"))
      " <i>(raw counts; this bundle has no effort data)</i>" else ""
    # A trend is "statistically clear" only if it also holds without the 2023
    # design-break value and with partial-season years left out (trend_call(),
    # shared with the PDF report).
    body <- if (clear) {
      sprintf(" Over %d years, catch-per-effort is <b>%s</b>%s, statistically clear (%s).",
        n, if (slope > 0) "rising" else "declining", pcttxt, fmt_p(p))
    } else if (isTRUE(tc$sig_all)) {
      sprintf(" Over %d years, catch-per-effort shows <b>an apparent %s</b> (%s%s), %s.",
        n, if (slope > 0) "rise" else "decline",
        if (is.finite(pct) && abs(pct) <= 40) sprintf("~%+.0f%%/yr, ", pct) else "", fmt_p(p),
        trend_fail_clause(tc))
    } else {
      sigtxt <- if (is.finite(p)) sprintf("not statistically distinguishable from no change (%s)", fmt_p(p, 2))
                else "not statistically distinguishable from no change"
      paste0(sprintf(" Over %d years, catch-per-effort is <b>roughly flat</b>%s, %s.", n, pcttxt, sigtxt),
        if (isTRUE(tc$masked_by_2023))
          sprintf(" Without the 2023 value the series reads as %s (%s).",
            if (tc$slope_ex2023 > 0) "rising" else "declining", fmt_p(tc$p_ex2023)) else "")
    }
    # The 2023 plot cut and every other dated note sit on the chart (dashed
    # lines and bands from R/sampling_notes.R) and in "How this site was
    # sampled", not in this sentence.
    pnote <- trend_partial_note(tc)
    if (!is.null(pnote)) body <- paste0(body, " ", pnote)
    body <- paste0(body, thin_tail)
    # climate_nbsp() (R/climate.R) keeps "p = 0.028" on one line of a phone.
    # It goes here, where the sentence becomes HTML: fmt_p() and
    # trend_fail_clause() stay plain text for the PDF and the tests.
    div(class = paste("trend-verdict", paste0("trend-", dir)), bs_icon(icon), span(class = "verdict-text",
      HTML(climate_nbsp(paste0(body, raw_txt)))))
  })

  output$trendPlot <- renderPlotly({
    t <- trend_data()
    if (is.null(t) || nrow(t) < 2)
      return(note_plot("Need at least two years of data for a trend<br><span style='font-size:13px'>try a wider date window via change site</span>"))
    kind <- attr(t, "metric_kind") %||% "cpn"
    ytitle <- if (kind == "cpn") "catch per 100 trap-nights" else "individuals caught"
    site <- rv$siteCode %||% input$site %||% ""
    # the steadied width (chart_width() above) sets label rows and font size
    width <- chart_width("trendPlot") %||% 1000; narrow <- width < 560
    # One row per calendar year in range. A year with no row was not sampled, a
    # thin year keeps its value in grey, an unavailable year has no value; the
    # line joins comparable years only, so it never runs across a gap.
    g <- merge(data.frame(year = seq(min(t$year), max(t$year))), as.data.frame(t),
               by = "year", all.x = TRUE)
    thin <- g$thin %in% TRUE & is.finite(g$metric)
    main <- is.finite(g$metric) & !thin
    part <- g$partial %in% TRUE & main
    effort_line <- ifelse(is.finite(g$trapnights),
      sprintf("<br>%s beetles over %s trap-nights", fmt_int(round(g$individuals)), fmt_int(round(g$trapnights))), "")
    hov <- sprintf("<b>%d</b>: %.1f %s%s%s%s", g$year, g$metric, ytitle, effort_line,
      ifelse(part, "<br>Partial season: left out of the season check", ""),
      ifelse(thin, paste0("<br>Thin year: ", g$thin_reason, "; left out of the trend"), ""))
    tips <- pin_card_html(title = paste0(g$year, " at ", site),
      lines = sprintf("%.1f %s", g$metric, ytitle), tag = paste0("year-", g$year))
    p <- plot_ly() %>%
      add_trace(x = g$year, y = ifelse(main, g$metric, NA_real_), type = "scatter", mode = "lines",
        connectgaps = FALSE, line = list(color = "#36d98a", width = 3),
        name = "observed", showlegend = FALSE, hoverinfo = "skip")
    if (any(main))
      p <- p %>% add_trace(x = g$year[main], y = g$metric[main], type = "scatter", mode = "markers",
        name = "observed", showlegend = FALSE, customdata = tips[main], text = hov[main],
        marker = list(size = 9, color = "#36d98a", symbol = ifelse(part[main], "circle-open", "circle"),
                      line = list(color = "#36d98a", width = 2)),
        hovertemplate = "%{text}<extra></extra>")
    if (any(thin))
      p <- p %>% add_trace(x = g$year[thin], y = g$metric[thin], type = "scatter", mode = "markers",
        name = "thin year", showlegend = FALSE, customdata = tips[thin], text = hov[thin],
        marker = list(size = 9, color = "rgba(150,150,150,0.12)", symbol = "circle",
                      line = list(color = "#8c8c8c", width = 2)),
        hovertemplate = "%{text}<extra></extra>")
    pred <- attr(t, "pred")
    if (!is.null(pred) && length(pred) == nrow(t) && trend_call(t)$n >= 6) {
      p <- p %>% add_trace(x = t$year, y = pred, type = "scatter", mode = "lines", name = "trend",
        showlegend = FALSE, line = list(color = "#e0b43a", width = 2, dash = "dash"), hoverinfo = "skip")
    }
    p <- plotly_theme(p, legend = FALSE)
    # Marks from R/sampling_notes.R: a dashed line for each design change and a
    # light band for each gap or year with no rate. Labels sit above the plot in
    # as many rows as they need not to overlap; the full sentence is on hover.
    mk <- sampling_marks(site, g$year, gap_years = g$year[!main])
    shapes <- c(
      lapply(seq_len(nrow(mk$bands)), function(i) list(type = "rect", xref = "x", yref = "paper",
        x0 = mk$bands$year[i] - 0.5, x1 = mk$bands$year[i] + 0.5, y0 = 0, y1 = 1, layer = "below",
        fillcolor = "rgba(140,140,140,0.14)", line = list(width = 0))),
      lapply(seq_len(nrow(mk$lines)), function(i) list(type = "line", xref = "x", yref = "paper",
        x0 = mk$lines$x[i], x1 = mk$lines$x[i], y0 = 0, y1 = 1,
        line = list(color = "rgba(140,140,140,0.8)", width = 1.5, dash = "dash"))))
    # A band on the chart's first or last year (DSNY and OSBS 2013, no beetle
    # record) anchors its label inward, so a phone-width chart does not cut it off.
    labs <- rbind(
      if (nrow(mk$bands)) data.frame(x = mk$bands$year, label = mk$bands$label, hover = mk$bands$hover,
                                     anchor = ifelse(mk$bands$year == min(g$year), "left",
                                              ifelse(mk$bands$year == max(g$year), "right", "center")),
                                     stringsAsFactors = FALSE),
      if (nrow(mk$lines)) data.frame(x = mk$lines$x, label = mk$lines$label, hover = mk$lines$hover,
                                     anchor = ifelse(mk$lines$x > mean(range(g$year)), "right", "left"),
                                     stringsAsFactors = FALSE))
    n_rows <- 0L; notes <- list()
    if (!is.null(labs) && nrow(labs)) {
      labs <- labs[order(labs$x), , drop = FALSE]
      fs <- if (narrow) 9.5 else 10.5
      px_per_year <- max(10, (width - 90) / (diff(range(g$year)) + 1.2))
      w_years <- (nchar(labs$label) * fs * 0.56 + 8) / px_per_year
      lo <- ifelse(labs$anchor == "left", labs$x, ifelse(labs$anchor == "right", labs$x - w_years, labs$x - w_years / 2))
      hi <- lo + w_years
      row_end <- numeric(0); labs$row <- 0L
      for (i in seq_len(nrow(labs))) {
        r <- which(row_end < lo[i])[1]
        if (is.na(r)) { row_end <- c(row_end, hi[i]); r <- length(row_end) } else row_end[r] <- hi[i]
        labs$row[i] <- r - 1L
      }
      n_rows <- length(row_end)
      # The hover sentence wraps to fit the chart. A label that fits on neither
      # side of its mark is centred and kept inside the chart only when it is
      # narrower than the chart, so a phone gets shorter lines: the 13 px hover
      # text runs about 6.5 px a character, and 7 leaves a margin. A chart 440
      # px or wider keeps 60 characters, as before.
      wrap_at <- min(60L, max(24L, as.integer((width - 20) %/% 7)))
      wrap <- function(x) paste(strwrap(x, wrap_at), collapse = "<br>")
      notes <- lapply(seq_len(nrow(labs)), function(i) list(
        x = labs$x[i], xref = "x", y = 1, yref = "paper", yanchor = "bottom",
        yshift = 4 + labs$row[i] * (fs + 6), xanchor = labs$anchor[i],
        xshift = if (labs$anchor[i] == "left") 3 else if (labs$anchor[i] == "right") -3 else 0,
        text = labs$label[i], hovertext = wrap(labs$hover[i]), showarrow = FALSE,
        font = list(size = fs, color = "rgba(120,120,120,1)")))
    }
    p <- p %>% plotly::layout(
      xaxis = list(title = "", dtick = 1, range = c(min(g$year) - 0.6, max(g$year) + 0.6),
                   tickangle = if (narrow) -45 else 0),
      yaxis = list(title = ytitle, rangemode = "tozero"),
      margin = list(l = 55, r = 30, b = if (narrow) 56 else 46,
                    t = 12 + n_rows * (if (narrow) 15.5 else 16.5)))
    # Append to the built figure: a second layout(shapes = ...) call does not
    # reliably extend an earlier one.
    p <- plotly::plotly_build(p)
    p$x$layout$shapes <- c(p$x$layout$shapes %||% list(), shapes)
    p$x$layout$annotations <- c(p$x$layout$annotations %||% list(), notes)
    p
  })

  # ---- Seasonality --------------------------------------------------------
  # ---- environmental overlays (which driver does beetle activity track?) ----
  output$hasEnv <- reactive({ e <- rv$env; !is.null(e) && nrow(e) > 0 && length(env_layer_choices(e)) > 1 })
  outputOptions(output, "hasEnv", suspendWhenHidden = FALSE)

  output$envSourceNote <- renderUI({
    e <- rv$env; if (is.null(e)) return(NULL)
    if (identical(attr(e, "source") %||% "neon", "demo"))
      div(class = "env-source env-demo", bs_icon("exclamation-triangle"),
          HTML(" Illustrative <b>demo</b> environment, not real NEON values."))
    else {
      no_rain <- !"precip_mm" %in% names(e) ||
        all(is.na(suppressWarnings(as.numeric(e$precip_mm))))
      div(class = "env-source env-real", bs_icon("patch-check"),
          HTML(" Co-located NEON env products for this site (precip / air temperature / plant phenology)."),
          if (no_rain) tags$div("Rainfall is not available for this site in the bundled environment data."))
    }
  })

  output$envDriverRank <- renderPlotly({
    d <- rv$data; e <- rv$env; req(d, !is.null(e))
    rk <- env_rank()
    if (is.null(rk) || !nrow(rk)) return(note_plot("Not enough overlapping months<br>to rank drivers here", "\U0001F326"))
    rk <- rk[order(abs(rk$r)), ]
    cols <- vapply(seq_len(nrow(rk)), function(i) ec_corr_color(rk$layer[i], rk$r[i], is_dark()), character(1))
    # customdata=~layer + source="envrank" so a bar click can drive the overlay to
    # THAT driver (the observeEvent below snaps envLayer, whose own cascade then
    # snaps envLag to the driver's best lag). event_register arms the click stream.
    plot_ly(rk, x = ~r, y = ~factor(label, levels = label), type = "bar", orientation = "h",
            source = "envrank", customdata = ~layer,
            marker = list(color = cols),
            text = ~sprintf("r=%.2f · lag %d", r, lag), textposition = "outside",
            hovertemplate = ~paste0("<b>", label, "</b><br>r = ", r, " at ", lag,
              "-mo lag<br>n = ", n, " months<br><i>click to overlay this driver</i><extra></extra>")) %>%
      plotly_theme(legend = FALSE) %>%
      plotly::event_register("plotly_click") %>%
      plotly::layout(xaxis = list(title = "deseasonalized correlation r (−1…+1)", range = c(-1, 1), zeroline = TRUE),
                     yaxis = list(title = "", automargin = TRUE), margin = list(l = 10, r = 78))
  })

  # Clicking a driver bar drives the headline + overlay to THAT driver (BE2). The
  # envLayer cascade above (ignoreInit) then snaps envLag to its best lag, and we
  # pop open the advanced overlay <details> so the user sees the curve appear.
  observeEvent(session$rootScope()$input[["plotly_click-envrank"]], {
    ev <- plotly::event_data("plotly_click", source = "envrank", priority = "event")
    k <- ev$customdata
    if (!is.null(k) && length(k) && !is.na(k) && nzchar(k)) {
      updateSelectInput(session, "envLayer", selected = k)
      shinyjs::runjs("var d=document.querySelector('.env-overlay-details'); if(d) d.open=true;")
    }
  })

  # switching the overlay driver snaps the lag slider to THAT driver's best match
  # (the slider still lets you explore any other lag). ignoreInit so it doesn't
  # fight load_site's initial best-driver default.
  observeEvent(input$envLayer, {
    if (is.null(input$envLayer) || input$envLayer == "none" || is.null(rv$env)) return()
    sc <- tryCatch(env_corr_scan(rv$data, rv$env, input$envLayer), error = function(e) NULL)
    updateSliderInput(session, "envLag", value = if (!is.null(sc) && !is.na(sc$lag)) as.integer(sc$lag) else 0L)
  }, ignoreInit = TRUE)

  # The env overlay only renders on the POOLED activity curve (the per-species
  # branch has no second axis), so when "Split by species" is ticked, grey out
  # the driver picker and say why — instead of the line vanishing with the picker
  # still active, which reads as a bug.
  observeEvent(input$seasonBySpecies, {
    if (isTRUE(input$seasonBySpecies)) shinyjs::disable("envLayer") else shinyjs::enable("envLayer")
  })
  output$envSplitNote <- renderUI({
    if (!isTRUE(input$seasonBySpecies)) return(NULL)
    div(class = "env-lag-hint", style = "margin-top:4px;",
        bs_icon("info-circle"), " Overlay pauses while ", tags$b("Split by species"),
        " is on. Untick it to compare a driver on the pooled curve.")
  })

  # styled "answer up front" — eyebrow · hero sentence + hero r-value · metadata
  # (same .ec design as the Small Mammal Tracker: strength drives the rail + verdict
  # word, SIGN drives the r-value colour + arrow + more/fewer, on separate channels).
  output$envCorrNote <- renderUI({
    rk <- env_rank(); if (is.null(rk) || !nrow(rk)) return(NULL)
    e <- rv$env; pv <- env_pval()
    top <- rk[1, ]
    strength <- abs(top$r); pos <- top$r >= 0; dir <- if (pos) "more" else "fewer"
    # Gate the loud verdict word on the permutation p: the strongest correlation
    # out of the whole driver x lag dredge earns "Strong/Moderate" only when it
    # beats chance alignment. p >= 0.05 -> demote to "Apparent" however big |r| is.
    not_sig <- !is.null(pv) && is.finite(pv$p) && pv$p >= 0.05
    if (not_sig) { slabel <- "Apparent"; rail <- "rail-weak" }
    else {
      rail <- if (strength >= 0.6) "rail-strong" else if (strength >= 0.35) "rail-mod" else "rail-weak"
      slabel <- if (strength >= 0.6) "Strong" else if (strength >= 0.35) "Moderate"
                else if (strength >= 0.2) "Weak" else "Negligible"
    }
    glyph <- if (pos) "arrow-up-right" else "arrow-down-right"
    demo <- identical(attr(e, "source") %||% "neon", "demo")
    n_search <- if (!is.null(pv)) pv$n_search else nrow(rk) * 13L
    ptxt <- if (!is.null(pv) && is.finite(pv$p)) {
      if (pv$p < 0.01) "p < 0.01" else sprintf("p = %.2f", pv$p)
    } else NULL
    div(class = paste("ec", rail),
      style = sprintf("--ec-driver-hue:%s;", ENV_LAYERS[[top$layer]]$color %||% "#8a97a8"),
      div(class = "ec-eyebrow", bs_icon("graph-up-arrow"), tags$span("environmental tracking"),
        if (demo) tags$span(class = "ec-demo", "demo overlay") else NULL),
      div(class = "ec-hero",
        div(class = "ec-hero-text",
          tags$span(class = "ec-strength", slabel), " link with ",
          tags$span(class = "ec-driver", tolower(top$label))),
        div(class = paste("ec-rvalue", if (pos) "ec-sgn-pos" else "ec-sgn-neg"),
          title = "correlation coefficient, -1 to +1; see the (i) above for what it means",
          bs_icon(glyph), HTML(sprintf("r&nbsp;%+.2f", top$r)))),
      div(class = "ec-foot",
        tags$span(class = "ec-meta", bs_icon("clock-history"),
          if (top$lag == 0) "same-month signal" else HTML(sprintf("<b>%d-mo</b> lead", top$lag))),
        tags$span(class = "ec-meta-dot"),
        tags$span(class = "ec-meta", bs_icon("calendar3"), HTML(sprintf("<b>%d</b> months matched", top$n))),
        tags$span(class = "ec-meta-dot"),
        tags$span(class = "ec-meta", bs_icon("search"),
          HTML(climate_nbsp(sprintf("best of <b>%d</b> driver\U00D7lag%s", n_search,
            if (!is.null(ptxt)) paste0(" \U00B7 ", ptxt) else "")))),
        tags$span(class = paste("ec-meta ec-dir", if (pos) "ec-sgn-pos" else "ec-sgn-neg"),
          HTML(sprintf("higher \U2192 <b>%s</b> beetles", dir)))))
  })

  # The honest-note popover body (Cara), rendered dynamically so it quotes THIS
  # site's actual dredge (driver, r, lag, p, n) and biome-conditions the noise
  # paragraph + the lag critique. A hardcoded SRER note would misreport at a
  # temperate site where the dredge lands on a different driver / lag.
  output$envHonestNote <- renderUI({
    rk <- env_rank(); if (is.null(rk) || !nrow(rk))
      return(p("Load a site with co-located climate to see this read."))
    pv <- env_pval(); top <- rk[1, ]
    drv <- tolower(top$label); rtxt <- sprintf("%+.2f", top$r)
    nser <- if (!is.null(pv)) pv$n_search else nrow(rk) * 13L
    nmo <- top$n; lag <- top$lag
    p_ok <- !is.null(pv) && is.finite(pv$p); not_sig <- p_ok && pv$p >= 0.05
    pct <- if (p_ok) round(pv$p * 100) else NA_integer_
    d <- rv$data
    site_code <- rv$siteCode %||% (if (!is.null(d) && "siteID" %in% names(d)) {
      sx <- d$siteID[!is.na(d$siteID)]; if (length(sx)) names(sort(table(sx), decreasing = TRUE))[1] else NULL
    } else NULL)
    # dry settings, by the site's climate setting (R/climate.R), not a site list
    st <- if (!is.null(site_code) && !is.null(CLIM)) climate_setting(CLIM, site_code) else NULL
    water <- !is.null(st) && st$setting %in% c("monsoon_desert", "cold_desert", "mediterranean")

    # climate_nbsp() keeps "r = +0.45" and "p = 0.59" on one line of the
    # popover, which is 276 px wide on a phone.
    luck <- if (!p_ok)
      tagList(tags$b("Too few years to run the luck check."),
        climate_nbsp(sprintf(" The match (r = %s on %s) is the best of %d driver-and-lag combinations over only %d months, too short to shuffle-test. With a search this wide and a series this short, the strongest line-up is very likely chance, so treat it as a lead, not a result.",
          rtxt, drv, nser, nmo)))
    else if (not_sig)
      tagList(tags$b("The luck check did not pass."),
        climate_nbsp(sprintf(" The match (r = %s on %s) is the best of %d driver-and-lag combinations over just %d overlapping months. When you look %d times, your best look is usually large by chance. The shuffle test agrees: random reshuffles beat this match about %d times in 100 (p = %.2f). So this is most likely noise, which is why we label it Apparent, not real.",
          rtxt, drv, nser, nmo, nser, pct, pv$p)))
    else
      tagList(tags$b("It cleared the luck check, but stay cautious."),
        climate_nbsp(sprintf(" The match (r = %s on %s) beat the shuffle test (p = %.2f), uncommon for the best of %d driver-and-lag combinations. Over only %d months, even a real-looking link can ride on a couple of big years, so treat it as a lead to confirm, not a settled driver.",
          rtxt, drv, pv$p, nser, nmo)))

    lagp <- if (lag >= 3)
      tagList(tags$b(sprintf("A %d-month lag does not fit beetle biology.", lag)),
        " What a pitfall trap counts is activity, how much beetles walk, not how many there are. Warm, moist nights get beetles moving the same night, so any real weather effect should show up fast, within a month or so, not most of a year later. A delay this long has no carabid mechanism behind it; it is usually just the lag where two wandering lines happened to cross.")
    else
      tagList(tags$b("Remember what a pitfall trap measures."),
        sprintf(" It counts activity, how much beetles walk, not how many there are, so warm, moist conditions can lift the catch just by getting beetles moving. The %s lag here is at least biologically plausible, but read it as movement plus abundance, not a clean population signal.",
          if (lag == 0) "same-month" else sprintf("%d-month", lag)))

    noisep <- if (water)
      tagList(tags$b("And monsoon storms can wash the signal out, literally."),
        " Heavy rain floods and overflows the trap cups, so specimens float out and catch is lost; it also dilutes the preservative and can knock traps around. The rainiest months are the months with the least reliable catch, so a true short-lag rain effect gets buried by lost samples. Many desert ground beetles are also spring or night active, only loosely tied to the peak summer rains.")
    else
      tagList(tags$b("And the catch itself carries noise."),
        " Storms, flooding, and trap disturbance cost samples in the wettest stretches, bout timing varies year to year, and many carabids are seasonal or night active, so the months with the strongest weather are often the months with the least reliable catch.")

    tagList(
      p("This panel hunts through dozens of driver-and-lag combinations and shows you the strongest match it finds. That is a fishing expedition, not a test, so treat the headline gently."),
      p(luck), p(lagp), p(noisep),
      p(tags$b("Read this panel as a place to generate ideas, not proof that weather drives beetle activity."),
        if (water) " The next step is a within-season look at the monsoon months, not a longer lag."
        else " The next step is a within-season look, not a longer lag."))
  })

  # The DEMOTED dredge block (BE4): the static #envDredgeBlock in ui.R holds the
  # headline (envCorrNote) + bars (envDriverRank) below the prior-first seasonal
  # read, already framed by the "exploratory best-of-N" eyebrow + honest popover.
  # Here we (a) fill the sub-label and (b) DIM the whole block when the permutation
  # isn't significant, so a reader can't mistake a big grey r for a finding. We use
  # the SAME not_sig gate (env_pval, p >= 0.05) the headline already uses — env_corr_pvalue
  # and the permutation null are untouched.
  env_dredge_notsig <- reactive({
    pv <- env_pval()
    !is.null(pv) && is.finite(pv$p) && pv$p >= 0.05
  })
  observe({
    rk <- env_rank()
    shinyjs::toggleClass("envDredgeBlock", "env-dredge-muted",
                         condition = !is.null(rk) && nrow(rk) > 0 && isTRUE(env_dredge_notsig()))
  })
  # Search size for the eyebrow and sub-label: the permutation's own n_search,
  # else drivers x 13 lags. It varies by site (fewer drivers where a layer is thin).
  env_n_search <- reactive({
    pv <- env_pval(); rk <- env_rank()
    if (!is.null(pv) && is.finite(pv$n_search %||% NA_real_)) as.integer(pv$n_search)
    else if (!is.null(rk) && nrow(rk)) nrow(rk) * 13L else NA_integer_
  })
  output$envDredgeEyebrow <- renderUI({
    ns <- env_n_search()
    tags$span(class = "env-dredge-eyebrow", bs_icon("search"),
      if (is.finite(ns)) sprintf(" Exploratory best-of-%d driver search", ns)
      else " Exploratory driver search")
  })
  output$envDredgeSub <- renderUI({
    rk <- env_rank(); if (is.null(rk) || !nrow(rk)) return(NULL)
    # climate_nbsp() keeps "p ≥ 0.05" on one line of a phone (it split at 390 px).
    if (isTRUE(env_dredge_notsig()))
      div(class = "env-dredge-sub env-dredge-sub-muted",
          bs_icon("exclamation-triangle"),
          climate_nbsp(" This search did not beat chance (shuffle test p \U2265 0.05), so the match below is most likely noise, dimmed here as a reminder."))
    else
      div(class = "env-dredge-sub",
          bs_icon("info-circle"),
          sprintf(" A best-of-%d driver \U00D7 lag search. Strongest match shown, so read it as a lead to chase, not a result.",
                  env_n_search()))
  })

  # ---- The site's stated climate driver (R/climate.R) -------------------------
  # The driver comes from the site's climate setting through the stated table
  # (data/driver_priors.csv), never from a search for the best correlation. The
  # response is this app's yearly catch per 100 trap-nights with thin years removed, the
  # same series the Atlas reads; the weather is Daymet, complete for 1991 on.
  clim_site <- reactive({
    d <- rv$data; if (is.null(d)) return(NULL)
    rv$siteCode %||% (if ("siteID" %in% names(d)) {
      sx <- d$siteID[!is.na(d$siteID)]; if (length(sx)) names(sort(table(sx), decreasing = TRUE))[1] else NULL
    } else NULL)
  })
  clim_feed <- reactive({
    s <- clim_site(); if (is.null(s) || is.null(CLIM_FEED)) return(NULL)
    f <- CLIM_FEED[CLIM_FEED$site == s, , drop = FALSE]
    if (nrow(f)) f[order(f$year), , drop = FALSE] else NULL
  })
  clim_test <- reactive({
    s <- clim_site(); f <- clim_feed()
    if (is.null(s) || is.null(f) || is.null(CLIM)) return(NULL)
    y <- f[!f$thin & is.finite(f$value), c("year", "value"), drop = FALSE]
    tryCatch(climate_driver_test(CLIM, s, "beetle_activity", y, explore = CLIM_EXPLORE), error = function(e) NULL)
  })
  clim_lines <- reactive(climate_card_lines(clim_test(), "Beetle catch rate", "ground beetles"))

  output$climateDriver <- renderUI({
    ln <- clim_lines(); if (is.null(ln)) return(NULL)
    rail <- switch(ln$tier %||% "none", supported = "rail-strong", suggestive = "rail-mod", "rail-weak")
    div(class = paste("ec ec-climate", rail),
      div(class = "ec-eyebrow", bs_icon("cloud-sun"), tags$span("this site's climate driver")),
      div(class = "ec-clim-line ec-clim-setting", climate_nbsp(ln$setting)),
      if (!is.null(ln$driver)) div(class = "ec-clim-line ec-clim-driver", climate_nbsp(ln$driver)),
      if (!is.null(ln$caveat)) div(class = "ec-clim-line ec-clim-caveat", climate_nbsp(ln$caveat)),
      div(class = "ec-clim-more",
        actionLink("climDetail", "Why this driver, and the years behind it")))
  })

  # the driver and response paired by year, for the scatter and the context line
  clim_pairs <- reactive({
    t <- clim_test(); f <- clim_feed(); s <- clim_site()
    if (is.null(t) || is.null(t$links) || is.null(f)) return(NULL)
    L <- t$links[t$links$role == "lead", , drop = FALSE]; if (!nrow(L)) return(NULL)
    y <- f[!f$thin & is.finite(f$value), c("year", "value"), drop = FALSE]
    m <- climate_pairs(climate_driver_series(CLIM, s, L$driver[1]), y, L$lag[1])
    if (is.null(m) || !nrow(m)) return(NULL)
    list(m = m, L = L[1, ], unit = climate_driver_words(CLIM, s, L$driver[1])$unit)
  })

  output$climScatter <- renderPlotly({
    cp <- clim_pairs()
    if (is.null(cp)) return(note_plot("No paired years yet", "\U0001F326"))
    m <- cp$m; L <- cp$L
    xlab <- sprintf("%s (%s)", L$label, cp$unit)   # the lag is in the note under the chart
    m$pos <- label_positions(m$x, m$y)   # close points put their years on different sides
    p <- plot_ly(m, x = ~x, y = ~y, type = "scatter", mode = "markers+text", text = ~response_year,
                 textposition = ~pos, textfont = list(size = 11), cliponaxis = FALSE,
                 marker = list(size = 9, color = "#2f7fbf"),
                 hovertemplate = paste0("%{text}<br>", L$label, ": %{x:.0f} ", cp$unit,
                                        "<br>catch per 100 trap-nights: %{y:.1f}<extra></extra>"))
    if (nrow(m) >= 6 && is.finite(L$r)) {
      fit <- stats::lm(y ~ x, data = m); xs <- range(m$x)
      p <- add_lines(p, x = xs, y = as.numeric(stats::predict(fit, data.frame(x = xs))), inherit = FALSE,
                     line = list(color = "#8a97a8", dash = "dash", width = 1.5), hoverinfo = "skip")
    }
    layout(p, showlegend = FALSE, margin = list(t = 18, r = 12),
           xaxis = list(title = xlab, zeroline = FALSE),
           yaxis = list(title = "Beetles per 100 trap-nights", zeroline = FALSE, rangemode = "tozero")) |>
      config(displayModeBar = FALSE)
  })

  observeEvent(input$climDetail, {
    t <- clim_test(); ln <- clim_lines(); f <- clim_feed(); s <- clim_site()
    if (is.null(t) || is.null(ln)) return()
    pri <- t$priors; lead <- pri[pri$tier == "lead", , drop = FALSE]
    why_row <- if (nrow(lead)) lead[1, ] else if (!is.null(t$none)) as.data.frame(t$none, stringsAsFactors = FALSE) else NULL
    src <- if (!is.null(why_row) && nzchar(why_row$source_label %||% "")) {
      word <- if (identical(why_row$basis, "published study")) "Source: " else "Related: "
      lab <- htmltools::htmlEscape(why_row$source_label)
      HTML(paste0(word, if (nzchar(why_row$source_url %||% ""))
        sprintf("<a href='%s' target='_blank' rel='noopener'>%s</a>", htmltools::htmlEscape(why_row$source_url, attribute = TRUE), lab)
        else lab, "."))
    }
    cp <- clim_pairs()
    context <- if (!is.null(cp)) {
      m <- cp$m; yrs <- m$response_year - cp$L$lag
      pick <- unique(c(yrs[which.min(m$x)], yrs[which.max(m$x)]))
      words <- vapply(pick, function(yr) sprintf("%d: %s", yr,
        climate_rank_words(CLIM, s, cp$L$driver, yr) %||% ""), "")
      tags$p(class = "clim-context", climate_nbsp(paste0(paste(words, collapse = "; "), ".")))
    }
    links <- t$links
    tab <- if (!is.null(links) && nrow(links)) {
      fmt_r <- function(r) ifelse(is.finite(r), sprintf("%+.2f", r), "")
      fmt_p <- function(p) ifelse(is.finite(p), ifelse(p < 0.001, "under 0.001", formatC(p, format = "f", digits = 2)), "")
      role <- c(lead = "Expected main driver", second = "Second stated driver", explore = "Also tried")[links$role]
      tags$table(class = "table table-sm clim-table",
        tags$thead(tags$tr(tags$th("Driver"), tags$th("Role"), tags$th("Lag, years"), tags$th("Pairs"),
                           tags$th("r"), tags$th("Corrected p"))),
        tags$tbody(lapply(seq_len(nrow(links)), function(i) tags$tr(
          tags$td(links$label[i]), tags$td(unname(role[i])), tags$td(links$lag[i]), tags$td(links$n[i]),
          tags$td(if (links$n[i] >= 6) fmt_r(links$r[i]) else ""),
          tags$td(if (links$n[i] >= 6) fmt_p(links$p_adj[i]) else "")))))
    }
    thin <- if (!is.null(f)) f[f$thin, , drop = FALSE] else NULL
    # A year left out for having no beetle record (NO_RECORD_REASON) was not
    # thinly sampled, so the heading then says only that the years were left out.
    sy_c <- site_years_for(s)
    thin_head <- if (!is.null(sy_c) && any(sy_c$unavailable_why %in% "no_record" & sy_c$year %in% thin$year))
      "Years left out. " else "Years left out for thin sampling. "
    showModal(modalDialog(
      title = HTML(sprintf("This site's climate driver <span class='si-code'>(%s)</span>", htmltools::htmlEscape(s))),
      easyClose = TRUE, size = "l", footer = modalButton("Close"),
      tags$p(tags$b(climate_nbsp(ln$setting))),
      if (!is.null(why_row)) tags$p(tags$b("Why this driver. "), paste0(sub("\\.$", "", why_row$reason), ". "), src),
      if (!is.null(cp)) tagList(
        plotlyOutput("climScatter", height = "320px"),
        tags$p(class = "clim-note",
          if (nrow(cp$m) < 6) sprintf("%d of 6 %s so far.", nrow(cp$m), if (cp$L$lag == 0L) "years" else "year-pairs")
          else if (cp$L$lag == 1L) "Each point is one trapping year, labelled with that year and set against the season the year before. The dashed line is a straight-line fit."
          else "Each point is one trapping year, labelled with that year. The dashed line is a straight-line fit."),
        context),
      if (!is.null(tab)) tagList(
        tags$p(class = "clim-note", tags$b("Every driver tried on this card. "),
               "Only the expected main driver can be called supported; the others can say no more than suggestive. ",
               "The corrected p counts all of them."),
        div(class = "clim-table-wrap", tab)),
      if (!is.null(thin) && nrow(thin)) tags$p(class = "clim-note", tags$b(thin_head),
        paste0(paste(sprintf("%d (%s)", thin$year, sub("^thin: ", "", thin$note)), collapse = "; "), ".")),
      tags$p(class = "clim-note", tags$b("Where the weather comes from. "),
        HTML(sprintf(paste0("Seasonal rain and temperature are from <a href='%s' target='_blank' rel='noopener'>Daymet v4 R1</a>, ",
          "daily 1 km estimates at the site's coordinates for %d to %d. NEON's own gauge and sensors stay on the monthly ",
          "overlay below; the gauge has gaps that would drop whole seasons."),
          htmltools::htmlEscape(CLIM$meta$doi, attribute = TRUE), CLIM$meta$years[1], CLIM$meta$years[2])))))
  })


  output$envScatter <- renderPlotly({
    d <- rv$data; e <- rv$env; req(d, !is.null(e))
    layer <- input$envLayer
    if (is.null(layer) || layer == "none") return(note_plot("Pick a driver above<br>to see the response", "\U0001F326"))
    lag <- envLag_d() %||% 0
    pts <- env_response_points(d, e, layer, lag)
    if (is.null(pts) || nrow(pts) < 3) return(note_plot("Not enough matched months<br>at this lag"))
    meta <- ENV_LAYERS[[layer]]; col <- if (is_dark()) "#36d98a" else DDL$forest
    p <- plot_ly(pts, x = ~value, y = ~cpue, type = "scatter", mode = "markers",
            marker = list(color = meta$color, size = 9, line = list(color = "#fff", width = 1)),
            hovertemplate = ~paste0("%{x} ", meta$unit, " · %{y:.1f} /100TN<br>", format(date, "%b %Y"), "<extra></extra>"))
    # fit only when there's enough signal: >=8 months AND |r|>=0.2. Guard the cor()
    # against a constant driver (sd 0 -> cor NA -> if(NA) would crash the chart).
    rr <- if (stats::sd(pts$value) > 0 && stats::sd(pts$cpue) > 0)
            abs(suppressWarnings(stats::cor(pts$value, pts$cpue))) else NA_real_
    if (nrow(pts) >= 8 && is.finite(rr) && rr >= 0.2) {
      fit <- stats::lm(cpue ~ value, pts); xr <- range(pts$value)
      yy <- stats::predict(fit, newdata = data.frame(value = xr))
      p <- p %>% add_trace(x = xr, y = yy, type = "scatter", mode = "lines", inherit = FALSE,
        line = list(color = col, width = 2, dash = "dash"), hoverinfo = "skip", showlegend = FALSE)
    }
    p %>% plotly_theme(legend = FALSE) %>%
      plotly::layout(xaxis = list(title = sprintf("%s (%s, lag %d mo)", meta$label, meta$unit, lag)),
                     yaxis = list(title = "catch per 100 trap-nights"))
  })

  output$seasonPlot <- renderPlotly({
    d <- rv$data; req(d)
    cmp <- compareData()
    if (!is.null(cmp)) {                       # contrast two sites' activity curves
      cs <- compareSel()                       # the compared site's code
      sA <- seasonality(d, by_species = FALSE)
      sB <- seasonality(cmp, by_species = FALSE)
      if ((is.null(sA) || !nrow(sA)) && (is.null(sB) || !nrow(sB)))
        return(note_plot("No seasonal data<br><span style='font-size:13px'>try a wider date window via change site</span>"))
      p <- plot_ly()
      if (!is.null(sA) && nrow(sA)) {
        tipA <- pin_card_html(title = paste0(input$site, " \U00B7 ", month.name[sA$mon]),
          lines = sprintf("%.1f per 100 trap-nights", sA$cpn), tag = paste0("A-", sA$mon))
        p <- p %>% add_trace(x = month.abb[sA$mon], y = sA$cpn, type = "scatter",
          mode = "lines+markers", name = input$site, customdata = tipA,
          line = list(color = "#36d98a", width = 3), marker = list(size = 7, color = "#36d98a"),
          hovertemplate = paste0("<b>", input$site, "</b><br>%{x}: %{y:.1f} /100TN<extra></extra>"))
      }
      if (!is.null(sB) && nrow(sB)) {
        tipB <- pin_card_html(title = paste0(cs, " \U00B7 ", month.name[sB$mon]),
          lines = sprintf("%.1f per 100 trap-nights", sB$cpn), tag = paste0("B-", sB$mon))
        p <- p %>% add_trace(x = month.abb[sB$mon], y = sB$cpn, type = "scatter",
          mode = "lines+markers", name = cs, customdata = tipB,
          line = list(color = "#d98a3c", width = 3, dash = "dot"), marker = list(size = 7, color = "#d98a3c"),
          hovertemplate = paste0("<b>", cs, "</b><br>%{x}: %{y:.1f} /100TN<extra></extra>"))
      }
      return(plotly_theme(p) %>% plotly::layout(
        xaxis = list(title = "", categoryorder = "array", categoryarray = month.abb),
        yaxis = list(title = "catch per 100 trap-nights")))
    }
    if (isTRUE(input$seasonBySpecies)) {
      s <- seasonality(d, by_species = TRUE)
      if (is.null(s) || !nrow(s)) return(note_plot("No seasonal data<br><span style='font-size:13px'>try a wider date window via change site</span>"))
      pal <- rv$pal; p <- plot_ly()
      for (sp in unique(s$scientificName)) {
        ss <- s[s$scientificName == sp, ]
        ss_tip <- pin_card_html(
          title = sp,
          lines = sprintf("%s: %.1f per 100 trap-nights", month.name[ss$mon], ss$cpn),
          tag = paste0(sp, "-", ss$mon))
        p <- p %>% add_trace(x = month.abb[ss$mon], y = ss$cpn, type = "scatter",
          mode = "lines+markers", name = sp, customdata = ss_tip,
          line = list(color = pal[[sp]] %||% "#36d98a", width = 2),
          marker = list(size = 6, color = pal[[sp]] %||% "#36d98a"),
          hovertemplate = paste0("<b>", sp, "</b><br>%{x}: %{y:.1f} /100TN<extra></extra>"))
      }
      return(plotly_theme(p) %>% plotly::layout(
        xaxis = list(title = "", categoryorder = "array", categoryarray = month.abb),
        yaxis = list(title = "catch per 100 trap-nights")))
    }
    s <- seasonality(d, by_species = FALSE)
    if (is.null(s) || !nrow(s)) return(note_plot("No seasonal data<br><span style='font-size:13px'>try a wider date window via change site</span>"))
    s_tip <- pin_card_html(
      title = paste0(month.name[s$mon], " activity"),
      lines = sprintf("%.1f beetles per 100 trap-nights, pooled across all ground beetles at %s",
                      s$cpn, input$site %||% "this site"),
      tag = paste0("season-", s$mon))
    p <- plot_ly(x = month.abb[s$mon], y = s$cpn, type = "scatter", mode = "lines+markers",
            name = "all ground beetles", fill = "tozeroy", fillcolor = "rgba(19,99,43,0.16)",
            customdata = s_tip,
            line = list(color = "#36d98a", width = 3), marker = list(size = 7, color = "#36d98a"),
            hovertemplate = "%{x}: %{y:.1f} per 100 trap-nights<extra></extra>")
    # optional environmental overlay (calendar-month climatology) on a right axis
    layer <- input$envLayer; has_ov <- !is.null(layer) && layer != "none" && !is.null(rv$env)
    if (has_ov) {
      lag <- envLag_d() %||% 0
      clim <- env_climatology(rv$env, layer, lag); meta <- ENV_LAYERS[[layer]]
      if (!is.null(clim) && nrow(clim)) {
        nm <- meta$label; if (lag != 0L) nm <- sprintf("%s · lag %d mo", nm, as.integer(lag))
        hov <- paste0(meta$label, "<br>%{x}: %{y} ", meta$unit, "<extra></extra>")
        # inherit = FALSE: don't pick up the base activity trace's fill/markers
        # (a default-inherited fill = "tozeroy" was the bug that filled the temp line).
        if (isTRUE(meta$fillable)) {       # non-negative driver: fill the area to zero
          p <- p %>% add_trace(x = month.abb[clim$mon], y = clim$value, yaxis = "y2", type = "scatter",
            mode = "lines", fill = "tozeroy", name = nm, inherit = FALSE,
            line = list(color = meta$color, width = 1.6, shape = "spline"),
            fillcolor = paste0(meta$color, "1f"), hovertemplate = hov)
        } else {                            # can go negative (temperature): plain line, no fill
          p <- p %>% add_trace(x = month.abb[clim$mon], y = clim$value, yaxis = "y2", type = "scatter",
            mode = "lines", name = nm, fill = "none", inherit = FALSE,
            line = list(color = meta$color, width = 2.2, shape = "spline"), hovertemplate = hov)
        }
      } else has_ov <- FALSE
    }
    p %>% plotly_theme(legend = TRUE) %>%
      plotly::layout(xaxis = list(title = "", categoryorder = "array", categoryarray = month.abb),
                     yaxis = list(title = "catch per 100 trap-nights"),
                     yaxis2 = if (has_ov) env_axis_spec(layer)
                              else list(overlaying = "y", side = "right", visible = FALSE))
  })

  # plain-English seasonality verdict (peak month + active window)
  output$seasonVerdict <- renderUI({
    d <- rv$data; req(d)
    if (!is.null(compareData())) return(NULL)   # verdict is per-site; hidden while comparing
    s <- seasonality(d, by_species = FALSE)
    if (is.null(s) || !nrow(s)) return(NULL)
    peak <- s$mon[which.max(s$cpn)]
    act <- sort(s$mon[s$cpn >= 0.2 * max(s$cpn, na.rm = TRUE)])
    win <- if (length(act) >= 2) sprintf("%s–%s", month.abb[min(act)], month.abb[max(act)]) else month.abb[peak]
    div(class = "trend-verdict trend-info", bs_icon("calendar-heart"), span(class = "verdict-text",
      HTML(sprintf(" Activity peaks in <b>%s</b>; the warm-season window runs <b>%s</b>.",
        month.abb[peak], win))))
  })

  # ---- Search the network -------------------------------------------------
  # A small bundled index (data/search_index.rds, SEARCH_TAXA) filtered in memory.
  # Two modes: (a) find a taxon -> sites where caught + activity-density; (b) a
  # threshold query -> matching sites. Every result row carries a "Go" button that
  # fires the SAME input$siteExplore path the map popups use, so the jump loads
  # from the bundle (instant) and lands on the Overview (see the siteExplore
  # observer, which nav_select()s "overview").
  updateSelectizeInput(session, "searchTaxon", server = TRUE,
                       choices = search_taxon_choices(),
                       selected = "", options = list(placeholder = "Start typing a species name..."))

  # A "Go to this site" button cell that raises the loading overlay then fires
  # input$siteExplore (the bundle-load + Overview jump).
  search_go_btn <- function(code) sprintf(
    "<button type='button' class='sp-btn sp-go search-go' onclick=\"Shiny.setInputValue('siteExplore','%s',{priority:'event'});\">Go to this site &rarr;</button>",
    code)

  # (a) FIND A TAXON -------------------------------------------------------
  search_taxon_rows <- reactive({
    sp <- input$searchTaxon %||% ""
    if (sp == "" || is.null(SEARCH_TAXA)) return(NULL)
    r <- SEARCH_TAXA[SEARCH_TAXA$scientificName == sp, , drop = FALSE]
    if (!nrow(r)) return(NULL)
    # Default order is state then site, not activity-density: cross-site
    # orderings are HELD. The columns stay sortable.
    r[order(r$state, r$siteID), , drop = FALSE]
  })

  output$searchTaxonCount <- renderUI({
    sp <- input$searchTaxon %||% ""
    n_sites <- length(available_sites())
    if (sp == "") return(div(class = "search-empty",
      "Pick a beetle above to see every NEON site where it has been caught."))
    r <- search_taxon_rows()
    if (is.null(r) || !nrow(r)) return(div(class = "search-empty",
      sprintf("No record of %s in the bundled sites.", sp)))
    intro <- any(r$is_introduced)
    div(class = "search-count",
      HTML(sprintf("<b><i>%s</i></b> found at <b>%d of %d</b> NEON sites%s.",
        htmltools::htmlEscape(sp), nrow(r), n_sites,
        if (intro) " &middot; <span class='intro-inline'>introduced European species</span>" else "")))
  })

  output$searchTaxonTable <- DT::renderDT({
    r <- search_taxon_rows(); req(r)
    yr <- ifelse(is.na(r$year_min), "", ifelse(r$year_min == r$year_max,
            as.character(r$year_min), paste0(r$year_min, "-", r$year_max)))
    tab <- data.frame(
      Site = r$siteID, Name = r$site_name, State = r$state,
      `Activity-density` = r$activity_density, Individuals = r$individuals,
      Years = yr, Go = vapply(r$siteID, search_go_btn, character(1)),
      check.names = FALSE, stringsAsFactors = FALSE)
    # Escape every column but the Go button (column 7), so a bundled name is text.
    DT::datatable(tab, rownames = FALSE, escape = 1:6, selection = "none",
      options = list(pageLength = 10, dom = "tp", scrollX = TRUE, order = list(),
                     columnDefs = list(list(orderable = FALSE, targets = 6)))) %>%
      DT::formatCurrency("Individuals", currency = "", interval = 3, mark = ",", digits = 0)
  })

  # (b) THRESHOLD QUERY ----------------------------------------------------
  # The cutoff actually applied: blank or non-numeric runs at 0, and a negative
  # value is raised to 0 (activity-density is never below 0). The count label
  # prints this value, not the raw input.
  search_ad_cut <- reactive({
    cut <- suppressWarnings(as.numeric(input$searchAdMin))
    if (!length(cut) || !is.finite(cut[1])) cut <- 0
    max(0, cut[1])
  })
  search_thresh_rows <- reactive({
    if (is.null(SEARCH_TAXA)) return(NULL)
    kind <- input$searchThreshKind %||% "intro"
    if (kind == "intro") {
      r <- SEARCH_TAXA[SEARCH_TAXA$is_introduced %in% TRUE, , drop = FALSE]
    } else {
      cut <- search_ad_cut()
      r <- SEARCH_TAXA[is.finite(SEARCH_TAXA$activity_density) &
                       SEARCH_TAXA$activity_density >= cut, , drop = FALSE]
    }
    if (!nrow(r)) return(r)
    # Default order is state, site, then species, not activity-density:
    # cross-site orderings are HELD. The columns stay sortable.
    r[order(r$state, r$siteID, r$scientificName), , drop = FALSE]
  })

  output$searchThreshCount <- renderUI({
    r <- search_thresh_rows()
    n_sites <- length(available_sites())
    kind <- input$searchThreshKind %||% "intro"
    if (is.null(r) || !nrow(r)) return(div(class = "search-empty",
      if (kind == "intro") "No introduced European carabids in the bundled sites."
      else "No taxon-site records meet that cutoff. Try a lower number."))
    hit_sites <- length(unique(r$siteID))
    lbl <- if (kind == "intro") "introduced taxon-site records"
           else sprintf("taxon-site records at or above %s per 100 trap-nights",
                        format(search_ad_cut()))
    div(class = "search-count",
      HTML(sprintf("<b>%d</b> %s across <b>%d of %d</b> NEON sites.",
        nrow(r), lbl, hit_sites, n_sites)))
  })

  output$searchThreshTable <- DT::renderDT({
    r <- search_thresh_rows(); req(r); req(nrow(r) > 0)
    yr <- ifelse(is.na(r$year_min), "", ifelse(r$year_min == r$year_max,
            as.character(r$year_min), paste0(r$year_min, "-", r$year_max)))
    tab <- data.frame(
      Species = r$scientificName,
      Site = r$siteID, State = r$state,
      `Activity-density` = r$activity_density, Individuals = r$individuals,
      Years = yr, Go = vapply(r$siteID, search_go_btn, character(1)),
      check.names = FALSE, stringsAsFactors = FALSE)
    # Escape every column but the Go button (column 7); italics come from CSS.
    DT::datatable(tab, rownames = FALSE, escape = 1:6, selection = "none",
      options = list(pageLength = 12, dom = "tp", scrollX = TRUE,
                     order = list(),
                     columnDefs = list(list(orderable = FALSE, targets = 6)))) %>%
      DT::formatStyle("Species", fontStyle = "italic") %>%
      DT::formatCurrency("Individuals", currency = "", interval = 3, mark = ",", digits = 0)
  })

  # ---- Biogeography -------------------------------------------------------
  # "All sites" is RANGE_ALL (global.R): first in the list and selected at the
  # start. Every read of input$rangeSpecies goes through range_species()
  # (global.R), which reads that value, "" (Backspace) and anything that is not
  # a mapped species as all sites. The species list goes to the browser once,
  # here, as before (not server-side selectize).
  updateSelectInput(session, "rangeSpecies",
                    choices = c(RANGE_ALL, species_choices()), selected = unname(RANGE_ALL))

  # "answer up front" banner for Biogeography — where this site sits nationally
  output$biogeoVerdict <- renderUI({
    req(input$site)
    si <- SITE_INDEX
    if (is.null(si) || !nrow(si)) return(NULL)
    row <- si[si$site == input$site, , drop = FALSE]
    if (!nrow(row) || is.na(row$richness[1])) return(NULL)
    # No cross-site rank: raw richness depends on habitat, years sampled and
    # trapping effort, so a "#N of 46" ordering would not be a fair comparison.
    r <- row$richness[1]
    ind <- if ("individuals_species" %in% names(row)) row$individuals_species[1] else NA
    yrs <- if ("years" %in% names(row)) row$years[1] else NA
    from_clause <- if (!is.na(ind)) sprintf(" from %s identified beetles", fmt_int(ind)) else ""
    yrs_clause  <- if (!is.na(yrs)) sprintf(" over %d sampled years", as.integer(yrs)) else ""
    div(class = "trend-verdict trend-info", bs_icon("geo-alt-fill"),
      span(class = "verdict-text", HTML(sprintf(
        "<b>%s</b>: <b>%d</b> species%s%s. Sites differ in habitat, years sampled and trapping effort, so this count is not a ranking.",
        row$name[1], as.integer(r), from_clause, yrs_clause))))
  })

  output$map <- renderLeaflet({
    si <- SITE_INDEX
    # match the basemap to the theme — every plotly chart re-themes, so a blinding
    # white map in dark mode is the one surface that fought the toggle. The gold
    # "you are here" ring reads clearly on both tiles.
    tiles <- if (is_dark()) "dark_all" else "light_all"
    base <- leaflet() %>% add_suite_basemap(tiles) %>% setView(-98, 39, zoom = 3)
    if (is.null(si)) return(base)
    si <- si[!is.na(si$lat), ]
    sp <- range_species(input$rangeSpecies)   # NULL: all sites
    if (!is.null(sp)) {
      rng <- SPECIES_SITES[SPECIES_SITES$scientificName == sp, ]
      rng <- merge(rng, si[, c("site", "name", "lat", "lng")],
                   by.x = "siteID", by.y = "site")
      if (!nrow(rng)) return(base)
      # Dot AREA follows catch per 100 trap-nights, scaled to this species' best
      # site, so a site sampled for more years does not draw a bigger dot. The
      # raw count and the effort stay in the tooltip.
      cpn <- if ("cpn" %in% names(rng)) rng$cpn else rep(NA_real_, nrow(rng))
      top <- suppressWarnings(max(cpn, na.rm = TRUE))
      rng$radius <- if (is.finite(top) && top > 0) pmax(5, 34 * sqrt(pmax(0, cpn) / top)) else 8
      rng$radius[!is.finite(rng$radius)] <- 5
      rng$tip <- sprintf("<b>%s</b><br><i>%s</i>: %s per 100 trap-nights<br>%s individuals over %s trap-nights",
        rng$siteID, htmltools::htmlEscape(sp),
        ifelse(is.finite(cpn), formatC(cpn, format = "f", digits = 2), "n/a"),
        fmt_int(rng$individualCount),
        if ("trapnights" %in% names(rng)) fmt_int(round(rng$trapnights)) else "?")
      return(base %>% addCircleMarkers(data = rng, lng = ~lng, lat = ~lat, layerId = ~siteID,
        radius = ~radius, color = "#36d98a",
        fillOpacity = 0.75, stroke = TRUE, weight = 1.5,
        label = ~lapply(tip, htmltools::HTML)))
    }
    pal <- c(neon = "#36d98a", demo = "#e0b43a")
    # CLICK opens the same Explore | About choice popup as the splash picker — no
    # silent auto-load (the load comes from the popup's Explore -> input$siteExplore).
    bio_pops <- vapply(seq_len(nrow(si)),
      function(i) as.character(site_popup_html(si[i, , drop = FALSE])), character(1))
    m <- base %>% addCircleMarkers(data = si, lng = ~lng, lat = ~lat, layerId = ~site,
        # fixed size: sizing dots by raw richness implied a cross-site ranking
        # that differing habitat, years and effort do not support.
        radius = 11, color = ~unname(pal[source]),
        fillOpacity = 0.7, stroke = TRUE, weight = 1.5,
        popup = bio_pops, popupOptions = popupOptions(maxWidth = 300, minWidth = 230,
          autoPan = TRUE, autoPanPadding = c(40, 55), keepInView = FALSE,
          closeButton = TRUE, closeOnClick = FALSE, className = "pm-pop-card"),
        label = ~lapply(sprintf("<b>%s</b> · %s<br>%d species · %s individuals%s<br>dominant: <i>%s</i>%s",
          site, htmltools::htmlEscape(name), richness, fmt_int(individuals),
          if ("years" %in% names(si))
            ifelse(is.na(years), "", sprintf("<br>%d years sampled", as.integer(years)))
          else "",
          htmltools::htmlEscape(dominant),
          ifelse(source == "demo", "<br><b>demo data</b>", "")), htmltools::HTML))
    cur <- isolate(rv$siteCode)   # ring the loaded site so the map ↔ single-site view connect
    if (!is.null(cur)) {
      cs <- si[si$site == cur, , drop = FALSE]
      if (nrow(cs) && !is.na(cs$lat))
        m <- m %>% addCircleMarkers(lng = cs$lng, lat = cs$lat, radius = 15, color = "#ffd24a",
          weight = 3, fill = FALSE, opacity = 1, group = "currentSite",
          options = pathOptions(interactive = FALSE))
    }
    m
  })

  # keep the gold "you are here" ring in sync as sites load (no full re-render)
  observeEvent(rv$siteCode, {
    req(rv$siteCode); si <- SITE_INDEX; if (is.null(si)) return()
    if (!is.null(range_species(input$rangeSpecies))) return()  # skip in species-range mode
    cs <- si[si$site == rv$siteCode, , drop = FALSE]
    if (!nrow(cs) || is.na(cs$lat)) return()
    leafletProxy("map") %>% clearGroup("currentSite") %>%
      addCircleMarkers(lng = cs$lng, lat = cs$lat, radius = 15, color = "#ffd24a",
        weight = 3, fill = FALSE, opacity = 1, group = "currentSite",
        options = pathOptions(interactive = FALSE))
  })

  # cross-site community ordination (PCoA on Bray-Curtis)
  output$ordPlot <- renderPlotly({
    o <- ORDINATION
    if (is.null(o) || nrow(o) < 4)
      return(note_plot("Not enough sites/samples to ordinate<br><span style='font-size:13px'>Bundle more sites with scripts/refresh_data.R</span>"))
    # Colour by BIOME (a handful of CVD-safe classes), not by 46 indistinguishable
    # site hues. Carabid communities cluster by biome, so colouring the cloud by
    # ecosystem makes that the legible story; the site is still in the hover.
    o$biome <- site_biome(o$site)
    ve <- attr(o, "var_explained")
    classes <- intersect(names(BIOME_COLORS), unique(o$biome))   # legend in palette order
    # source="ordPlot" + customdata=~sample (site|year): a point click opens that
    # community's member-reveal modal (top taxa + CSV when it's the loaded site).
    p <- plot_ly(source = "ordPlot")
    for (b in classes) {
      ob <- o[o$biome == b, ]
      p <- p %>% add_trace(data = ob, x = ~x, y = ~y, type = "scatter", mode = "markers",
        name = b, customdata = ~sample,
        marker = list(size = 9, color = unname(BIOME_COLORS[b]), opacity = 0.8,
                                line = list(color = "#fff", width = 1)),
        hovertemplate = paste0("<b>%{text}</b><br>", b, "<br><i>click for this community</i><extra></extra>"), text = ~site)
    }
    plotly_theme(p) %>% plotly::event_register("plotly_click") %>% plotly::layout(
      legend = list(title = list(text = "biome")),
      xaxis = list(title = if (!is.na(ve[1])) sprintf("PCoA 1 (%d%%)", ve[1]) else "PCoA 1"),
      yaxis = list(title = if (!is.na(ve[2])) sprintf("PCoA 2 (%d%%)", ve[2]) else "PCoA 2"))
  })
  # (removed) the Biogeography-tab map's click->auto-load observer. The map's
  # markers now carry the Explore | About choice popup (built with site_popup_html
  # above), so a tap opens the popup; the load comes from the popup's Explore
  # button via input$siteExplore — matching the splash picker and the flagship.

  output$siteTable <- DT::renderDT({
    si <- SITE_INDEX; if (is.null(si)) return(NULL)
    # Default order is state then site, not richness: cross-site rankings are HELD.
    hdr <- c(site = "Site", name = "Name", state = "State", richness = "Species",
             individuals = "Individuals", cpn = "Catch per 100 trap-nights",
             dominant = "Dominant species", source = "Source")
    # Source only says something when demo and NEON sites are mixed.
    cols <- if (length(unique(si$source)) > 1) names(hdr) else setdiff(names(hdr), "source")
    cols <- intersect(cols, names(si))
    tab <- si[order(si$state, si$site), cols]
    names(tab) <- unname(hdr[cols])
    dt <- DT::datatable(tab, rownames = FALSE, selection = "none",
                  options = list(pageLength = 10, dom = "tp", scrollX = TRUE, order = list())) %>%
      DT::formatCurrency("Individuals", currency = "", interval = 3, mark = ",", digits = 0)
    if ("cpn" %in% cols) dt <- DT::formatRound(dt, "Catch per 100 trap-nights", digits = 2)
    dt
  })

  output$indicatorTable <- DT::renderDT({
    ind <- INDICATORS
    if (is.null(ind) || !nrow(ind))
      return(DT::datatable(data.frame(Note = "Need ≥2 sites bundled to rank indicators."),
                           rownames = FALSE, options = list(dom = "t")))
    tab <- ind[, c("scientificName", "indicator_site", "indval", "specificity", "fidelity", "total")]
    names(tab) <- c("Species", "Indicator of", "IndVal", "Specificity %", "Fidelity %", "Total caught")
    DT::datatable(tab, rownames = FALSE, selection = "none",
                  options = list(pageLength = 12, dom = "tp", scrollX = TRUE, order = list(list(2, "desc")))) %>%
      DT::formatStyle("Species", fontStyle = "italic") %>%
      DT::formatCurrency("Total caught", currency = "", interval = 3, mark = ",", digits = 0) %>%
      DT::formatStyle("IndVal",
        background = DT::styleColorBar(c(0, 100), "#cfe6d6"),
        backgroundSize = "98% 70%", backgroundRepeat = "no-repeat",
        backgroundPosition = "center")
  })

  # ---- About --------------------------------------------------------------
  output$aboutPanel <- renderUI({
    div(class = "about",
      h3("About this app"),
      p("The ", tags$b("NEON Ground Beetle Tracker"), " explores carabid beetle biodiversity from ",
        tags$a(href = "https://data.neonscience.org/data-products/DP1.10022.001", target = "_blank",
               "NEON DP1.10022.001 · Ground beetles sampled from pitfall traps", .noWS = "after"), "."),
      release_line_ui(),
      p("Pitfall catches describe carabid encounters and activity under a standardized protocol. They can provide community and disturbance context, but they are not a stand-alone measure of ecosystem or site health."),
      h4("What you can explore"),
      tags$ul(
        tags$li(tags$b("Community", .noWS = "after"), ": which species dominate, by abundance and per-trap-night effort."),
        tags$li(tags$b("Diversity", .noWS = "after"), ": Hill numbers, rarefaction at equal sample size, and species accumulation."),
        tags$li(tags$b("Seasonality", .noWS = "after"), ": activity-density by month, overall and per species."),
        tags$li(tags$b("Trends", .noWS = "after"), ": inter-annual catch-per-effort with a fitted trend and decline/increase verdict."),
        tags$li(tags$b("Biogeography", .noWS = "after"), ": a site and species-range map, a Bray–Curtis community ordination, and indicator species (IndVal) per site.")),
      h4("Methods"),
      tags$ul(
        tags$li("Catch is normalised to ", tags$b("catch per 100 trap-nights", .noWS = "after"),
                ". Effort comes from every distinct collected trap record, including sampled plot × bouts with zero Carabidae. The result is an activity-density index, not population density."),
        tags$li(tags$b("Long deployments."),
                sprintf(" A plot × bout whose traps stayed open more than %d days on average (the usual bout is 14) is left out of every rate, its beetles and its trap-nights alike; it stays in the raw totals and is listed under Data-quality review. A year where such traps gave most of the trap-nights has no rate, and a year with under half the site's median trap-nights is thin: both are grey on the trend chart and left out of the fit.", LONG_DEPLOYMENT_DAYS)),
        tags$li(tags$b("Years with no beetle record."),
                " A year in which no trap holds a ground beetle record has no rate: the data cannot tell traps that caught none from samples never sorted. Its trap-nights stay in the totals and are left out of every pooled number: the site rate, the monthly rates, detection frequency, species accumulation and indicator values."),
        tags$li(tags$b("Species vs. higher taxa (QA/QC)."),
                " Not every beetle is named to species; some are left at genus (\"",
                tags$em("Bembidion", .noWS = "before"), " sp.\") or family (\"Carabidae\"). Counting those as if each were its own species ",
                tags$b("inflates richness and diversity", .noWS = "after"), ", so all richness-type metrics (richness, Hill numbers, rarefaction, accumulation, ordination, indicator species) use ",
                tags$b("species-level records only", .noWS = "after"), ". Total ", tags$b("abundance"),
                " still counts every beetle trapped. The Diversity tab shows exactly how many records this excludes."),
        tags$li(tags$b("How current is this?"), " ", release_currency_text()),
        tags$li("Hill numbers (Hill 1973; Jost 2006); Hurlbert (1971) rarefaction; Gotelli & Colwell (2001) accumulation; Dufrêne & Legendre (1997) indicator value; NEON ground-beetle sampling design (Hoekman et al. 2017, ", tags$em("Ecosphere"), " 8(4):e01744)."),
        tags$li("Real bundles reconcile parataxonomist IDs with authoritative ", tags$b("expert IDs", .noWS = "after"),
                ". Per-trap-night effort absorbs the 2018 change from 4 to 3 traps per plot. In 2023 NEON cut sampling from 10 plots to 6, and the plots it kept can catch more or fewer beetles than the old set, so the 2023 value is not directly comparable with earlier years. Each site's effort by year and its dated notes, with NEON's sources, are under ",
                how_sampled_link(.noWS = "after"), "."),
        tags$li(tags$b("Download the data."), " The ", tags$b("Data + codebook"),
                " button exports the loaded site as a tidy one-row-per-plot×bout×species table, bundled with a column ",
                tags$b("codebook"), " and a provenance README so it loads straight into R/pandas and documents itself.")),
      local({
        demo_sites <- if (!is.null(SITE_INDEX)) SITE_INDEX$site[SITE_INDEX$source == "demo"] else character(0)
        if (length(demo_sites))
          div(class = "about-note", bs_icon("exclamation-triangle"),
            HTML(sprintf(" %s shown from <b>illustrative demo data, not real NEON records</b>; run <code>scripts/refresh_data.R</code> to replace with the real product.",
              paste(demo_sites, collapse = ", "))))
        else
          div(class = "about-note", bs_icon("patch-check-fill"),
            sprintf(" All %d bundled sites use real NEON records (DP1.10022.001).",
                    if (!is.null(SITE_INDEX)) nrow(SITE_INDEX) else 0L))
      }),
      div(style = "margin-top:18px",
        actionButton("methodsModalBtn",
          tagList(bs_icon("info-circle"), " Methods & sources"),
          class = "btn-outline-secondary btn-sm")),
      # ---- Part of the NEON suite: in-app sibling links --------------------
      div(class = "suite-block",
        h4(class = "suite-h", bs_icon("grid-3x3-gap-fill"), " Part of the NEON suite"),
        p(class = "suite-lead", "The ten NEON explorers from Desert Data Labs, each built on a different NEON dataset."),
        suite_sibling_grid()),
      p(style = "margin-top:16px", "An educational data-exploration tool by Desert Data Labs. Not affiliated with NEON, Battelle, or the NSF."),
      p(class = "qa-cite", style = "margin-top:6px",
        "Built with data from the National Ecological Observatory Network (NEON), a U.S. National Science Foundation program operated by Battelle. NEON data are provided under a Creative Commons Attribution 4.0 International (CC BY 4.0) license (",
        tags$a(href = "https://creativecommons.org/licenses/by/4.0/", target = "_blank", "creativecommons.org/licenses/by/4.0",
               .noWS = c("before", "after")),
        "). This app aggregates and derives summary metrics from the raw NEON data products; the underlying measurements are unaltered. It is an independent, unofficial tool and is not endorsed by NEON, Battelle, or the NSF.")
    )
  })

  # ---- "Methods & sources" modal (single (i) for the methods + references) --
  observeEvent(input$methodsModalBtn, {
    showModal(labelled_modal(label_id = "gbt-methods-title",
      title = HTML("\U0001FAB2 Methods &amp; sources"),
      easyClose = TRUE, size = "l", footer = modalButton("Close"),
      div(class = "about",
        h4("How the numbers are built"),
        tags$ul(
          tags$li(tags$b("Effort-normalised catch."), " Counts are expressed as catch per 100 trap-nights. Effort is resolved from distinct collected trapID records before taxon catches are joined, so sampled zero-carabid bouts stay in the denominator. Per-trap-night effort absorbs the 2018 change from 4 to 3 traps per plot. In 2023 NEON cut sampling from 10 plots to 6, and the plots it kept can catch more or fewer beetles than the old set, so the 2023 value is not directly comparable with earlier years."),
          tags$li(tags$b("Species vs. higher taxa."), " Not every beetle is named to species. Records left at genus or family are kept in total abundance but excluded from every richness-type metric, so they can't inflate diversity. The split is driven by NEON's expert-taxonomist rank where present."),
          tags$li(tags$b("Diversity."), " Hill numbers (Hill 1973; Jost 2006); individual-based rarefaction with an approximate analytic SD (Hurlbert 1971; Heck et al. 1975); sample-based accumulation averaged over random bout orders (Gotelli & Colwell 2001)."),
          tags$li(tags$b("Biogeography."), " A Bray-Curtis PCoA places each site x year community, coloured by biome; indicator species use the Dufrene-Legendre IndVal (1997)."),
          tags$li(tags$b("Environment overlays."), " For each co-located NEON driver we deseasonalise both series and scan lags 0 to 12 months, then a permutation null asks whether the best-of-dredge correlation beats chance before any verdict is shown. The overlay defaults to None so nothing is drawn until the link is real or you pick a driver yourself."),
          tags$li(tags$b("How current is this?"), " ", release_currency_text())),
        release_line_ui(),
        h4("References"),
        tags$ul(class = "ref-list",
          tags$li("Hoekman et al. 2017, ", tags$em("Ecosphere"), " 8(4):e01744 (NEON ground-beetle design)."),
          tags$li("Hill 1973; Jost 2006 (Hill numbers); Hurlbert 1971; Heck et al. 1975 (rarefaction)."),
          tags$li("Gotelli & Colwell 2001 (accumulation); Dufrene & Legendre 1997 (indicator value)."),
          tags$li("Bousquet 2012; Lindroth 1961-69 (introduced European carabids)."),
          tags$li(tags$a(href = "https://data.neonscience.org/data-products/DP1.10022.001", target = "_blank",
                         "NEON DP1.10022.001, Ground beetles sampled from pitfall traps")))) ))
  })
}
