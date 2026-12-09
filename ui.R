# ===========================================================================
# NEON Ground Beetle Tracker — ui.R
# A clean, card-based dashboard for exploring carabid biodiversity across the
# National Ecological Observatory Network.
# ===========================================================================

# `chip` is an optional scope_chip() (global.R) saying whether the card shows the
# loaded site or every bundled site.
card_head <- function(icon, title, ..., chip = NULL)
  bslib::card_header(class = "with-info", bsicons::bs_icon(icon),
                     tags$span(class = "ch-title", " ", title), chip, ...)

# A pinnable chart box: wraps a plotlyOutput in the `.smt-pinnable` positioning
# context (so pins + leader lines live inside it and ride into the exported PNG)
# and prepends a per-chart export toolbar. `chart` is a short slug used in the
# self-describing filename neon-beetle-<chart>-<site>.png; the scoped JS fns take
# the box id so one chart's pins clear/export without touching the others.
pinnable_chart <- function(box_id, chart, output_id, height = "440px", hint = NULL) {
  fname <- sprintf("neon-beetle-%s-<site>_<date>.png", chart)
  tagList(
    div(class = "smt-toolbar",
      tags$button(type = "button", class = "smt-snap-btn",
        onclick = sprintf("window.smtSave('%s','%s')", box_id, fname),
        bsicons::bs_icon("download"), " Download (with pins)"),
      tags$button(type = "button", class = "smt-clear-btn",
        onclick = sprintf("window.smtClearPins('%s')", box_id),
        bsicons::bs_icon("x-circle"), " Clear pins"),
      if (!is.null(hint)) div(class = "smt-toolbar-hint", bsicons::bs_icon("hand-index-thumb"), " ", hint)),
    div(class = "smt-pinnable", id = box_id,
      spin(plotly::plotlyOutput(output_id, height = height))))
}

ground_beetle_poster <- function() {
  tags$section(
    class = "gbt-poster",
    `aria-labelledby` = "gbt-poster-title",
    div(class = "gbt-poster-copy",
      div(class = "gbt-poster-topline",
        div(class = "gbt-poster-brand", "Desert Data Labs"),
        tags$nav(class = "gbt-poster-nav", `aria-label` = "NEON Explorer Suite",
          tags$a(class = "gbt-poster-suite-link",
            href = "https://tgilbert14.github.io/NEON-Driver-Cascade/",
            target = "_blank", rel = "noopener",
            "Whole suite: ", tags$strong("NEON Cross-Product Response Atlas"), tags$span("↗")))),
      div(class = "gbt-poster-app", "NEON Ground Beetle Tracker · unofficial"),
      h1(id = "gbt-poster-title", `aria-label` = "What moves at ground level?",
        tags$span("What moves"), tags$em("at ground level?")),
      p(class = "gbt-poster-promise",
        "Explore the ground beetles NEON pitfall traps encountered, site by site and season by season."),
      tags$a(class = "gbt-poster-cta", href = "#site-picker-start",
        onclick = "window.setTimeout(function(){var target=document.getElementById('site-picker-start');if(target){target.focus({preventScroll:true});}},0)",
        "Pick a place ", bs_icon("arrow-down")),
      p(class = "gbt-poster-note",
        "Public NEON DP1.10022.001 · catch per valid trap-night is an activity index, not population density or site health.")),
    tags$figure(class = "gbt-poster-art",
      tags$picture(
        tags$source(
          type = "image/webp",
          srcset = paste(
            "assets/ground-beetle-living-poster-840.webp 840w,",
            "assets/ground-beetle-living-poster.webp 1672w"
          ),
          sizes = "(max-width: 900px) 100vw, 58vw"
        ),
        tags$img(
          src = "assets/ground-beetle-living-poster.png",
          alt = paste(
            "Editorial screenprint of a ground beetle crossing moss and leaf litter",
            "beside a pitfall trap embedded in a forest-floor cutaway."
          ),
          width = "1672", height = "941", fetchpriority = "high",
          decoding = "async"
        )
      ))
  )
}

ui <- bslib::page_fillable(
  theme = app_theme,
  title = "NEON Ground Beetle Tracker", lang = "en",

  tags$head(
    tags$meta(name = "ddl-app-ready", content = paste0("ground-beetle-tracker-v1 build=", DDL_BUILD)),
    tags$link(rel = "stylesheet", href = "styles.css"),
    # pin-card export deps (toast + DOM->PNG) and the pin-card engine itself.
    # SweetAlert is optional chrome (the export still runs without it); html-to-image
    # bakes the pins + leader lines into the downloaded PNG. pincards.js binds the
    # plotly_click pin handler on every (re)render of any .smt-pinnable chart.
    tags$link(rel = "stylesheet", href = "vendor/sweetalert2-11.10.0.min.css"),
    tags$script(src = "vendor/sweetalert2-11.10.0.all.min.js"),
    tags$script(src = "vendor/html-to-image-1.11.11.js"),
    tags$script(src = "pincards.js"),
    # The suite's shared dialog block (the same file in every app): a dialog
    # gives keyboard focus back to the control that opened it when it closes.
    tags$script(src = "dialog-focus.js"),
    # Remember the last site across visits, and honour ?site=SRER in the URL so a
    # site is bookmarkable/shareable. Polls until Shiny + jQuery exist (load-order
    # safe); every step is wrapped so a privacy-locked localStorage never breaks boot.
    tags$script(HTML(
      "(function(){function init(){if(!window.Shiny||!window.jQuery){return setTimeout(init,50);} ",
      "jQuery(document).on('shiny:connected',function(){try{",
      "var p=new URLSearchParams(window.location.search).get('site');",
      "var s=p||localStorage.getItem('gbt_site');",
      "if(s){Shiny.setInputValue('restore_site',s,{priority:'event'});}}catch(e){}});",
      "Shiny.addCustomMessageHandler('gbt_remember',function(s){try{if(s){localStorage.setItem('gbt_site',s);}}catch(e){}});",
      # 'change site' re-shows the picker map after it was hidden under a loaded
      # site; Leaflet measured 0px while hidden, so nudge a window resize across
      # several frames so it re-fits the settled width instead of painting
      # half-width (flagship Small Mammal Tracker's kickMaps handler).
      "Shiny.addCustomMessageHandler('kickMaps',function(payload){var kick=function(){try{window.dispatchEvent(new Event('resize'));}catch(e){}};if(window.requestAnimationFrame){requestAnimationFrame(kick);}[80,250,500,900].forEach(function(t){setTimeout(kick,t);});});",
      "function hideOv(){var o=document.getElementById('bootOverlay');if(o){o.classList.add('is-hidden');setTimeout(function(){if(o&&o.parentNode){o.parentNode.removeChild(o);}},600);}} ",
      "function showWelcome(){try{if(!localStorage.getItem('gbt_seen')){localStorage.setItem('gbt_seen','1');Shiny.setInputValue('first_visit',1,{priority:'event'});}}catch(e){}}",
      # first-visit: the splash mascot waves hello once (mirrors the flagship's localStorage gate)
      "function waveMascot(){try{if(localStorage.getItem('smtMascotSeen')==='1')return;var g=document.querySelector('.splash-guide');if(g){g.classList.add('wave');localStorage.setItem('smtMascotSeen','1');setTimeout(function(){g.classList.remove('wave');},3300);}}catch(e){}}",
      # celebration: a beetle hops up + fades on a legendary find (no confetti in this app — exposed for parity/future use)
      "window.mascotCheer=function(big){try{if(window.matchMedia&&window.matchMedia('(prefers-reduced-motion: reduce)').matches)return;var src=document.querySelector('#bootOverlay .mascot')||document.querySelector('.sg-mascot .mascot');if(!src)return;var wrap=document.createElement('div');wrap.className='mascot-cheer';wrap.appendChild(src.cloneNode(true));document.body.appendChild(wrap);setTimeout(function(){if(wrap.parentNode){wrap.parentNode.removeChild(wrap);}},1700);}catch(e){}};",
      # a ?site= deep link goes straight to that site, so it skips the welcome modal
      "jQuery(document).one('shiny:idle',function(){hideOv();var dl=false;try{dl=new URLSearchParams(window.location.search).has('site');}catch(e){}if(!dl){showWelcome();}waveMascot();});setTimeout(hideOv,20000);",   # fallback: overlay only, no modal on half-rendered app
      # Close every open Leaflet popup: called before the splash hides on a load and
      # on every tab switch, because a popup left open on a map that goes to 0 px
      # starts Leaflet's auto-pan loop (blank map at latitude -85).
      "window.gbtClosePopups=function(){try{document.querySelectorAll('.leaflet-container').forEach(function(c){try{var w=c.id&&HTMLWidgets.find('#'+c.id);if(w&&w.getMap){w.getMap().closePopup();}}catch(e){}});}catch(e){}};",
      "jQuery(document).on('hide.bs.tab',function(){window.gbtClosePopups();});",
      # QC flags are role=button divs: one delegated handler makes Enter and Space
      # click them (preventDefault so Space does not scroll the page).
      "document.addEventListener('keydown',function(e){var t=e.target;if(!t||!t.classList||!t.classList.contains('qc-flag-click'))return;if(e.key==='Enter'||e.key===' '||e.key==='Spacebar'){e.preventDefault();t.click();}});",
      "}init();})();")),
    # Robust boot-overlay dismiss — vanilla JS, NO jQuery / shiny:idle dependency, so
    # the "Waking up the Ground Beetle Tracker..." overlay can NEVER stick (the path
    # above could hang if shiny:idle never fired or window.jQuery was late, leaving
    # init() spinning). Mirrors the flagship Small Mammal loader: dismiss the moment
    # real content (the picker map or hero stats) renders, with a hard fallback timer
    # registered IMMEDIATELY so it is guaranteed to run regardless of Shiny/jQuery.
    tags$script(HTML(paste0(
      "(function(){var done=false;",
      "function hide(){if(done){return;}done=true;var o=document.getElementById('bootOverlay');if(!o){return;}o.classList.add('is-hidden');setTimeout(function(){if(o.parentNode){o.parentNode.removeChild(o);}},600);}",
      "function ready(){return !!(document.querySelector('.map-picker-wrap .leaflet-container')||(document.getElementById('heroStats')&&document.getElementById('heroStats').children.length>0));}",
      "function arm(){if(ready()){return hide();}try{var mo=new MutationObserver(function(){if(ready()){mo.disconnect();hide();}});mo.observe(document.documentElement,{childList:true,subtree:true});}catch(e){hide();}}",
      "if(document.readyState!=='loading'){arm();}else{document.addEventListener('DOMContentLoaded',arm);}",
      "setTimeout(hide,10000);})();"
    )))
  ),
  useShinyjs(),
  # The skip link targets <main>, which stays visible after a site load hides
  # the picker; tabindex -1 lets it take focus.
  tags$a(class = "visually-hidden-focusable", href = "#main", "Skip to main content"),

  # ---- persistent top control bar (theme + help) -------------------------
  # v2 flow: the sidebar is gone. The picker map IS the way to select a site,
  # and its controls (state, site, date window, load, reports, compare) now live
  # in a select panel on the landing (next to the map). The two controls that
  # must stay reachable everywhere — the theme toggle and the How-it-works
  # dialog — sit in this slim top-right bar. Same input id (colorMode) so every
  # chart's dark-mode dependency is untouched.
  div(class = "top-bar",
    div(class = "top-bar-brand",
      tags$span(class = "tb-mark", "\U0001FAB2"),  # beetle
      tags$span(class = "tb-title", "Ground Beetle Tracker")),
    div(class = "top-bar-actions",
      actionButton("help", tagList(bs_icon("question-circle"), span(class = "tb-help-label", " How it works")),
                   class = "btn-outline-secondary btn-sm tb-help"),
      div(class = "tb-theme",
        tags$span(class = "tb-theme-lab", bs_icon("circle-half")),
        input_dark_mode(id = "colorMode", mode = "light")))
  ),

  # ---- boot / cold-start overlay (removed by JS once Shiny goes idle) -----
  div(id = "bootOverlay", class = "boot-overlay",
    div(class = "load-spin mascot-spin", MASCOT_CRITTER),
    div(class = "boot-msg", "Waking up the Ground Beetle Tracker…"),
    div(class = "boot-sub", "Loading NEON sites")),

  tags$main(id = "main", tabindex = "-1",
  # ---- hero + stats ------------------------------------------------------
  hidden(div(id = "loadedHero", class = "app-hero",
    h2(class = "app-title", "NEON Ground Beetle Tracker",
       span(class = "title-tag", "unofficial")),
    p(class = "app-subtitle",
      "Explore which ground beetles NEON pitfall traps encountered, how the observed community changes, and when activity peaks. Catch per trap-night is an activity index, not a population head count or a site-health score.")
  )),
  uiOutput("heroStats"),
  # ---- splash: the national PICKER map is the front door (flagship pattern) ----
  div(id = "splashHome",
    ground_beetle_poster(),
    div(class = "splash-guide",
      div(class = "sg-mascot", MASCOT_CRITTER)),
    uiOutput("splash"),
    div(id = "site-picker-start", class = "splash-picker", tabindex = "-1",
      div(class = "splash-map-hint", bs_icon("hand-index-thumb"),
        " Tap a site to explore it. Dot colour is how many beetles were caught there."),
      mapPickerUI("picker", height = "520px", spinner = DDL$forest),
      # Legend for the one encoded channel: dot colour = catch. Every dot is the
      # same size (a richness-sized dot would read as a HELD cross-site ranking).
      div(class = "picker-legend",
        div(class = "pl-block",
          div(class = "pl-h", "Dot colour"),
          div(class = "pl-ramp"),
          div(class = "pl-ramp-labs",
            tags$span("fewer caught"), tags$span("more caught")))),

      # ---- relocated select panel (was the sidebar) ----------------------
      # Tapping a dot is the primary path; this panel is the by-name path and
      # the place to narrow the date window before loading. SAME input ids the
      # server's cascade + load path depend on (stateSel, site, dateRange,
      # loadBtn, surpriseBtn, reportPdf, reportCsv, compareSite) so server.R is
      # untouched.
      div(class = "select-panel",
        h2(class = "sp-head", bs_icon("sliders"),
            " Or pick a site by name, and set the date window"),
        div(class = "sp-row",
          div(class = "sp-field",
            selectInput("stateSel", label = tagList(bs_icon("geo-alt-fill"), " State"),
                        choices = NULL, width = "100%")),
          div(class = "sp-field",
            selectInput("site", label = tagList(bs_icon("pin-map-fill"), " Site"),
                        choices = NULL, width = "100%")),
          div(class = "sp-field sp-field-date",
            dateRangeInput("dateRange", label = tagList(bs_icon("calendar3"), " Date window (all years by default)"),
                           format = "yyyy-mm", startview = "year",
                           start = "2016-01-01", end = Sys.Date()))),
        uiOutput("siteBio"),
        div(class = "sp-actions",
          actionButton("loadBtn", tagList(bs_icon("bug-fill"), " Explore this site"),
                       class = "btn-primary btn-lg sp-load"),
          actionButton("surpriseBtn", tagList(bs_icon("shuffle"), " Surprise me"),
                       class = "btn-outline-success sp-surprise")),
        div(class = "demo-hint", bs_icon("info-circle"),
            if (isTRUE(LIVE_FETCH))
              " Picking a site loads it automatically. Live NEON pulls take a moment. Adjust the date window and tap Explore to refine."
            else
              " Picking a site loads it automatically. The date window snaps to that site's coverage. Narrow it and tap Explore to zoom in."),
        uiOutput("srcNote"),
        div(class = "compare-pick",
          # "(no comparison)" is COMPARE_NONE (global.R), a value of its own, so
          # selectize lists it and its screen reader plugin labels and announces
          # it. Backspace sends "", which server.R also reads as no comparison
          # (compare_site()), and the placeholder then keeps the words on the
          # field. selectInput() would mark the control nonempty and put the old
          # site back after Backspace (scripts/test_server_restore.R, case vii).
          selectizeInput("compareSite",
            label = tagList(bs_icon("layers-half"), " Compare with (optional)"),
            choices = COMPARE_NONE, width = "100%",
            options = list(placeholder = names(COMPARE_NONE))),
          div(class = "demo-hint", bs_icon("info-circle"),
              " Overlaid on the Diversity & Seasonality tabs."))),

      # Closed-by-default text fallback to the map: every site, one tap away. Each
      # link drives the SAME input$siteExplore the popup's "Explore" button uses,
      # so selection runs the app's normal cascade -> auto-load. Built from
      # SITE_INDEX (real codes/names/state + total individuals).
      local({
        idx <- SITE_INDEX
        if (is.null(idx) || nrow(idx) == 0) NULL else {
          ord <- idx[order(idx$name), , drop = FALSE]
          tags$details(class = "picker-list",
            tags$summary(class = "picker-list-summary",
              tags$span(class = "pls-label", bs_icon("list-ul"),
                        tagList(" Browse all ", nrow(ord), " sites")),
              tags$span(class = "pls-chevron", bs_icon("chevron-down"))),
            div(class = "picker-list-grid",
              lapply(seq_len(nrow(ord)), function(i)
                tags$a(class = "picker-list-link", href = "#",
                  onclick = sprintf("Shiny.setInputValue('siteExplore','%s',{priority:'event'});return false;",
                                    ord$site[i]),
                  tags$b(ord$site[i]), sprintf(" · %s ", ord$name[i]),
                  tags$span(class = "pll-meta",
                    sprintf("%s · %s caught",
                            ord$state[i] %||% "\u2013",
                            format(ord$individuals[i], big.mark = ",")))))))
        }
      }),
      # The other NEON explorers, reachable before a site loads (same registry as
      # the About tab's suite block).
      tags$details(class = "picker-list suite-more",
        tags$summary(class = "picker-list-summary",
          tags$span(class = "pls-label", bs_icon("grid-3x3-gap-fill"), " More NEON explorers"),
          tags$span(class = "pls-chevron", bs_icon("chevron-down"))),
        suite_sibling_grid()))),

  # ---- tabs --------------------------------------------------------------
  div(id = "mainTabsWrap",
    navset_card_tab(id = "tabs",

      nav_panel(
        title = tagList(bs_icon("collection"), " Overview"), value = "overview",
        uiOutput("overviewVerdict"),
        card(full_screen = TRUE,
          card_head("bar-chart-line-fill", "Carabid community, most abundant first", chip = scope_chip(),
            info_pop("Community composition",
              p("Each bar is a species; length is total ", tags$b("individuals"),
                " caught, and the label shows ", tags$b("catch per 100 trap-nights"),
                " so effort is accounted for."),
              p(tags$b("Activity, not density."), " Pitfall catch \U221D activity \U00D7 density, so fast, large, surface-active hunters (tiger beetles, ", tags$em("Pasimachus", .noWS = "after"), ") score high regardless of true abundance, so compare like body plans, not a tiger beetle against a litter specialist."))),
          pinnable_chart("commBarBox", "community", "commBar", height = "460px",
            hint = "Tap a bar to list that species' records")),
        card(full_screen = TRUE,
          card_head("pin-map-fill", "Most frequently detected species", chip = scope_chip(),
            info_pop("Detection frequency (not occupancy)",
              p("The share of sampled ", tags$b("plot × collection bouts"), " in which each species was caught at least once. The denominator comes from collected trap records, including valid bouts with zero Carabidae."),
              p(tags$b("This is not occupancy."), " It is not corrected for imperfect detection, and a pitfall encounter depends on movement as well as presence. Species-level IDs only."))),
          spin(plotlyOutput("occupancyPlot", height = "420px")),
          effort_caption("Percent of sampled plot-bouts with the species; a plot-bout is 4 traps before 2018 and 3 after, so detection is not comparable across 2018.")),
        h3(class = "section-title", bs_icon("binoculars"), " Meet the beetles"),
        uiOutput("meetBeetles"),
        card(full_screen = FALSE,
          card_head("clipboard-check", "Data-quality review",
            info_pop("Data-quality flags",
              p("A quick look over this site's records. Each flag is a ",
                tags$b("verify, not wrong"), " note: something worth a second look, not an error."),
              p("Tap a flag to list the exact records behind it, and download any flag (or the whole report) as a CSV."))),
          uiOutput("qcReview"))
      ),

      nav_panel(
        title = tagList(bs_icon("diagram-3-fill"), " Diversity"), value = "diversity",
        uiOutput("diversityVerdict"),
        uiOutput("qaNote"),
        layout_columns(col_widths = c(5, 7),
          card(full_screen = TRUE,
            card_head("diagram-3-fill", "Diversity profile, effective species", chip = scope_chip(),
              info_pop("Hill numbers",
                p("Diversity in one unit, an ", tags$b("effective number of species", .noWS = "after"), ":"),
                tags$ul(
                  tags$li(tags$b("q0"), " richness (all species count equally)"),
                  tags$li(tags$b("q1"), " exp(Shannon), common species"),
                  tags$li(tags$b("q2"), " inverse Simpson, dominant species")),
                p("When q1 sits near q0 the community is even; far below = a few species dominate."))),
            spin(plotlyOutput("hillPlot", height = "300px")),
            uiOutput("hillNote")),
          card(full_screen = TRUE,
            card_head("graph-up", "Rarefaction, richness at equal sample size", chip = scope_chip(),
              info_pop("Rarefaction",
                p("Expected species in a random subsample of ", tags$b("n individuals"),
                  " (Hurlbert 1971), with an ", tags$b("approximate \U00B11 SD"), " band (an independent-species approximation; Heck et al. 1975). Comparing at equal n stops a site that simply caught more beetles from looking falsely richer."))),
            spin(plotlyOutput("rarePlot", height = "300px")))
        ),
        card(full_screen = TRUE,
          card_head("graph-up-arrow", "Species accumulation across bouts", chip = scope_chip(),
            info_pop("Accumulation",
              p("As pitfall ", tags$b("bouts"), " accumulate, how many species have appeared? A flattening curve means the site's fauna is well sampled (averaged over random bout orders; Gotelli & Colwell 2001)."))),
          spin(plotlyOutput("accumPlot", height = "360px"))),
        card(full_screen = TRUE,
          card_head("bar-chart-steps", "Rank-abundance, the dominance curve", chip = scope_chip(),
            info_pop("Rank-abundance (Whittaker)",
              p("Species ranked from most to least abundant (log scale). The ", tags$b("shape"), " is the evenness story: a steep drop means a few species dominate; a shallow line means an even community, the same signal the Hill numbers above put into one number."))),
          pinnable_chart("rankAbundanceBox", "rank-abundance", "rankAbundance", height = "360px",
            hint = "Tap a point to pin its species + rank"))
      ),

      nav_panel(
        title = tagList(bs_icon("calendar-heart"), " Seasonality"), value = "seasonality",
        uiOutput("seasonVerdict"),
        # the site's stated climate driver leads; the monthly scan below is for exploring
        uiOutput("climateDriver"),
        conditionalPanel("output.hasEnv == true",
          card(full_screen = TRUE,
            card_head("calendar-range", "Explore other timings",
              info_pop("Driver comparison",
                p("For every co-located NEON driver, we scan lags 0–12 months and keep the ", tags$b("strongest correlation"), " with monthly catch-per-effort, after ", tags$b("deseasonalizing"), " both (so r reflects year-to-year anomalies, not the shared summer peak)."),
                p(tags$b("Reading r:"), " it runs −1…+1, where sign is the direction and size is how tightly they move together. It is ", tags$b("not"), " the % of activity explained (that's r²). Colour encodes the driver's identity; bar side-of-0 encodes the sign."),
                p(class = "qa-cite", bs_icon("exclamation-triangle"), " Correlation, not cause. Drivers co-vary and many lags are scanned, so read it as a lead to investigate."))),
            div(id = "envDredgeBlock", class = "env-dredge",
              div(class = "env-dredge-head",
                uiOutput("envDredgeEyebrow", inline = TRUE),
                info_pop("Why this 'best driver' is probably not a real signal",
                  uiOutput("envHonestNote"))),
              uiOutput("envDredgeSub"),
              uiOutput("envCorrNote"),
              # export-only chrome: a click on a bar drives the overlay (server
              # source="envrank"), so this chart isn't pinned — just give it the
              # download toolbar + the .smt-pinnable box so it exports cleanly.
              div(class = "smt-toolbar",
                tags$button(type = "button", class = "smt-snap-btn",
                  onclick = "window.smtSave('envDriverRankBox','neon-beetle-driver-rank-<site>_<date>.png')",
                  bs_icon("download"), " Download chart")),
              div(class = "smt-pinnable", id = "envDriverRankBox",
                spin(plotlyOutput("envDriverRank", height = "300px"))))),
          tags$details(class = "env-overlay-details",
            tags$summary(bs_icon("sliders"), " Overlay a driver on the activity curve, with custom lead time (advanced)"),
            div(class = "env-pop-bar",
              div(class = "env-pop-row",
                div(class = "env-pop-sel",
                  selectInput("envLayer", label = tagList(bs_icon("cloud-drizzle-fill"), " Overlay a driver on the activity curve"),
                              choices = c("None" = "none"), width = "100%"),
                  uiOutput("envSplitNote")),
                div(class = "env-pop-lag",
                  sliderInput("envLag", tagList(bs_icon("hourglass-split"), " Lead time (months)"),
                              min = 0, max = 12, value = 0, step = 1, width = "100%"),
                  div(class = "env-lag-hint", "0 = same month · 3 = driver leads by 3 months"))),
              uiOutput("envSourceNote")))),
        card(full_screen = TRUE,
          card_head("activity", "Activity-density by month (catch per 100 trap-nights)", chip = scope_chip(),
            info_pop("Seasonality",
              p("Mean ", tags$b("catch per 100 trap-nights"), " by calendar month, the whole-community activity curve, pooling ", tags$b("every ground beetle (Carabidae) trapped"), " at this site, including records left at genus/family. Toggle to split it by the top species."),
              p("Traps left open more than 3 weeks are left out, so a trap open for months cannot drop all its trap-nights into the month it was collected."))),
          div(class = "season-toggle",
            checkboxInput("seasonBySpecies", "Split by species", value = FALSE)),
          pinnable_chart("seasonPlotBox", "seasonality", "seasonPlot", height = "440px",
            hint = "Tap a month to pin it"),
          effort_caption("Catch per 100 trap-nights by month, all years pooled, with traps left open more than 3 weeks left out.")),
        card(full_screen = TRUE,
          card_head("grid-3x3", "Phenology heatmap, each species' active months", chip = scope_chip(),
            info_pop("Phenology heatmap",
              p("Top species (rows) × calendar month (columns); each cell is that month's ", tags$b("catch per 100 trap-nights", .noWS = "after"), ", darker = more active. A month sampled but with none of that species is a real ", tags$b("0", .noWS = "after"), "; a month never sampled is left ", tags$b("blank"), " (a gap, not a zero). The pooled activity curve above hides that species peak at different times."))),
          spin(plotlyOutput("phenoHeat", height = "420px")),
          effort_caption("Each cell is catch per 100 trap-nights for one species and month, all years pooled, with long deployments left out.")),
        conditionalPanel("input.envLayer && input.envLayer != 'none'",
          card(full_screen = TRUE,
            card_head("bullseye", "Environmental response, activity vs the driver",
              info_pop("Response scatter",
                p("Each point is one month: its ", tags$b("catch per 100 trap-nights"), " against the selected driver's value (with your ", tags$b("lag"), " applied). A rising cloud means more beetles when the driver is high; the dashed line is an OLS fit, the same signal as the ranking above, shown as a shape so you can spot thresholds."))),
            spin(plotlyOutput("envScatter", height = "400px"))))
      ),

      nav_panel(
        title = tagList(bs_icon("graph-up-arrow"), " Trends"), value = "trends",
        uiOutput("trendVerdict"),
        card(full_screen = TRUE,
          card_head("graph-up-arrow", "Catch-per-effort by year, with fitted trend", chip = scope_chip(),
            info_pop("Inter-annual trend",
              p("Annual ", tags$b("catch per 100 trap-nights"), " (or raw counts when a bundle lacks effort), with an ordinary-least-squares trend line."),
              p("The verdict above comes from the slope and its p-value. Short series (a few years) are noisy, so read the direction, not the decimal."),
              p("A hollow marker is a year with a partial season, when some of the usual trapping months were not sampled. A trend is called clear only if it also holds with those years left out."),
              p("A grey marker is a thin year: under half the site's median trap-nights. A year whose trap-nights came mostly from traps left open more than 3 weeks has no value. So does a year with no ground beetle record in any trap, because the data cannot tell traps that caught none from samples never sorted. Thin years and years with no value are left out of the trend line."),
              p("Dashed lines mark NEON design changes and light bands mark gaps in sampling; hover a label for its note."))),
          pinnable_chart("trendPlotBox", "trend", "trendPlot", height = "440px",
            hint = "Tap a year to pin its catch"),
          effort_caption("Catch per 100 trap-nights each year, with traps left open more than 3 weeks left out; grey years stay out of the trend line."))
      ),

      nav_panel(
        title = tagList(bs_icon("map-fill"), " Biogeography"), value = "biogeo",
        div(class = "tab-head",
          div(class = "tab-head-text",
            h3("Ground beetles across NEON"),
            p("Each marker is a NEON site with beetle data. With no species picked every site gets the same dot; choose a species to map its range, sized by catch per 100 trap-nights. Tap a site to load it.")),
          div(class = "map-controls",
            # "All sites" is RANGE_ALL (global.R), a value of its own, so
            # selectize lists it and its screen reader plugin labels and announces
            # it. Backspace sends "", which server.R also reads as all sites
            # (range_species()), and the placeholder then keeps the words on the
            # field (scripts/test_server_restore.R, case x).
            selectizeInput("rangeSpecies", tagList(bs_icon("search"), " Map a species' range"),
                           choices = RANGE_ALL, width = "280px",
                           options = list(placeholder = names(RANGE_ALL))))),
        uiOutput("biogeoVerdict"),
        spin(leafletOutput("map", height = "540px")),
        effort_caption("With a species picked, dot area is its catch per 100 trap-nights at each site, scaled to its best site; the hover gives the raw count and the trap-nights."),
        card(full_screen = TRUE,
          card_head("diagram-2", "Community ordination, who resembles whom", chip = scope_chip(all = TRUE),
            info_pop("PCoA ordination",
              p("Every point is a ", tags$b("site × year"), " beetle community in ", tags$b("catch per 100 trap-nights", .noWS = "after"), ", placed by ",
                tags$b("Bray–Curtis"), " dissimilarity (PCoA) so similar communities sit close together. A year with fewer plots or bouts is not read as a change in composition."),
              p("Points from the same site/biome cluster, the carabid biogeography signal. Computed across all bundled sites."))),
          pinnable_chart("ordPlotBox", "ordination", "ordPlot", height = "440px",
            hint = "Tap a point to reveal that site \U00D7 year community"),
          effort_caption("Each point is one site-year community in catch per 100 trap-nights, with long deployments and years with no rate left out.")),
        card(full_screen = TRUE,
          card_head("award", "Indicator species, each site's signature beetles", chip = scope_chip(all = TRUE),
            info_pop("Indicator value (IndVal)",
              p("The ", tags$b("Dufrêne–Legendre IndVal"), " (0–100) flags species that are both ",
                tags$b("concentrated in"), " and ", tags$b("reliably found at"), " one site."),
              tags$ul(
                tags$li(tags$b("Specificity", .noWS = "after"), ": share of the species' catch per 100 trap-nights (mean over plot-years) that's at that site"),
                tags$li(tags$b("Fidelity", .noWS = "after"), ": share of that site's plot-years with at least 5 collections where it turns up")),
              p("High on both = a genuine signature of that place. Computed across all bundled sites; samples are plot × year."))),
          spin(DT::DTOutput("indicatorTable")),
          effort_caption("Specificity uses catch per 100 trap-nights; fidelity counts only plot-years with at least 5 collections.")),
        card(card_head("table", "Site comparison", chip = scope_chip(all = TRUE)),
             spin(DT::DTOutput("siteTable")),
             effort_caption("Individuals are raw totals and catch per 100 trap-nights allows for effort, but sites differ in habitat and years sampled, so neither column is a ranking."))
      ),

      nav_panel(
        title = tagList(bs_icon("search"), " Search"), value = "search",
        div(class = "tab-head",
          div(class = "tab-head-text",
            h3("Search the network"),
            p("Look across every NEON site at once. Find one beetle and see everywhere it has been caught, or pull up the sites that match a number."))),
        div(class = "search-modeswitch",
          radioButtons("searchMode", NULL, inline = TRUE,
            choices = c("Find a beetle" = "taxon", "Filter sites" = "thresh"),
            selected = "taxon")),

        # (a) FIND A TAXON ---------------------------------------------------
        conditionalPanel(
          "input.searchMode == 'taxon'",
          card(
            card_head("bug", "Find a beetle, see where it lives", chip = scope_chip(all = TRUE)),
            div(class = "search-controls",
              selectizeInput("searchTaxon", "Pick a beetle (type to filter)",
                             choices = NULL, width = "420px",
                             options = list(placeholder = "Start typing a species name..."))),
            uiOutput("searchTaxonCount"),
            div(style = "width:100%;", DT::DTOutput("searchTaxonTable")),
            p(class = "search-caption",
              "Activity-density is catch per 100 trap-nights at that site, a within-site activity index, not an absolute population density. Sites differ in habitat and effort, so read it as where a beetle turns up, not a ranking of how many there really are.")
          )
        ),

        # (b) THRESHOLD QUERY ------------------------------------------------
        conditionalPanel(
          "input.searchMode == 'thresh'",
          card(
            card_head("funnel", "Filter the network", chip = scope_chip(all = TRUE)),
            div(class = "search-controls",
              radioButtons("searchThreshKind", NULL, inline = TRUE,
                choices = c("Introduced (European) species, and where" = "intro",
                            "Activity-density over a cutoff" = "ad"),
                selected = "intro"),
              conditionalPanel(
                "input.searchThreshKind == 'ad'",
                numericInput("searchAdMin", "Activity-density at least (per 100 trap-nights)",
                             value = 5, min = 0, step = 1, width = "320px"))),
            uiOutput("searchThreshCount"),
            div(style = "width:100%;", DT::DTOutput("searchThreshTable")),
            p(class = "search-caption",
              "Introduced carabids are established non-native European species (Bousquet 2012; Lindroth 1961-69). Their rank adds provenance context but does not diagnose site health. Activity-density is catch per 100 trap-nights, a within-site index, not an absolute density.")
          )
        )
      ),

      nav_panel(
        title = tagList(bs_icon("info-circle"), " About"), value = "about",
        uiOutput("aboutPanel")
      )
    )
  )),

  # ---- footer ------------------------------------------------------------
  div(class = "ddl-footer",
    p(HTML("Built by <strong>Desert Data Labs</strong> · Tucson, AZ · get in touch →"),
      tags$a(href = "mailto:desertdatalabs@gmail.com?subject=NEON%20Ground%20Beetle%20Tracker",
             "desertdatalabs@gmail.com")),
    p(style = "font-size:12px;opacity:.85",
      "Data: NEON Ground Beetles sampled from pitfall traps (DP1.10022.001). Not affiliated with NEON, Battelle, or the NSF. An educational data-exploration tool.")
  )
)
