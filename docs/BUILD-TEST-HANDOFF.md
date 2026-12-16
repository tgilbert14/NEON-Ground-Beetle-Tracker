# Ground Beetle Tracker build/test handoff

This is the durable cross-session record for the application's scientific contract,
generated data, release state, and publication evidence. Read it before work and
re-read the latest entry immediately before revising it.

## Product and release identity

- Repository: `tgilbert14/NEON-Ground-Beetle-Tracker`
- Watched branch: `main`
- Data product: NEON `DP1.10022.001`, Ground beetles sampled from pitfall traps
- Production source: `9680014e647580a67932988e7ac0bb89560c8172` (PR #24 merge)
- Audited data/science authority: `9680014e647580a67932988e7ac0bb89560c8172`
  (species key, 2023 verdict rule and pinned derived indexes; site bundles
  unchanged since `a615d6cdf550ea19ea13448bd234004f94de312e`)
- Historical audit source: `ff82104db2fb944af897df9c12dc2cff108ce52e`
- Pages: <https://tgilbert14.github.io/NEON-Ground-Beetle-Tracker/>
- Connect: <https://019ec8ff-2a4b-e0e9-871d-07a047a571d3.share.connect.posit.cloud/>
- Connect content ID: `019ec8ff-2a4b-e0e9-871d-07a047a571d3`

## Current release state

**`AUDIT WAVE 2 LIVE / PRODUCTION VERIFIED BY HEADLESS HARNESS / DRIVER INGESTION
HELD`** as of 2026-10-21 22:15 MST (2026-10-22 05:15 UTC). PR #24 merged exact
head `eb9351c` as `9680014`; exact-head CI, merged-main CI, Pages and the production
smoke check passed, and the deployed Connect app was measured live (entry below).
Species richness is now keyed on the binomial, the cross-site rank stays HELD and
is not shown, and trend verdicts that rest on the non-comparable 2023 value are no
longer called statistically clear. The 2026-08-05 state below is kept as history.

Previous state: **`PASS 5 COMPLETE / PRODUCTION VERIFIED / DRIVER INGESTION HELD`**
as of 2026-08-05 MST. Current runtime authority is exact `main` lifecycle-repair merge
`a5d3e0efe0aada84ccbaf7f2e3fb6c38d13ec54c`; audited data/science authority
remains `a615d6cdf550ea19ea13448bd234004f94de312e`.

- The deployed family contains 46 opportunity-complete bundles, 100,163 rows,
  33,012 independent field-effort anchors, and 67,151 catch rows. Valid
  zero-Carabidae bouts and individualID expert reconciliation are release-tested.
- The R 4.5.2 manifest covers 112 runtime files and 91 packages. Its deterministic
  search index records `built = NA_character_`; two independent R processes must
  reproduce identical bytes before a refresh candidate can publish.
- Reviewer-authenticated lifecycle PR #20 head CI `31071059592`, merged-main
  validation `31071173398`, Pages run `31071172870`, and semantic-production run
  `31071173390` passed on the exact current runtime family. The earlier science/data
  family remains independently anchored by exact-head CI `30864009177` and
  merged-main validation `30864227238`.
- Signed-in Connect deployment #75 bound the current content to exact `a5d3e0e`
  under R 4.5.2 with all 91 packages. Fresh live QA loaded `DCFS`, exposed the
  expected charts, QC, and downloads, and found no Shiny output error, Startup
  Error, root horizontal overflow, or Plotly unregistered-event warning.
- Pages and Connect serve the matching static moss-and-copper Living Poster with
  one hook, one promise, one CTA, one Driver route, local pinned assets, and the
  registered activity-density claim boundaries.

The remaining hold applies only to a separately reviewed Driver adapter and a
measured eligible join/support analysis; it does not qualify the released app or
its opportunity-complete metric. No Driver artifact byte changed. The July audit
below is retained as historical starting evidence, not current release state.

## 2026-12-15 17:46 MST - partial seasons in the Atlas feed, one cleaning step for a live download, the 2026-12-15 climate layer, draft PR #48 / [Claude]

- **Scope:** branch `feat/partial-season` from `fbd9df3` (PR #46's merge), worktree
  `_b1215/gb`, under `BATCH-2026-12-06-RULES.md` and `BATCH-2026-12-15-BRIEF.md`. Commits
  besides these notes: the climate layer (`b363d32`: `R/climate.R` and
  `scripts/test_climate.R` byte copies, md5 `846fe21e...` and `7d518b0a...`, and the driver
  scan's "shuffle test p >= 0.05" line through `climate_nbsp()`); the partial-season rule
  (`c89f3a9`); the data zip and the docs (`8933dba`); the live-download cleaning
  (`3984780`). No NEON request, no token. R 4.5.2 on this Mac.
- **Climate layer:** at 320, 375 and 390 px on SRER, JORN and DSNY (every tab, the About
  and driver dialogs), 3 of 51 r and p statistics split across lines on `fbd9df3` (all the
  driver scan's "p >= 0.05" at 390 px) and 0 of 51 on the branch; HEAL adds 9, none split.
  Its check in `scripts/test_helpers.R` fails on `fbd9df3`.
- **Partial seasons (lead decision 2026-12-15):** `beetle_season_calendar()` is the one
  calendar the trend's season check and the feed read (the trend objects of all 47 sites
  are identical before and after). `beetle_partial_season()` marks a year with a rate and
  no trap-nights in a core month, gives the share of the usual season missed (median over
  the site's full-season years, a skipped month 0; over every calendar year where no year
  is full) and makes the feed row thin at a share of 0.5 or more. In
  `data/annual_signals.rds` 11 `thin` cells, 160 `note` cells and `thin_rule` change; no
  value or effort; md5 `593ff607...` to `f217e4ec...`, two builds the same bytes. 90
  site-years lack a core month: 10 have no rate, 80 are partial (21 thin already, 59
  tested at 33 sites, 57 at 32 without PUUM). Newly thin: DELA 2017 (0.52), HEAL 2015
  (0.68), KONZ 2015 (0.50 exactly), TOOL 2020 (0.54), UKFS 2015 (0.59), WREF 2020 (0.60).
  Tested `beetle_activity` site-years 356 to 350 (351 to 345 without PUUM).
- **A choice the brief left open:** the 10 site-years with no rate also lack a core month.
  They are not judged (no partial note), as the trend's season check does not judge them,
  and "no Jul bout" would be false of DSNY 2013, which had July to September bouts with no
  carabid. The brief's counts hold either way; judging them would add 20 notes, no flag.
- **Driver card:** moves at the six sites only, none of which states a driver, so no card
  line changes; their tried drivers lose a year (WREF falls to 5, under the floor). JORN
  (n 8, r -0.19, p 0.65) and SRER (n 7, r -0.22, p 0.59) do not move. In a browser at 390
  and 1440 px HEAL's dialog lists "2015 (partial season: no Jun, Jul bout; 68% of the usual
  season's trap-nights missed)" over 8 pairs (9 on `fbd9df3`); JORN and SRER read as on
  `fbd9df3`; no console error, no page overflow.
- **Exports:** the data zip's `effort_by_year.csv` gains `partial_season`,
  `core_months_missed` and `season_share_missed`, and its README states the rule. Saved
  through the app for HEAL: 2015 TRUE, "Jun, Jul", 0.684. The modal and the PDF keep
  their table.
- **Live download:** `fetch_neon_beetles()` returned `assemble_beetles()` output as it
  came. Run on `fbd9df3` with a stand-in loader, the live table lacked date, year, ym,
  mon, species_level and scientificName_verbatim, kept a subspecies apart, had no source
  tag and kept the sort record. Now the refresh's plain-column loop is
  `beetle_plain_columns()` in `R/helpers.R` (the 47 bundles are identical under the old
  loop and the new function), used by `scripts/refresh_data.R` and the live path, and
  `load_site_bundle()` and `fetch_neon_beetles()` both end in `beetle_site_table()`.
  `scripts/test_live_load.R` feeds one made-up download through both paths and requires
  identical tables.
- **Checks that fail on the old code:** `scripts/test_annual_signals.R`,
  `scripts/test_helpers.R`, `scripts/test_live_load.R` and `scripts/verify_bundle.R` fail
  on `fbd9df3`; the partial-season checks also fail on the boundary as `>`, with no
  fallback, with no-rate years judged and with one note dropped; the export checks fail
  on `c89f3a9`'s `server.R` and `R/sampling_notes.R`.
- **Commands:** `Rscript --vanilla scripts/build_annual_signals.R`, the four test files,
  `Rscript --vanilla scripts/verify_bundle.R`, `node ci/manifest.mjs fix`,
  `NODE_PATH="$(npm root -g)" BOOT_PORT=8712 bash ci/local.sh` (passed, 88 s: verify, boot,
  phone at 390 px, manifest). CI run `49686609726` passed on `6273539` in 4 minutes.
- **The refresh candidate:** run `49678623048` finished green and left `a320e02` on
  `automation/ground-beetle-data-refresh` (47 bundles, both indexes, the manifest; not the
  feed). Read only, in scratch: on its bundles this branch's feed has the same bytes and
  the tests, the index drift check and verify pass. Whichever merges second reruns
  `node ci/manifest.mjs fix`.
- **Not verified:** a real live download (no NEON request), the deployed app, the Atlas
  reading the new thin rows.
- **Next action:** the lead reviews the draft PR, including the no-rate choice above.

## 2026-12-09 14:35 MST - the refresh records whether each collected trap sample was sorted (Phase A: record and print), draft PR #46 / [Claude]

- **Scope:** branch `feat/sort-status` from `038c105` (PR #45's merge), worktree
  `_b1209/gb-sorted`, under `BATCH-2026-12-06-RULES.md`, `BATCH-2026-12-09-ADDENDUM.md` and
  `GB-SORTED-BRIEF.md`. Four commits besides these notes: the record (`581de39`:
  `R/helpers.R`, `manifest.json`); the review lines (`b52dca6`: `scripts/sort_review.R`,
  `scripts/refresh_data.R`, `scripts/verify_bundle.R`, `.gitignore`); the tests (`27b3915`:
  `scripts/test_sort_status.R`, `ci/test.sh`); the table's upload (`85c04af`: one step in
  `.github/workflows/refresh-data.yml`; the token probe, the publish gate and the review
  branch untouched). No file under `data/` or `data-sample/` changed: the trees are
  `31a8ddd...` and `8bb07af...` on `038c105` and on the branch. No NEON request, no token.
  R 4.5.2 on this Mac.
- **The record (bundle schema 2):** `assemble_beetles()` keeps, beside the rows, the
  attribute `sort_evidence`. It holds one row per collected trap sample (sampleID,
  sampleCondition, samplingImpractical, cupStatus, lidStatus, fluidLevel and sampleFate,
  where a column the download lacks is NA with one printed line, none for sampleFate; the
  carabid, invertebrate bycatch, vertebrate and other `bet_sorting` rows it holds and how
  many are pooled; `sort_status`; `trap_level_year`), the sampleType tally of every sorting
  row before the carabid filter, the rows by join (sampleID; then plot, trap and date; then
  plot and date for a row with no trapID, shared by every collected trap of the plot-bout)
  and the rows that match no collected trap. The sampleType lists are one constant,
  `BEETLE_SORT_TYPES`, matched lower-case and trimmed; a value in no list is printed with
  its count and counts as none of the three. Each effort anchor gets its plot-bout's
  `sort_status` (its best trap, in the order carabid, sorted_no_carabid, vertebrate_only,
  none) and `trap_level_year`; catch rows hold NA. Attribute `bundle_schema` is 2; a bundle
  without it reads as schema 1 and loads as today. `clean_beetle()` drops both attributes.
- **A grain the brief did not describe:** the brief puts a status on each trap's effort
  anchor; the bundle has one anchor per plot-bout (3 or 4 traps), and `verify_bundle.R`
  refuses a second. The trap grain lives in the attribute and the anchor carries the
  plot-bout's summary. The lead confirms it or picks another option before Phase B.
- **Nothing reads it:** the no-change case in `scripts/test_sort_status.R` computes 26
  results (site index, site-years, plot-bouts, rates, trap-nights, kept ratio, community,
  taxon QA, seasonality twice, occupancy, accumulation, phenology, rank, trend, QC, five in
  a date window, a two-site matrix, ordination, indicators, the species table) and the
  Atlas feed from saved files. It computes them from the bundle without the record, as
  built, and with the columns and the record scrambled: all identical. Three mutations
  each fail it: the effort roster drops anchors whose status is none; `clean_beetle()`
  keeps the record; a trap-level year changes the no-record rule.
- **Dry run without NEON:** raw-shaped tables rebuilt from the 47 committed bundles, with
  invented bycatch, vertebrate and condition values (shape and scale, not data), went
  through `scripts/refresh_data.R` with a stand-in `loadByProduct()`: exit 0 in 8 s and 47
  schema 2 bundles, each equal to the committed one once the two columns and two attributes
  are removed. Rebuilt from them, `data/annual_signals.rds` has the committed bytes (md5
  `593ff607...`), and the precomputed and search indexes the same content (their
  fingerprints differ, as the bundle bytes do). `ci/local.sh` passed on that copy (verify,
  boot, phone at 390 px). The 47 bundles grew from 422 KB to 710 KB on the invented values.
- **Checks that fail on `038c105`:** all 11 cases of `scripts/test_sort_status.R` (the
  brief's ten and the review case), run on `git archive 038c105` plus the test file: 11 of
  11 FAIL.
- **What a refresh prints**, at the end of `scripts/refresh_data.R` and in
  `scripts/verify_bundle.R`, never a failure: the sampleType counts with values in no list
  marked; the rows by join and the rows that match no collected trap (the first five
  named); field columns the download lacks; collected traps by status; site-years with no
  carabid and no sorted_no_carabid trap; trap-level site-years with more than 10% of traps
  none; sampleCondition and samplingImpractical other than OK; DSNY 2013, OSBS 2013 and
  YELL 2022 by name; the per site-year table. The table is also
  `sort-status-by-site-year.csv` in the staging folder, kept 30 days as the run artifact
  `ground-beetle-sort-status-<sha>`; a local refresh into `data/sites` writes
  `refresh_sort_status.csv` at the repo root (ignored). The build job's run summary gets a
  heading and three lines: the sampleType counts, the rows by join, the three named
  site-years. On the committed bundles verify prints "none of the 47 site files carries it
  (bundle schema 1); the next refresh adds it".
- **Commands:** `Rscript --vanilla scripts/test_sort_status.R`,
  `Rscript --vanilla scripts/verify_bundle.R`, the base run, three mutations and the dry run
  in scratch, `node ci/manifest.mjs fix`,
  `NODE_PATH="$(npm root -g)" BOOT_PORT=57924 bash ci/local.sh`.
- **Local:** `ci/local.sh` passed (75 s): 11 of 11 sort cases, verify OK, boot ok, phone ok
  (HARV 720 ms after Explore), manifest matches. CI run `48409377294` passed on `85c04af`
  in 8 minutes: the 11 sort cases, verify with the schema 1 line, boot, the manifest.
- **Seen, not changed:** `docs/SCIENCE-CONTRACT.md` still says the data cannot tell traps
  that caught none from samples never sorted. That stays true while no rule reads the
  record, and it is the sentence Phase B revisits.
- **Not verified:** the sampleType spellings (only "carabid" and "other carabid", which
  ecocomDP keeps as carabids, and the user guide's "invert bycatch" have a source; the rest
  are guesses), the field column names and values, whether `bet_fielddata` has sampleFate,
  how many sorting rows lack a sampleID, whether arrow-backed strings in a real download
  save as plain vectors inside the record (arrow is not installed here), the real growth of
  the bundles, the deployed app.
- **Phase B is waiting on a refresh.** No rule reads the record. The first full refresh
  after the merge, run by hand or the scheduled run on Saturday 2027-01-02 at 06:17 Phoenix,
  prints the review and keeps the table; the lead reads both and decides Phase B.
- **Next action:** the lead reviews draft PR #46 and the grain, merges or asks for a change,
  then runs the refresh (`gh workflow run refresh-data.yml --repo
  tgilbert14/NEON-Ground-Beetle-Tracker --ref main -f skip_download=false`) or waits for the
  schedule. The run pushes `automation/ground-beetle-data-refresh`, never `main`, and a
  person merges that.

## 2026-12-09 13:10 MST - "All sites" has a value of its own in the range picker; the heatmap note and r and p values fit a phone; dialogs give focus back, draft PR / [Claude]

- **Scope:** branch `fix/range-all-sites` from `dc4c7bd` (PR #44's merge), worktree
  `_b1209/gb-range`, under `BATCH-2026-12-06-RULES.md`, `BATCH-2026-12-09-ADDENDUM.md`,
  `GB-RANGE-BRIEF.md` and the lead's `DIALOG-FOCUS-BRIEF.md` with its template note. Five
  commits besides this entry: the range picker (`877f8bd`: `global.R`, `ui.R`, `server.R`,
  case (x) in `scripts/test_server_restore.R`); the heatmap note (`127fbef`, `server.R`); r
  and p on one line (`27e4fe7`: `server.R`, `scripts/test_helpers.R`); dialog focus
  (`1f9a930`: `www/dialog-focus.js`, `ui.R`, the digest lists in `global.R` and
  `scripts/build_digest.sh`, `ci/phone.mjs`, `ci/README.md`, `ci/app.conf`, `README.md`),
  then the block's version 4 and the template's version 2 (`046869d`). Each carries
  `manifest.json` (119 files). Data files, workflows, the release and the
  Driver artifacts are unchanged: `data/annual_signals.rds`, `data/precomputed.rds` and
  `data/search_index.rds` are `cmp`-identical to `dc4c7bd` (md5 `593ff607...`,
  `50a0af7b...`, `6c649b3a...`). No NEON request, no token. R 4.5.2 on this Mac;
  Playwright Chromium with NEON hosts blocked, `dc4c7bd` and the branch side by side.
- **The range picker on `dc4c7bd`:** the list was filled with `c("All sites" = "", ...)`,
  and selectize leaves an entry whose value is "" out of its list: 701 species and no "All
  sites" in 0 of 18 opens at 1440 px (mouse) and 390 px (taps). Once a species was picked,
  ArrowUp stopped on the first species and Backspace put the species back on blur, so the
  map stayed on that species' sites (21 for *Harpalus pensylvanicus*).
- **The fix:** `RANGE_ALL <- c("All sites" = "(all)")` and `range_species()` in `global.R`,
  on `COMPARE_NONE` and `compare_site()`. `ui.R` builds the entry with `selectizeInput()`
  and the placeholder; `server.R` fills the list with it first and selected, still on the
  client; the map and the gold ring read the picker through `range_species()`, which takes
  the entry's value, "" and an unknown species as all sites.
- **The picker on the branch:** 702 options, "All sites" first with its role and id, at
  both widths. Picking it, ArrowUp and Enter, Backspace, a tab switch and a switch to JORN
  each draw all 47 sites at one size with the ring; `?site=HARV`, the same link after a
  species pick and the remembered site open on "All sites". 0 console errors.
- **The heatmap note:** on `dc4c7bd` an annotation at the plot area's left edge, after the
  species names, on one line: 97 px past a 320 px screen and 83 to 85 px past 390 px, over
  the upright month labels; it fit at 1440 px. Now it is the chart's title, placed from the
  figure's left edge (`xref = "container"`) on two lines at the same 11 px, the app's
  caption size. It ends 48, 118, 168 and 1168 px inside the chart at 320, 390, 440 and
  1440 px, its top is 3 px inside the figure and its bottom 7 px above the month labels (21
  at 1440 px), the same at all 47 sites at 320 px. plotly draws a two-line title one line
  higher than a one-line title and title automargin moves it up again, so pad t is 14 and
  the top margin 72.
- **r and p values:** five sentences print "r = " or "p = " as HTML outside the driver card:
  the trend verdict, the driver scan's "best of 39 driver×lag · p = 0.59" line and
  the three luck sentences of its honest note (one shows at a time). Each passes through
  `climate_nbsp()` once, where it becomes HTML; `fmt_p()` and `trend_fail_clause()` stay
  plain text for the PDF and the plain-text checks. Split statistics by
  `Range.getClientRects()` at 320, 375 and 390 px on `dc4c7bd`: SRER 2, 1, 1; DSNY 2, 1, 2;
  JORN 3, 1, 2 (15); BLAN 2, 1, 1. On the branch: 0. The driver ranking's hover ("r = ") is
  plotly SVG text, which never wraps.
- **Dialogs (8 `showModal()` calls):** the first-visit welcome and How it works (`#help`)
  share one dialog; How this site was sampled (`.how-sampled-link`, in every effort caption
  and the About tab); About this site (the picker popup's button); Records for a species (a
  community bar); a site-year community (an ordination point); This site's climate driver
  (`#climDetail`); Methods & sources (`#methodsModalBtn`). `www/dialog-focus.js` is the
  suite's block, version 4 (md5 `8f62d373fa194fc91c31a124a2ef33ed`), loaded after
  `pincards.js`; `ci/phone.mjs` is the template's version 2 (md5 `e36cabf3...`). At 1440
  px focus is back on `#help`, the sampled link, the popup's About
  button, `#climDetail` and `#methodsModalBtn` after Escape and after each dialog's own
  close button, and one Tab goes on to the next control; on `dc4c7bd` it is on BODY each
  time and Tab goes to "Skip to main content". With no opener (the first visit, a chart
  mark) focus stays on BODY. Check 5d: with "change site" focused from the keyboard and the
  page scrolled down, a community bar or an ordination point dialog leaves the page where it
  was (326 and 1267 px at 1440 px, 943 and 1814 px at 390 px) with focus on BODY, as on
  `dc4c7bd`; version 3 sent focus back to "change site" and the page to 306, 63, 52 and
  205 px. The About dialog's "Explore this site's data"
  button removes its own opener with the popup: focus on BODY, no console error. No dialog
  opens from inside a dialog; a stand-in (the sampled dialog sent while the climate dialog
  is open) leaves the page at `overflow: hidden` and a wheel moves it 0 px on `dc4c7bd`,
  800 px on the branch. Bare show and hidden events on a div move no focus. The pinned
  card, the popovers, the cover's "Pick a place" link and the skip link move focus as on
  `dc4c7bd`. At 390 px the first-visit dialog and How it works close with no console error
  and no sideways scroll.
- **Checks that fail on `dc4c7bd`:** case (x) (map, ring, constant, no literal, build,
  refill, readers: all seven fail there), and 15 mutations, each caught (an empty value,
  another label, the value or label written in by hand, `allowEmptyOption`, no placeholder,
  `selectInput()`, the entry last, an empty or missing selection, a list built on the server,
  raw reads in the map and the ring, two weaker helpers); four `climate_nbsp()` checks in
  `scripts/test_helpers.R` (the count of calls, now 10, and the three places), and 9
  mutations, each caught; the template's dialog check with the two openers in
  `ci/app.conf` (7 failures, focus on BODY).
- **Commands:** scratch Playwright probes (picker, a11y, restore, heatmap note, split
  statistics, dialogs by hand), `stat-sentences.R` (every `renderUI` output at 46 sites in
  `testServer`), two mutation harnesses, `node ci/manifest.mjs fix`,
  `NODE_PATH="$(npm root -g)" BOOT_PORT=7954 bash ci/local.sh`.
- **Local:** `ci/local.sh` passed (85 s, with version 4): boot ok; phone ok (HARV 713 ms
  after Explore, focus back on `#methodsModalBtn` and `#climDetail` after Escape and Close
  at 1440 px and on `#methodsModalBtn` at 390 px); manifest 119 files match. CI run
  `48396012847` passed on `e51e6ce`, before version 4.
- **Seen, not changed:** the help dialog has no Close button in a footer (its own button is
  "Pick a site"), so the template's Close pass cannot run on it and it is not in
  `DIALOG_OPENERS`. The driver scan's sub line breaks "p ≥ 0.05" at 390 px at 4 of 4
  sites, and BLAN's trend verdict prints "p < 0.001"; `climate_nbsp()` binds neither. A
  mouse click on a trend point made no pinned card in headless Chromium on either build
  (plotly's click event does).
- **Not verified:** the deployed app, WebKit and Firefox, a real phone, a screen reader.
- **Next action:** the lead reviews the draft PR, decides the help dialog's Close pass
  (template or app) and whether `climate_nbsp()` should bind "p <" and "p ≥", and
  merges or asks for a change.

## 2026-12-06 19:40 MST - "(no comparison)" has a value of its own in the compare picker, and the five items seen in PR #43, draft PR / [Claude]

- **Scope:** branch `fix/compare-none-value` from `945de93` (PR #43's merge), worktree
  `_b1206/gb-picker`, under `BATCH-2026-12-06-RULES.md` and `GB-PICKER-BRIEF.md`. Six
  commits, then this entry: the picker (`ead6376`: `global.R`, `ui.R`, `server.R`,
  `scripts/test_server_restore.R`); the site band in a window with no record (`5aa736f`:
  `server.R`, case (viii), and `scripts/check_shell_contracts.mjs`, which now counts ten
  banner spans); the PDF diversity line with no catch (`5ad7bc2`, `R/report_pdf.R`); one
  number of long-deployment days (`e0ec61f`, `R/helpers.R`); "no rate" for a listed species
  with no rated catch (`a0ca6d3`, `R/helpers.R`, `server.R`, case (ix)); the PDF closing
  chart's y-axis title (`5a0c688`, `R/report_pdf.R`). Each carries `manifest.json` and its
  check. Data files, workflows, the release (RELEASE-2026,
  <https://doi.org/10.48443/q9ne-6b77>) and the Driver artifacts are unchanged:
  `data/annual_signals.rds`, `data/precomputed.rds` and `data/search_index.rds` keep md5
  `593ff607...`, `50a0af7b...` and `6c649b3a...`. No NEON request, no token. R 4.5.2 on
  this Mac; Playwright Chromium with NEON hosts blocked, `945de93` and the branch side by
  side at SRER, 1440 px with a mouse and 390 px (Pixel 7) with taps.
- **The picker on `945de93`:** the entry's value was "", which Shiny's
  `selectize-plugin-a11y.js` skips. Opened from an unfocused field the entry had no role or
  id (0 of 3 opens per width); focused, or opened with ArrowDown, `aria-activedescendant`
  and the live region named "ABBY · Abby Road" while the highlight sat on "(no
  comparison)" (0 of 9 opens per width named the entry).
- **The fix:** `COMPARE_NONE <- c("(no comparison)" = "(none)")` and `compare_site()` in
  `global.R`, on Plant Phenology's `CLOCK_ALL_SPECIES` and `clock_species()`. `ui.R` builds
  the entry first with `selectizeInput()` and the placeholder, no `allowEmptyOption`;
  `.siteChoices()` and every refill keep it first; every read of `input$compareSite` goes
  through `compare_site()`, which reads the value, "" (Backspace), NULL, NA, two values, an
  unknown site and the loaded site as no comparison.
- **The picker on the branch:** role, id, `aria-activedescendant` and the live region name
  the entry in 9 of 9 opens per width. Picking HARV draws both sites and toasts once;
  picking "(no comparison)", ArrowUp to the top and Enter, Backspace with the list closed,
  and picking it after a switch to JORN each draw the loaded site alone with no toast. 0
  console errors. `?site=HARV`, the same link after comparing JORN, and the remembered site
  each open with "(no comparison)"; no link or bookmark in the app names a comparison.
- **Checks that fail on `945de93`:** case (vi) (a comparison turned off four ways) and
  case (vii) (constant, no literal, build, refill, readers: all five fail there). 15
  mutations of the branch are each caught: constant (an empty value, another label), no
  literal (the value written into `ui.R`, or into a fallback), build (`allowEmptyOption`,
  no placeholder, `selectInput()`), refill (the entry last, an empty fallback, a refill
  written by hand), readers (four raw reads), and the loaded site kept as its own
  comparison, by (vi).
- **The five items, each with a check that fails on `945de93`:** (1) DSNY 2013-01-01 to
  2013-12-31 (68 sampled plot-bouts, 3,766 trap-nights, no carabid): the band draws with
  "change site", "report (PDF)" and "data + codebook", each 44 px high, in view and on top
  at 390 and 1440 px; the PDF (37,321 bytes) and the zip (9,331 bytes) download with their
  file headers; one line in place of the tiles says what the window holds. On `945de93`
  the band and those controls are absent. Case (viii). (2) The PDF diversity line reads "no
  ground beetle caught" in that window and "no beetle identified to species" when beetles
  were caught and none named; it read "a single-species catch". (3) The long-deployment
  flag reads "28 days" at GUAN 2015-10-19 to 2018-09-16 and "this plot-bout ... 28 days" at
  DSNY 2013; YELL keeps "118 to 119". (4) *Stenocrepis mexicana* at DSNY 2013-08 to
  2014-12 (one individual, from a 28-day deployment, so no rate, as for 8 species-sites in
  the search index) stays on the chart, since it was caught, named and counted in richness;
  its bar, hover, card and the overview line print "no rate" where they printed "NA".
  Case (ix) and a `rate_text()` check. (5) The closing chart's y-axis title is "/100 TN",
  the unit the report's species table defines; the subtitle still spells it out. The old
  title (1.03 in) ran past its panel in 38 of the 47 full-coverage reports, 15 of them at
  1.6 in (panel 0.75 in), where it reached the subtitle (DELA, YELL). Over the 47 sites the
  layout logs (page counts, each chart's place) are byte-identical to `945de93`'s, no chart
  reaches the footer, and only the closing chart's page differs in text and pixels.
- **Commands:** `Rscript --vanilla scripts/test_helpers.R` and
  `scripts/test_server_restore.R`, scratch Playwright probes (picker, a11y modes, restore,
  band, bar labels), a mutation harness over 15 copies, a 47-site layout log with
  `pdftotext` and `pdftoppm -r 50` page by page and `cmp`, `node ci/manifest.mjs fix`,
  `NODE_PATH="$(npm root -g)" BOOT_PORT=7795 bash ci/local.sh`.
- **Local:** the first `ci/local.sh` run stopped on `check_shell_contracts.mjs` (9 banner
  spans expected, 10 found, the band's new line); with the count at 10 it passed (56 s):
  boot ok, phone ok (HARV 614 ms after Explore), manifest 118 files match.
- **Seen, not changed:** at 390 px the Seasonality heatmap's note "monthly avg /100
  trap-nights · 2015–2023 pooled" runs 83 px past the right edge and is cut off
  (`server.R`, the note in `phenoHeat`), on `945de93` and here alike. In the PDF a species
  with no rate prints "-" in the species table and has no bar in the community chart.
- **Not verified:** the deployed app, WebKit and Firefox, a real phone, a screen reader
  (the a11y markup was read from the DOM), and the fonts on Connect Cloud's host (the
  y-axis check runs on CI's ubuntu-22.04).
- **Next action:** the lead reviews the draft PR and merges it or asks for a change.

## 2026-12-06 17:50 MST - the no-record rule reads the whole record through a date window; the PDF chart clears the footer, PR #43 / [Claude]

Amended 2026-12-06 18:15 MST after the lead's second review (the window fix accepted; the
PDF left one dated note alone on a fourth page and grew eight reports): the **PDF footer**
bullet below is rewritten for commit `733d26a`. Amended again at 18:20 MST with the lead's
two decisions (**Lead's decisions**, below) and the change they asked for.

- **Scope:** the lead's review of PR #43, which is not merged: the no-record rule moved with
  the date window. Same worktree and branch (`_b1206/gb-pooled2`, `fix/no-record-pooled-rule`,
  on top of `802f262`), same rules file. The lead's answers: DSNY's partial-season line stays
  (option a), and a made-up site with no carabid record in any year has no pooled rate
  (accepted, it follows from the rule). Four commits before this entry: the window rule
  (`R/helpers.R`, `global.R`, `scripts/test_helpers.R`, `docs/SCIENCE-CONTRACT.md`,
  `manifest.json`); the PDF footer (`R/report_pdf.R`, `manifest.json`); the README climate
  cell and the 2023 sentence the copy scan flagged (`README.md`); the no-record listing line
  (`scripts/verify_bundle.R`); then this entry with a `docs/DRIVER-KNOWLEDGE-PACKAGE.md`
  addendum, decision NONE (`ec9c23b`). Second review: `733d26a` (`R/report_pdf.R`,
  `manifest.json`) and this amendment. Data files, workflows, the release (RELEASE-2026,
  <https://doi.org/10.48443/q9ne-6b77>) and the Driver artifacts are unchanged. No NEON
  request, no token. R 4.5.2 on this Mac.
- **The defect, reproduced:** `load_site()` (`server.R`) cuts the rows to the window before
  any pooled helper runs, so `beetle_plot_bouts()` judged each site-year on the window's rows
  only. GUAN 2015-10-19 to 2018-09-16: 100 of 360 plot-bouts flagged, 14,000 trap-nights in
  the rate against 18,186. A property check over 648 windows at all 47 sites (each year cut
  before its first record, after its last, a lone no-record year, random windows): `802f262`
  differs from the whole record's flags in 47 windows at 14 sites, this branch in none.
- **The fix:** `filter_window()` (moved from `global.R` to `R/helpers.R`) marks every row
  with its site-year's answer on the whole table it is given (`mark_record_years()`, column
  `year_has_record`) and then cuts. `beetle_plot_bouts()` keeps the mark wherever a row
  carries it and reads its own plot-bouts where none does. The rule is still written once.
- **Row subsets that feed the pooled helpers (grep of `server.R`, `R/report_pdf.R`,
  `R/climate.R`, `global.R`, `R/helpers.R`):** every server output and the PDF read
  `rv$data`, the marked window. Subsets inside the helpers (`beetle_effort_rows()`,
  `dd <- d[!is.na(d$ym), ]` in `.beetle_cpn_series()`, the species and sample cuts in
  `community_matrix()` and `indicator_species()`) keep every column, the mark included.
  The compare site (`compareData()`) and the precompute read whole bundles with no mark. The
  empty-window fallback (`d <- d0`) is the whole bundle. The exports (data zip, flag and
  records CSVs) name their columns and leave the mark out. One path is not
  covered: a site with no bundle under `LIVE_FETCH` fetches only the window, so the whole
  record is not there to read; all 47 sites are bundled and the manifest leaves
  `neonUtilities` out: the deployed app never takes that path.
- **Byte identity with `802f262`:** the Atlas feed built twice (md5
  `593ff6078ba8a03e9335fac5d2c0b9c0`) and the search index rebuilt (md5
  `6c649b3ae9d516d198b763c9c2e0579b`) are `cmp`-identical to `802f262`'s; the precompute
  rebuilt on this Mac, with the committed Linux-built ordination and site-years put back as
  on `802f262`, is `cmp`-identical (md5 `50a0af7b1828eaa38769ee1422b9ad53`). No data file
  is changed in the branch.
- **Tests that fail on `802f262`** (this branch's `scripts/test_helpers.R` in an archive of
  `802f262`, with `802f262`'s `filter_window()` from its `global.R` and `assert()` rewritten
  to collect failures): 5 of the 9 new assertions fail there (the window ending before 2019's
  first record keeps 168 trap-nights; May reads a real 0; the window after the last record
  keeps 84; a window of a window keeps 84; GUAN's 360 plot-bouts, none flagged, 18,186). The
  other 4 (whole table, a year with no record in any window, a plain subset judged on its own
  rows, DSNY 2013) pass on both, as guards. The test suite already reads site bundles, so
  GUAN is the real case.
- **The PDF in a window:** GUAN 2015-10-19 to 2018-09-16 on `802f262` reads "19,306
  trap-nights (14,000 in the rates)", *Apenes iviei* 0.04 per 100 trap-nights, detected 2%,
  a monthly chart from May and a driver line over 12 months; on this branch "(18,186 in the
  rates)", 0.03, 1.4%, the chart from April (0, the 2018 bouts before its first record) and
  18 months.
- **DSNY windows** (both commits alike; nothing errors): 2013-01-01 to 2013-12-31 holds 68
  sampled plot-bouts and no beetle. The site band and its tiles do not render (see Seen,
  not changed). Overview shows "No community data", "Not enough sampled plot×bout
  opportunities" for detection, no Meet the beetles cards and one QC flag (one long
  deployment); Seasonality shows "No seasonal data" and "try a wider date window via change
  site"; the verdict lines are empty. Its PDF: 0 species, 0 individuals, 3,766
  trap-nights, "Not enough data for this window" in place of each chart, "Fewer than two
  years in this window - no trend", and page 3's effort table with 2013 marked no rate.
  2013-08-01 to 2014-12-31: 324 individuals, 18 species, 140 plot-bouts and 8,135
  trap-nights, of which 4,901 (2014's, long deployments out) are in the rates; the 39
  plot-bouts of 2013 stay out, as in the whole record. *Pasimachus sublaevis* 81
  individuals at 1.51 per 100 trap-nights; months Apr to Sep; every bar, card and month
  matches the recount.
- **Browser** (Playwright Chromium; `802f262` and this branch side by side from local
  copies, `GBT_LIVE=0`, NEON hosts blocked; each window set in the picker panel's date
  input through its Shiny binding, then Explore this site pressed): GUAN 2015-10-19 to
  2018-09-16, SRER 2017-06-01 to 2019-06-30 and the two DSNY windows at 390 and 1440 px, 16
  sessions, 0 console errors, no R error on any tab, no element wider than the viewport.
  The app has no site-rate tile. Read instead: the trap-nights tile, the overview line,
  every community bar (individuals and rate label), the Meet the beetles cards and every
  point of the monthly chart, against a recount in base R from the bundle with no app code
  (the whole-record rule for this branch, the window-only rule for `802f262`). GUAN here:
  trap-nights tile 19,306; *Apenes iviei* 5 individuals at 0.03 per 100 trap-nights in its
  bar, the overview line and its card; months Apr 0, May 0.024, Jun to Aug 0.065, Sep
  0.038, Oct 0.089, Nov 0.179. `802f262` shows the window-only numbers: 0.04, no April, Jun
  to Aug 0.089, Sep 0.045. SRER: 12 bars at 390 px and 25 at 1440, 6 cards and 8 months
  match on both commits; no SRER year has a zero-catch bout before its first record or
  after its last, and the two rules agree there.
- **PDF footer** (`733d26a`, replacing `f2cb1ff`'s rule): `dbd07ce` held the closing chart
  at a 1.6 in floor, so a full page 2 pushed it over the footer at CLBJ, DSNY, OAES and
  OSBS. `f2cb1ff` moved every chart with less than 1.6 in of room, and with the method
  line printed at every site that was 42 charts and 8 reports grown to 4 pages (DELA's page
  4 held one dated note). Now: (1) the no-record clause prints only when the report's own
  rows hold a no-record plot-bout (`beetle_plot_bouts(d)$no_record`); every other report
  prints `dbd07ce`'s sentence. Full coverage: DSNY, OSBS and YELL print it. Windows (the
  app's path, `filter_window()` on the whole record): DSNY 2013-08-01 to 2014-12-31 and
  OSBS 2013 to 2014 print it; SRER 2017-06-01 to 2019-06-30, DSNY 2015 to 2019, YELL 2014
  to 2021, GUAN and CLBJ windows do not. (2) The chart stays on page 2 at `dbd07ce`'s height
  unless a 1.6 in chart would reach the footer's first line (`footer_height()`); then it
  moves to the top of page 3 and takes the room the effort table and dated notes leave
  there (`sampling_block_top_max()`, the composer's own break rules), from 1.6 to 2.9 in;
  when they do not fit beside a 1.6 in chart, the report runs onto a fourth page anyway and
  the chart takes its full 2.9 in.
  Counted over all 47 sites at full coverage against `dbd07ce` (layout log, then
  `pdftotext` and `pdftoppm` page by page, `cmp`): 0 charts over the footer; 42 reports
  identical to `dbd07ce` on every page in text and pixels; 4 charts on page 3, each at 2.9
  in (CLBJ, DSNY, OAES, OSBS); YELL keeps its chart on page 2, at 1.6 in
  because of its clause line, and its pages 1 and 3 are identical; page counts equal
  `dbd07ce`'s except DSNY and OSBS, 4 pages, because page 3 next to a 1.6 in chart is short
  of room for their 11-row tables and 10 and 9 dated notes by 1.04 and 0.65 in. Pages whose
  content is under 1 in tall (`pdftotext -bbox`): none; DSNY page 4 holds 2.41 in (six
  notes) and OSBS page 4 2.02 in (five). Looked at with `pdftoppm`: DSNY, OSBS, YELL, DELA
  and SRER, and DSNY and OSBS pages 3 and 4 again with the full chart, footers clear on
  every page. The demo bundle and an empty window (DSNY 2013) render without error.
- **Lead's decisions (18:20 MST):** (a) keep the move rule above; (b) give a moved chart its
  full 2.9 in when the report grows a page anyway (done in `012de7e`). The
  evidence behind them: (a) 4 charts on page 3, not 5. YELL with its clause line has 1.570
  in of room, where 14 sites (ABBY, DELA, HARV, JERC, JORN, LAJA, MOAB, NOGP, ORNL, SJER,
  STEI, TALL, UKFS, UNDE) already sat on `dbd07ce`, their 1.6 in charts 0.06 in clear of
  the footer. Moving every chart with under 1.6 in of room (the rule in `f2cb1ff`) moves
  those 15 too: 19 charts on page 3, 28 reports drawn as on `dbd07ce`, DSNY and OSBS still
  4 pages (measured). (b) With a 1.6 in chart, OSBS page 4 held two 2023 notes, 0.68 in.
- **README:** the climate row's "How it is computed" cell names growing-season rain (Apr to
  Sep) at the sites that state no driver for ground beetles, and monsoon rain only at the
  monsoon-desert sites, JORN and SRER, where it is the stated driver (checked against
  `data/driver_priors.csv` and `R/climate.R`). The 2023 sentence the copy scan flagged is
  split in two; the scan's other README findings (lines 70 and 113) are older and untouched.
- **`scripts/verify_bundle.R`** prints one line and does not fail on it: "site-years with
  no ground beetle record in any trap: 3 (DSNY 2013, OSBS 2013, YELL 2022); listed, not a
  failure".
- **Commands:** `Rscript --vanilla scripts/test_helpers.R`, `scripts/verify_bundle.R`,
  the scratch window property check, the overlap count on three trees, `node ci/manifest.mjs
  fix`, `BOOT_PORT=7791 bash ci/local.sh`. Second review: a scratch layout log over all 47
  sites on `dbd07ce`, this branch and the `f2cb1ff` rule; `pdftotext`, `pdftotext -bbox` and
  `pdftoppm -r 50` page by page with `cmp`; windowed reports through `filter_window()`.
- **Local:** `NODE_PATH="$(npm root -g)" BOOT_PORT=7791 bash ci/local.sh` passed on the four
  commits (2 min 52 s): boot ok, phone ok (SRER, then HARV through the picker at 390 px, the
  band named HARV 2,373 ms after Explore), manifest 118 files match. Again on `733d26a`
  (48 s): boot ok, phone ok (HARV 623 ms), manifest 118 files match. Again on `012de7e`
  (48 s): boot ok, phone ok (HARV 616 ms), manifest 118 files match.
- **Seen, not changed:** in a window with no species-level catch (DSNY 2013) the PDF's
  diversity line ends "q0 = - species ... - a single-species catch" (`R/report_pdf.R`, the
  `even_word` line), on `802f262` and here alike. A fix: say "no species-level catch" when
  q0 is 0. In the GUAN window the long-deployment flag reads "stayed open 28 to 28 days on
  average" (`R/helpers.R`, the `sprintf` in the long-deployment flag); a fix: print one
  number when the two round to the same value. And in a window that holds no carabid record
  at all (DSNY 2013) the site band and its tiles do not render (`server.R`, `heroStats`
  returns NULL when `community_table()` is NULL), so "change site", the PDF and the data
  links are not on the page, while the monthly chart says "try a wider date window via
  change site". Same on `802f262` and `dbd07ce`, and any window holding only zero-catch
  bouts reaches it. A fix: draw the band
  and the tiles whenever a site is loaded, with 0 individuals and the window's trap-nights.
  In the 2013 to 2014 window, at 1440 px, the bar for *Stenocrepis mexicana*, whose one
  record there is in a long deployment, reads "NA /100TN" (`server.R`, `commBar` label);
  a fix: print "no rate" when the rate is missing.
- **Not verified:** the deployed app, WebKit and Firefox, a real phone, the live-fetch path.
- **Next action:** the lead merges PR #43 or asks for a change. The four seen-not-changed
  items go to the next pull request in this repo (the lead's call), with one more seen in
  the second review: at 1.6 in the closing
  chart's y-axis title runs into its subtitle (DELA and YELL page 2; the same on DELA's
  `dbd07ce` page 2).

## 2026-12-06 16:50 MST - pooled numbers leave out a year with no beetle record (DSNY and OSBS 2013), draft PR / [Claude]

- **Scope:** the lead's step 2, decision 1 as option A: branch `fix/no-record-pooled-rule`
  from `main` @ `dbd07ce` (PR #42 merged) in its own worktree, under
  `neon-polish-2026-12/BATCH-2026-12-06-RULES.md` and `GB-FOLLOWUP-BRIEF.md`. The rule
  lives in one place, `beetle_plot_bouts()` (`has_record`, `no_record`).
  `beetle_confirmed_plot_bouts()` leaves out the plot-bouts of a site-year with no carabid
  record, `beetle_rate_plot_bouts()` reads it and also leaves out long deployments, and
  every pooled view and the trend's season calendar read one of the two;
  `beetle_site_years()` reads the same columns. Changed: `R/helpers.R`, `R/report_pdf.R`
  (the method line), `server.R` (the export README and an About line), `global.R`
  (`PRECOMP_SCHEMA` 4), `data/precomputed.rds` (site index, species-by-site table and
  indicators rebuilt; the ordination and site-years kept from the committed Linux-built
  file), `data/search_index.rds`, `scripts/build_search_index.R` (comments),
  `scripts/verify_bundle.R`, `scripts/test_helpers.R`, `scripts/test_annual_signals.R`,
  `docs/SCIENCE-CONTRACT.md`, `docs/DATA-TAKEAWAYS.md`, `README.md`,
  `docs/DRIVER-KNOWLEDGE-PACKAGE.md` (addendum, decision NONE), `manifest.json`. Site
  bundles, the release (RELEASE-2026, <https://doi.org/10.48443/q9ne-6b77>) and the
  workflows are unchanged. No NEON request, no token.
- **Commands:** `Rscript --vanilla scripts/precompute.R`, then the committed ordination and
  site-years put back (a scratch splice that stops if either moved; the Mac build differs
  from them by at most 2.8e-15); `Rscript --vanilla scripts/build_search_index.R`;
  `GBT_ANNUAL_SIGNALS_OUT=<tmp> Rscript --vanilla scripts/build_annual_signals.R` three
  times; `scripts/check_index_drift.R`, `scripts/test_helpers.R`,
  `scripts/test_annual_signals.R`, `scripts/verify_bundle.R`; `node ci/manifest.mjs fix`;
  `BOOT_PORT=7791 bash ci/local.sh`.
- **The Atlas feed does not move:** each of the three builds is byte-identical to the file
  on `dbd07ce` (`cmp` clean, md5 `593ff6078ba8a03e9335fac5d2c0b9c0`). The site-years are
  identical at all 47 sites.
- **Before and after** (`dbd07ce`, then this branch):
  - DSNY: site rate 4.67 to 5.10 per 100 trap-nights (43,405 to 39,751 trap-nights in the
    rate; the trap-night tile stays 48,721). *Pasimachus sublaevis* 2.04 to 2.23 per 100
    trap-nights, detected in 34.7% to 37.4% of 923 to 856 plot-bouts. Monthly rates Jul
    4.07 to 4.88, Aug 4.54 to 5.46, Sep 7.54 to 9.47; Mar to Jun and Oct unchanged.
    Accumulation over 964 to 896 plot-bouts (37 species either way). Season calendar: core
    months Jun to Sep become May to Sep, 2021 (no May bout) becomes a partial season, and the
    season check reads p = 0.28, was 0.17. Monthly driver scan: r +0.40 either way,
    permutation p 0.70 to 0.82.
  - OSBS: 4.39 to 4.62 (49,592 to 47,086; tile 52,928). *Pasimachus strenuus* 1.56 to
    1.64. Detection over 1,044 to 995 plot-bouts. Jul 4.73 to 5.32, Aug 4.16 to 4.69, Sep
    4.43 to 4.81. Accumulation over 1,064 to 1,015 (58 species). The season calendar
    (Apr to Sep) and the trend paragraph do not change. Driver scan permutation p 0.34 to
    0.41.
  - YELL: accumulation over 224 to 214 plot-bouts (its 2022 has no record and all 10 of its
    plot-bouts were long, so already out of every rate). Nothing else at YELL moves.
  - Indicators: 36 of 506 rows move, 20 at DSNY and OSBS and 16 at ten other sites by 0.4
    or less; *Oxycrepis crenata* moves from TALL to OSBS (3.6 at both). The largest move is
    *Pasimachus sublaevis* at DSNY, 66.2 to 74.5 (fidelity 77% to 86%). On the national
    table's first page it takes row 12 from *Anisodactylus rusticus* (STER, 70.6), the one
    change SRER shows.
  - Site table: DSNY 4.67 to 5.10, OSBS 4.39 to 4.62; the other 45 rows unchanged (read from
    the rendered table).
  - Search index: trap-nights on the 118 DSNY and OSBS taxon rows and activity-density on 25
    of them; 4 rows re-sort within *Carabidae sp.* and *Dicaelus elongatus*, where a DSNY or
    OSBS row now outranks an ORNL or SOAP row. No other value changes.
  - Unchanged: the trap-night totals, the yearly series, every trend verdict but DSNY's
    season-check p, the site-years, the ordination (377 points) and the feed.
- **For the lead, against the acceptance line:** DSNY's verdict keeps its words ("... but it
  does not hold up when years with a partial season and 2023 are left out (p = 0.28)"), and
  the paragraph under it gains the app's usual line for a partial year, "Years with a
  partial season (here: 2021) are left out of the season check."; the 2021 hover gains
  "Partial season: left out of the season check", and the PDF's trend paragraph gains the
  same line. It follows from 2021's partial status. Left in; options in the pull request.
- **A test changed meaning:** the made-up site in `scripts/test_helpers.R` that was sampled
  and caught nothing kept "a real zero catch rate". With no carabid record in any year it
  now keeps its trap-nights and has no rate, as the contract says.
- **Checks that fail on the old code** (this branch's test files and `verify_bundle.R` run
  in an archive of `dbd07ce`, with `assert()` rewritten to collect every failure):
  `scripts/test_helpers.R`, 20 assertions (the pooled block at DSNY, OSBS and YELL, the
  season check, fidelity, the range map, the made-up site's missing rate);
  `scripts/test_annual_signals.R`, 3 (the made-up site's pooled rate 100 x 78 / 504,
  detection and accumulation over 9 plot-bouts, the July rate and 2016's
  season-standardised value); `scripts/verify_bundle.R` on `dbd07ce`'s indexes, 6 problems
  (DSNY and OSBS `trapnights_rate` and `cpn`, the species-by-site and search-index
  trap-nights); and this branch's `verify_bundle.R` with `dbd07ce`'s oracle function stops
  on the fixture ("the pooled rate must leave out a year with no carabid record (100 x 76 /
  336, not / 504)").
- **Browser** (Playwright Chromium; `dbd07ce` and this branch side by side from local
  copies, `GBT_LIVE=0`, NEON hosts blocked): DSNY, OSBS, SRER and YELL at 390 and 1440 px,
  16 sessions, 0 console errors, no 0-width widget, no element wider than the viewport.
  What changed matches the indexes: at DSNY and OSBS the overview line, community bars,
  detection, accumulation, the driver-scan header, the monthly chart and heatmap and the
  indicator page, and at DSNY the trend paragraph and a hollow 2021; at SRER the indicator
  page only; at YELL the accumulation curve and the indicator page. Downloads at 1440 px:
  the CSV zip changes only in `README.txt` (its time stamp and 4 method lines); the PDF
  changes as the app does, and its method paragraph gains a line at every site, which
  shortens the closing chart by that line.
- **Seen, not changed:** on page 2 of the PDF the closing chart covers the provenance footer
  when the page is full, both lines at DSNY and the first at OSBS, on `dbd07ce` and on this
  branch alike (`R/report_pdf.R`, `season_h` has a 1.6 in floor and the footer is drawn
  before the chart). A fix: reserve the footer's height in `season_h` and move the chart to
  page 3 when less than 1.6 in is left.
- **Local:** `BOOT_PORT=7791 bash ci/local.sh` passed with the phone session.
- **Not verified:** the deployed app (Connect publishes on merge), WebKit and Firefox, a
  real phone.
- **Next action:** the lead rules on DSNY's partial-season line and merges, or asks for a
  change. The compare picker waits for its own change.

## 2026-12-06 15:50 MST - the 2018 trap cut named in the Atlas feed too, PR #42 / [Claude]

- **Scope:** the lead's step 1 on `fix/no-record-pooled` after `f801830`: the feed names
  the 2018 trap cut the way it names the 2023 plot cut. `SAMPLING_NOTES` holds two
  network-wide design changes, 2018 and 2023; its only other network-wide row is the
  2020 COVID gap, a gap and not a design change, which stays out. Changed:
  `scripts/build_annual_signals.R` (`DESIGN_MARK_YEARS`, `design_mark_note()`; the builder
  stops when a design label is lost or a network-wide design change it does not name
  appears), `data/annual_signals.rds`, `scripts/test_annual_signals.R`,
  `scripts/test_helpers.R` (the committed feed names both changes on their own year
  only), `manifest.json` (1 checksum).
- **The feed against PR #42's feed** (`f801830`): exactly 84 cells change, all `note`,
  all on 2018 rows (the 42 sites sampled before 2018, both signals). Each gains
  "3 traps per plot from 2018" (after "; " when the old note was not empty). Against
  `main`, 178 `note` cells: 94 for 2023 and 84 for 2018. Built twice on this Mac, the
  same bytes (md5 `593ff607...`).
- **15:56 MST, the lead's correction:** a site names a design change only when it has a
  sampled year before it, as the trend chart draws the line only there, so SOAP, WREF
  and YELL (first year 2018) lose the 2018 note that head `45df38e` gave them (6 cells);
  no site starts in 2023 (the latest first years are PUUM and TEAK, 2019). The new
  checks (made-up site TST2, which starts in 2018, and the committed-feed check that
  expects the note on exactly those rows) fail on `45df38e`.
- **In the app:** nowhere. No 2018 row is thin, and the driver modal lists thin rows only.
- **Checks that fail on the old code:** `scripts/test_annual_signals.R` with PR #42's
  builder stops at "both 2018 rows name the 2018 trap cut and keep their values, not
  thin"; `scripts/test_helpers.R` with PR #42's feed stops at "every 2018 row of the feed,
  and no other row, names "3 traps per plot from 2018"", and passes with the new feed.
- **Local:** `BOOT_PORT=7791 bash ci/local.sh` passed with the phone session.
- **Next action:** the lead merges #42. The pooled rule (decision 1, option A) waits for
  the lead's message and gets its own pull request.

## 2026-12-06 15:40 MST - the 2023 plot cut named in the Atlas feed, the climate card's years in the docs, two small fixes; draft PR candidate / [Claude]

- **Scope:** branch `fix/no-record-pooled` from `main` @ `5a85175` (PR #41 merged) in its
  own worktree, following `neon-polish-2026-12/BATCH-2026-12-06-RULES.md` and
  `GB-FOLLOWUP-BRIEF.md`. Changed: `scripts/build_annual_signals.R` (the 2023 note, the
  header comment), `data/annual_signals.rds`, `scripts/test_annual_signals.R` (a 2023
  year on the made-up site), `docs/SCIENCE-CONTRACT.md` and `README.md` (which years the
  climate card tests), `ui.R` (the trend popover: "The verdict above comes from the slope
  and its p-value."), `server.R` (trend hover text wraps to the chart's width),
  `manifest.json` (3 checksums, `node ci/manifest.mjs fix`). No NEON request, no token,
  no workflow change. Driver package decision: NONE (addendum).
- **Decision 1, the pooled rule, is not in this change.** It moves numbers outside DSNY
  and OSBS, which the brief rules out. It went back to the lead with a measured
  prototype: indicator rows whose indicator site is elsewhere move (IndVal specificity
  is a share across all sites; 16 rows at 10 other sites, SRER's *Tetragonoderus
  intersectus* 20.2 to 20.1, and *Oxycrepis crenata* moves from TALL to OSBS), and YELL's
  accumulation curve loses its 2022 plot-bouts (224 to 214), YELL 2022 being a year with
  no record too. The site index, species-by-site table, search index, detection,
  monthly rates and heatmap change at DSNY and OSBS only; site-years and the ordination
  do not change.
- **The feed, before and after** (786 rows): exactly 94 cells change, all `note`, all on
  2023 rows (47 sites, both signals). Each new note is the old one with
  "6 plots per site from 2023" added (after "; " when the old note was not empty), and at
  BARR, MOAB, ORNL, PUUM and RMNP also "2023 plots: 0.78x / 1.31x / 0.66x / 1.42x /
  0.53x the old rate", the labels `R/sampling_notes.R` gives the trend chart and the
  site's notes. `value`, `effort`, `thin`, every other column and row, and every
  attribute are identical. Built twice on this Mac, the same bytes (md5
  `f860ce5b...`; `main`'s file `a03b7293...`). The builder stops if the sampling notes
  lose the 2023 design note.
- **Where the app shows feed notes:** one place, the driver card's detail modal, which
  lists the feed's thin rows under "Years left out". 2023 is thin at DCFS, NOGP, OAES,
  SOAP, STEI, TEAK, UKFS and UNDE, and there its entry gains the cut (TEAK: "2023 (756
  trap-nights, under half this site's median year (2,438); 6 plots per site from
  2023)."). The ratio label shows nowhere in the app: no kept-plot site has a thin
  2023. SRER's 2023 is not thin, and SRER reads as before.
- **Docs:** the contract and the README now say the card tests every year that is not
  thin, 2023 and partial-season years included, and that only the trend verdict's checks
  leave them out. Measured: JORN's card tests 8 years including 2021 and 2022 (partial
  seasons) and 2023; SRER's 7 years including 2023.
- **Hover text at 390 px** (DSNY, SRER, `main` beside the branch; box edges against the
  274 px chart): every band and design-line hover was cut off on `main` (DSNY 2013 -42
  to 307, DSNY 2020 -97 to 279, SRER 2020 -72 to 297) and sits inside on the branch
  (27 to 256, 39 to 273, 41 to 273). At 1440 px every hover box is identical to `main`.
  Also inside at 360 and 320 px on the branch.
- **Checks that fail on the old code:** `scripts/test_annual_signals.R` with `main`'s
  builder stops at "the 2023 activity row keeps its rate (1.190476), not thin, and its
  note names the 2023 plot cut"; with the branch's builder minus the kept-plot label it
  stops at "with a kept-plot note, both 2023 rows carry the cut and the kept-plot ratio".
- **Browser** (macOS 27.2.1 arm64, R 4.5.2, shiny 1.14.0, plotly 4.12.1, Playwright
  1.62.1 Chromium; `main` from `git archive` beside the branch; `GBT_LIVE=0`): DSNY,
  OSBS, SRER and TEAK at 390 and 1440 px, 16 runs, 0 console errors, no horizontal
  overflow; driver card, trend labels and hover sentences identical to `main`; the modal
  identical except TEAK's 2023 entry.
- **Local:** `BOOT_PORT=7791 bash ci/local.sh` passed (44 s): "phone ok: ?site=SRER,
  then HARV through the picker, at 390 px"; "manifest files ok: 118 files match".
- **Read-only count for the lead** (feed thin rule): 58 site-years at 32 of 47 sites are
  partial-season and not thin; the five kept-plot sites' 2023 years are all not thin and
  none is partial (63 site-years in all). With them left out, JORN's card goes from 8
  years (r = -0.19, p = 0.65, no clear link) to 6 (r = -0.25, p = 0.67, no clear link);
  SRER has none of them and stays at 7 years (r = -0.22, p = 0.59).
- **Residual risks:** the wrap width assumes the hover font's width (measured in Chromium
  only). The 2023 note keys on the year 2023 and on the sampling-notes labels.
  `docs/DATA-TAKEAWAYS.md` ("Place in the cascade") still says the card leaves out
  partial seasons and 2023, and the README row's second column still speaks of
  "Apparent" and a season-corrected p, words the card no longer uses; neither was in the
  brief.
- **Not verified:** the deployed app, WebKit and Firefox, a real phone, Linux CI bytes of
  the feed (CI compares content).
- **Next action:** the lead reviews the draft PR and decides decision 1. The Atlas
  regeneration should read a commit that carries this change.

## 2026-12-06 14:55 MST - a year with no beetle record has no rate (DSNY and OSBS 2013), draft PR candidate / [Claude]

- **Scope:** branch `fix/unconfirmed-zero-years` from `main` @ `88c1f97` in its own
  worktree, following `neon-polish-2026-12/BATCH-2026-12-06-RULES.md` and the lead's
  decision in `BEETLE-FEED-SIGNOFF-2026-12-06.md`: a site-year in which no sampled
  plot-bout holds a carabid record is not a confirmed zero, because the data cannot tell
  traps that caught none from samples never sorted. It has no rate, carried the way the
  feed carries YELL 2022 and TALL 2020, with a note, and no threshold. Changed:
  `R/helpers.R` (`NO_RECORD_REASON`; `beetle_site_years()` adds `record_plot_bouts`,
  `no_record` and `unavailable_why`, and a no-record year has no `cpn`, is `unavailable`
  and thin, with that reason; `annual_trend()`, `trend_call()` and `trend_thin_note()`
  name such years apart from thin ones; the long-deployment QC counts only long years),
  `R/sampling_notes.R` (a dated gap note per no-record year), `scripts/build_annual_signals.R`
  (`ANNUAL_SIGNALS_THIN_RULE` states the rule; no activity value in such a year),
  `ui.R` (the trend popover states it once), `server.R` (a band label at the first or
  last year of the chart anchors inward, so the 2013 label fits at 390 px; the driver
  modal heads its list "Years left out." when it holds a no-record year), `global.R`
  (`PRECOMP_SCHEMA` 3), `data/annual_signals.rds`, `data/precomputed.rds`,
  `manifest.json` (7 checksums, `node ci/manifest.mjs fix`), the checks
  (`scripts/test_helpers.R`, the new `scripts/test_annual_signals.R` run from
  `ci/test.sh`, the oracle in `scripts/verify_bundle.R`) and the docs
  (`docs/SCIENCE-CONTRACT.md`, `README.md`, `docs/DATA-TAKEAWAYS.md`,
  `docs/project-status.md`, `docs/DRIVER-KNOWLEDGE-PACKAGE.md`). No NEON request, no
  token, no workflow change; the Atlas was read, not edited. Driver package decision:
  NONE (addendum).
- **The feed, before and after** (`data/annual_signals.rds`, 786 rows): 4 rows change.
  DSNY 2013 and OSBS 2013 `beetle_activity` go from 0, not thin, to NA, thin, with the
  reason in `note`; `effort` stays 3,654 and 2,506. Their `beetle_richness_rare` rows
  were NA and thin already (0 species-level individuals) and gain the reason in `note`.
  The `thin_rule` attribute names the case; every other row, column and attribute is
  identical. Activity rows: thin 35 to 37, NA 2 to 4, zero 2 to 0; 356 not thin, 351
  without PUUM. Built twice on this Mac, the same bytes (md5 `a03b7293...`); `main`'s
  builder on this Mac reproduces `main`'s bytes (`681d4b01...`).
- **The app, before and after, DSNY 2013** (OSBS the same unless named): the chart's
  2013 point at 0.0 ("0 beetles over 3,654 trap-nights", hover "Partial season") is gone;
  a light band labelled "2013: no beetle record, no rate" holds the reason in its hover;
  the trend line refits (fitted 2013 value 1.39 to 2.03). The verdict goes from "Over 10
  years ... apparent rise (~+15%/yr, p = 0.002)" to "Over 9 years ... apparent rise
  (~+12%/yr, p = 0.009)", still failing the season check (p = 0.17), and names 2013 as a
  year with no ground beetle record. OSBS goes from "rising (~+10%/yr), statistically
  clear (p = 0.006)" to an apparent rise (~+6%/yr, p = 0.013) that does not hold without
  the 2023 value (p = 0.06). "How this site was sampled": the 2013 status goes from "1
  long left out" (OSBS blank) to "no rate", the row is flagged, and a 2013 note says why.
  The driver modal's tried rows go from 10 years to 9 (DSNY spring temperature r = +0.42,
  corrected p = 0.53, to +0.03 and 1.00; OSBS +0.79 and 0.04 to +0.59 and 0.27), and its
  list goes from "Years left out for thin sampling. 2020 (...)" to "Years left out. 2013
  (...); 2020 (...)". The export's `effort_by_year.csv` 2013 row goes from 0.000 and "ok"
  to empty and "no rate" with the reason; `sampling_notes.csv` and the PDF's trend
  paragraph, effort table and notes follow the same functions. SRER, YELL, TALL and CLBJ:
  every captured surface identical to `main`.
- **Not changed (open for the lead):** the pooled rates still count the 2013 plot-bouts
  as sampled with no catch: site rate DSNY 4.67 per 100 trap-nights (5.10 without 2013),
  OSBS 4.39 (4.62); DSNY's September rate 7.54 (9.47); detection frequency over 923
  DSNY plot-bouts (856); *Pasimachus sublaevis* fidelity at DSNY 77% (86%).
- **Checks that fail on the old code** (each tree run with a runner that lists every
  failing assert instead of stopping at the first): `main`'s code and data with the new
  checks: `scripts/test_helpers.R` 13 of 127 fail (both site-years, both trends, both
  feed rows, no non-thin zero, the no-rate set, the 2013 notes, both effort tables, both
  driver cards), `scripts/test_annual_signals.R` 4 of 8 fail, `scripts/verify_bundle.R`
  fails (DSNY and OSBS activity differ from the recount). The branch with `main`'s feed:
  `scripts/check_annual_signals.R` fails, and 6 checks in `test_helpers.R`. The branch with
  `main`'s builder, its feed rebuilt: `test_annual_signals.R` 2 fail (the empty year gets
  0), `test_helpers.R` 3. The one-beetle check passes on `main`, which rates every year;
  a rule that needs records in two plot-bouts fails it (and 12 2023 fixtures in
  `test_helpers.R`). The oracle with `main`'s year rule fails its own fixture and
  mismatches DSNY, OSBS and YELL 2022 (no record either, its reason stays the long
  deployments); made too strict it fails the fixture and mismatches MOAB 2020. The
  branch passes all of them.
- **Derived files:** `data/annual_signals.rds` (above). `data/precomputed.rds`:
  `site_years` gains three columns and DSNY and OSBS 2013 change in `cpn`,
  `unavailable`, `thin` and `reason`; `schema` 2 to 3; sites, site index, ordination,
  indicators, species sites and fingerprint identical. A Mac rebuild differs from the
  committed Linux build only in PCoA floats (at most 2.79e-15), so the committed file
  keeps `main`'s Linux-built parts with the new `site_years` and `schema`; re-saving
  `main`'s file on this Mac reproduces its bytes, and `scripts/check_index_drift.R`
  passes. `data/search_index.rds` unchanged.
- **Browser** (macOS 27.2.1 arm64, R 4.5.2, shiny 1.14.0, Playwright 1.62.1 Chromium;
  `main` from `git archive` beside the branch; `GBT_LIVE=0`): DSNY, OSBS and SRER at 390
  and 1440 px, 12 runs, 0 console errors. The 2013 band label sits inside the 274 px plot
  at 390 px (69 to 215 px). Its hover text, like the 2020 one on `main`, is wider than
  the chart at 390 px and is cut off at both edges (`server.R` wraps band hovers at 60
  characters); the same sentence is whole in "How this site was sampled". SRER's verdict,
  chart and tables are identical to `main`.
- **Local:** `BOOT_PORT=7781 bash ci/local.sh` passed (45 s), Playwright importable:
  "phone ok: ?site=SRER, then HARV through the picker, at 390 px; the band named HARV 532
  ms after Explore; no update refused"; "manifest files ok: 118 files match".
- **Residual risks:** the DSNY and OSBS checks are pinned to RELEASE-2026, like the
  CLBJ and long-deployment checks; a release that sorts those samples fails
  `test_helpers.R` in the refresh validator and needs a reviewed update. The bundle
  keeps only carabid sorting rows (`R/helpers.R` `resolve_beetle_catches()`), so a year
  whose samples were sorted and held no carabid cannot be told from an unsorted one; the
  lasting fix (a per-plot-bout sorted flag from `bet_sorting`) needs a refresh with a
  token and is not in this change.
- **Not verified:** the deployed app, WebKit and Firefox, a real phone, Linux CI byte
  equality of the precompute (the checks compare content), and whether NEON's sorting
  table holds a row for a sorted sample with no carabid.
- **Next action:** the lead reviews the draft PR. The Atlas feed switch should read a
  commit that carries this change.

## 2026-12-06 11:51 MST - climate layer 2026-12-4, `climate_nbsp()` on the driver card, the CI template's setter scan and phone session, and a compare picker that turns off; draft PR candidate / [Claude]

- **Scope:** branch `layer/2026-12-4` from `main` @ `0b3f55c` in its own worktree,
  following `neon-polish-2026-12/BATCH-2026-12-06-RULES.md` and the 2026-12-4 rollout
  brief. Changed: `R/climate.R`, `data/driver_priors.csv` and `scripts/test_climate.R`,
  copied byte for byte from the 2026-12-4 release (md5 `e30e92d5...`, `97cccfda...`,
  `14b198e3...`; `data/climate.rds` stays `7996ccc3...`); `server.R` (five calls);
  `ui.R` (the compare picker); `scripts/test_helpers.R` (three checks);
  `scripts/test_server_restore.R` (cases vi and vii); `manifest.json` (four
  checksums); and from the suite CI template at TG-Data-Apps `990deec`:
  `.github/workflows/check.yml` (one step name), `ci/README.md`, `ci/local.sh`,
  `ci/parse.R`, the new `ci/phone.mjs`, `ci/setter-priority.R` and
  `ci/setter-priority.allow` (empty), and the phone lines in `ci/app.conf`. No
  statistic, estimator, QC rule, schema, bundle or index changed; no NEON request.
  Driver package decision: NONE (the layer is wording only; no card line, tier or
  number changes in this app).
- **Layer:** `scripts/test_climate.R` passes all 90 checks, 6 skipped in an app copy;
  `climate_ci_check("data", "terrestrial", "beetle_activity")` passes on table
  2026-12-4 (md5 `97cccfda...`). `README.md:121` still names version 2026-12-3: the
  rollout brief changes only the pins a test needs, and none here does.
- **`climate_nbsp()`** puts a no-break space beside the "=" in "r = " and "p = " and
  before a degrees C value. In `server.R`: the card's setting, driver and caveat lines
  (1645 to 1647), the "in context" sentence in the driver modal (1703) and the modal's
  setting line (1722); not the "Why this driver" line (1723). The app's own r and p
  text is left as it was: the driver scan (`server.R` 1426 hover text, 1491, 1540 to
  1548), `fmt_p()` (`R/helpers.R:855`) and the PDF report (`R/report_pdf.R` 345 to
  351). Three checks in `scripts/test_helpers.R` read `server.R` and fail on `0b3f55c`
  ("0 of 4").
- **Measured, the card** (macOS 27.2.1 arm64, R 4.5.2, shiny 1.14.0, Playwright 1.62.1
  Chromium; `main` from `git archive`; `GBT_LIVE=0`, no token): SRER and JORN are the
  only sites whose card prints an r and a p. Each "r =", "p =" or degrees C value in
  the card and the open modal is a DOM Range from its first character to the end of
  the value, and a statistic broke when `Range.getClientRects()` returns more than one
  line box. At 375 and 1440 px, 0 of 3 statistics broke at either site on `main` and on
  the branch; the branch holds U+00A0 in all 3. A width scan from 320 to 480 px in 4 px
  steps (card, then the open modal) broke 46 of 246 statistic measurements on `main`,
  all in the card: at 324 and 328 px, at 380 to 400 px ("r = ±0.79." at SRER,
  "r = ±0.70." at JORN) and at every step from 428 to 480 px ("r = −0.22",
  "r = −0.19"). On the branch 0 of 246 broke. 0 console errors.
- **The compare picker could not be turned off.** On `main`, at 1440 and 390 px
  (`?site=SRER`, Change site, compare on HARV by pointer or tap): the list held 46 sites
  and no "(no comparison)"; ArrowUp to the top and Enter picked ABBY; Backspace emptied
  the box while it had focus, but Shiny kept "HARV" and the box showed HARV again on
  blur; the Diversity and Seasonality charts kept SRER and HARV. The cause:
  `selectInput()` with `choices = NULL` marks the select nonempty (`!("" %in%
  choices)`), so Shiny 1.14 never sends "" and puts the old value back when the list
  closes, and selectize 0.15.2 leaves an empty-value option out of the list unless
  `allowEmptyOption` is on.
- **The fix** (`ui.R`): `selectizeInput(..., options = list(allowEmptyOption = TRUE,
  placeholder = "(no comparison)"))`. The placeholder keeps the words on the empty
  control; without it the control starts blank. On the branch, at 1440 and 390 px: the
  list holds 47 entries with "(no comparison)" first; picking it by pointer or tap,
  ArrowUp and Enter, or Backspace each sends "" and it stays after blur; the charts go
  from SRER and HARV to SRER alone. `?site=HARV`, the remembered site on a bare visit
  and `?site=SRER` behave as on `main`, each visit starting with no comparison; 0
  console errors.
- **Checks:** `scripts/test_server_restore.R` case (vi) turns compare on HARV and then
  "" in the server and finds no compare data (it passes on `main` too: the server was
  right); case (vii) renders the control from `ui.R` and fails on `main` (exit 1,
  `data-nonempty=""`, settings `{"plugins":["selectize-plugin-a11y"]}`) and passes on
  the branch (`{"allowEmptyOption":true,"placeholder":"(no comparison)",...}`).
- **CI template:** `ci/parse.R` runs `ci/setter-priority.R`: "setters ok: 26 observers in
  9 R files". The 15 shared files equal the template byte for byte; the allow list stays
  empty.
- **Local:** `BOOT_PORT=7761 bash ci/local.sh` passed (47 s): "phone ok: ?site=SRER, then
  HARV through the picker, at 390 px; the band named HARV 613 ms after Explore; no update
  refused". `NODE_PATH=/nonexistent BOOT_PORT=7763 bash ci/local.sh` passed (39 s) with
  the one line "phone check skipped: Playwright cannot be imported".
- **Not verified:** WebKit and Firefox, a real phone, a screen reader on the new list
  entry, the deployed app.
- **Next action:** the lead reviews the draft PR.

## 2026-12-06 10:50 MST - the site load runs before the plots (setter priority), draft PR candidate / [Claude]

- **Scope:** branch `fix/setter-priority` from `main` @ `7bacf9d` in its own worktree,
  following `neon-polish-2026-12/BATCH-2026-12-06-RULES.md` and the lead's
  setter-priority brief. `server.R` gives `observeEvent(input$site, ...)` (line 232)
  `priority = 100` and a comment; `scripts/test_setter_priority.R` is new and runs from
  `ci/test.sh`; the `server.R` checksum in `manifest.json` is rewritten. No statistic,
  estimator, QC rule, schema, bundle or index changed; no NEON request. Driver package
  decision: NONE (no Driver artifact or contract changed).
- **Why:** Shiny 1.14's browser refuses a whole flush ("... is in an unexpected state
  of: 'invalidated'") when an observer at priority 0 writes a reactive value that an
  output reads beside the observer's own trigger, and the browser reported that output
  hidden in the same message. Water Chemistry, Small Mammal and the Atlas took
  priority 100 for it. Here the site observer calls `load_site()`, which writes
  `rv$data`, `rv$siteCode`, `rv$pal` and `rv$env`, and `hillPlot` (1123), `trendPlot`
  (1294) and `seasonPlot` (1772) read those beside `input$site`. Shiny runs equal
  priorities in the string order of their context ids, so on `main` which one ran
  first depended on how many contexts the session had made.
- **Against the brief:** `seasonPlot` also reads `input$site` in its default pooled
  curve (line 1826, the label `input$site %||% "this site"`), not only in compare mode.
  `trendPlot` reads `rv$siteCode %||% input$site` (line 1300) but never takes the
  `input$site` dependency at runtime: `req(rv$data)` stops it before a first load, and
  `rv$siteCode` is never reset. The same change covers both.
- **The check:** `scripts/test_setter_priority.R` parses `server.R`, finds what
  `load_site()` writes, the outputs that read one of those values beside an input, and
  every `observeEvent` that calls `load_site()`; one whose trigger such an output reads
  must run above priority 0. With `main`'s `server.R` it fails (exit 1, "calls
  load_site() before hillPlot, seasonPlot, trendPlot run (priority 0 by default, needs
  above 0)"); it also fails with an explicit `priority = 0`, and with priority 100 on
  the compare picker's observer (line 113) instead. On the branch its 6 checks pass.
- **Measured, `main` against the branch** (macOS 27.2.1 arm64, R 4.5.2, shiny 1.14.0,
  Playwright 1.62.1, Chromium 151; `main` from `git archive`, the branch differing only
  in `server.R`; local app with `GBT_LIVE=0` and no token; 0 NEON requests):
  - Phone probe, 6 sessions each (4 at 390 px, 2 at 1440 px; a picker load or a cold
    `?site=SRER`, then Explore HARV): 6 of 6 ok on both, 0 refused flushes, 0 outputs
    run twice in a flush, 12 of 12 loads named, 0 console errors, `?site=` kept.
    `siteBio` ran before the load in 7 of 12 load flushes on `main` and 0 of 12 on the
    branch. Click to hero, median: first load 535 and 544 ms, switch 551.5 and 545.5 ms.
  - Run counts in the browser at 390 and 1440 px, compare on (HARV) and off, on the
    Diversity, Seasonality and Trends tabs, switching by How it works then Surprise me
    and by Change site then the State select (24 switches each): `hillPlot`,
    `seasonPlot` and `trendPlot` ran once in every flush and never before the load, on
    both; the tab, the compare site and `?site=` were kept every time; 0 console errors.
  - `shiny::testServer` with the context id counter moved on by 0 to 95,000 before the
    switch: on `main` with compare on, `hillPlot` and `seasonPlot` ran twice at 3,000
    and 60,000, the first run before the load; with compare off, `seasonPlot` ran twice
    at 3,000. On the branch every plot ran once in all 21 cases and no output ran
    before the load.
  - Tab probe: cold 9 of 9 and switch 3 of 3 tabs kept on both. Nine combined-input
    cases (a restore and the boot site in one message, either order; a site change with
    Explore or Load in one message) gave the same loads on both.
  - Static scan of the whole app: one observer flagged on `main` (this one), none on
    the branch.
- **Other observers on `input$site` or on what `load_site()` writes:** the compare
  picker (113) now always runs after the load and sends the same update; the map ring
  (`observeEvent(rv$siteCode)`) and the dredge toggle always ran after it; `siteBio`
  and `biogeoVerdict` now run after it and read nothing it writes; `restore_site`,
  `siteExplore` and `loadBtn` have other triggers; the chart-width observers (100) and
  `commNarrow` (99) read only widths from the browser. Ground Beetle has no count-ups
  and moves no focus after a load (the active element stayed `BODY` on both).
- **Commands and results:** `BOOT_PORT=7546 bash ci/local.sh` PASS (climate test 86
  passed and 5 skipped; restore contracts; setter priority 6 passed; index drift;
  `verify_bundle.R` 47 bundles and 101,365 rows; digest `7ff6503ecf35` from R and from
  the shell, `main` is `b474336ea59b`; boot; manifest 118 files).
- **Not verified:** the deployed Connect app; WebKit, Firefox and real phones; a
  refused flush on `main` in a browser (no path a person can take was found that
  reports `hillPlot` or `seasonPlot` hidden in the same message as a site change: the
  site selects sit on the splash, which hides the tabs one message earlier); the
  double run in a browser (only `testServer` with the counter moved on shows it);
  clearing compare from its dropdown (the probe did not find "(no comparison)" in the
  list; not checked further).
- **Next action:** the lead reviews the draft PR; a person merges it, and `live` waits
  for digest `7ff6503ecf35`.

## 2026-12-05 21:00 MST - climate layer 2026-12-3 and steadied chart widths, draft PR candidate / [Claude]

- **Scope:** branch `drivers/2026-12-3` from `main` @ `c752f7a` in its own worktree,
  following `neon-polish-2026-12/DRIVER-V3-SYNC-BRIEF.md` and `climate-v3/SYNC.md`
  section 4. `R/climate.R`, `data/driver_priors.csv` and `scripts/test_climate.R` are
  byte copies of the 2026-12-3 release (md5 `bb8fc3a7…`, `1d82047d…`, `bd4ad47a…`);
  `data/climate.rds` is unchanged (`7996ccc3…`) and there is no
  `data/climate_aquatic.rds`. No site bundle or derived index changed; no NEON request.
- **What changed:** `ci/test.sh` runs `climate_ci_check("data", "terrestrial",
  "beetle_activity")` after the climate test. The build digest (`DDL_DIGEST_FILES` in
  `global.R` and `scripts/build_digest.sh`) now covers `data/climate.rds` and
  `data/driver_priors.csv`, which the card reads; with either file missing the digest
  changes. The community and trend charts read `chart_width()`, the Small Mammal
  Tracker pattern (its PR 111): a width is kept until it moves 24 px or more, and the
  community chart's phone flag is set at priority 99, after the width and before the
  chart. The trend chart now redraws on a width change of 24 px or more (it was over
  40 px). The details view's short-record note reads "n of 6 years so far." as the
  card does; no site reaches it with this data, because no lead driver has fewer than
  6 pairs. `manifest.json` checksums rewritten (118 files).
- **Card text against production** (live build `3ac00822fa88`, the same as `main`;
  read in the browser at NIWO, SRER, HARV and PUUM, and all 47 cards computed from
  the committed bytes with the app's own calls): no tier changes (45 none, 2 no clear
  link). 6 lines change at 5 sites: GUAN and LAJA gain "Waiting for catch adjusted
  for how warm it was while the traps were open."; PUUM's reason reads "There is no
  dry or cold season, and no yearly pulse is expected." and gains "Waiting for a
  dated list of droughts and storms."; JORN and SRER read "No clear link yet in these
  ... A record this short can only show one beyond about r = ±0.70" (±0.79 at SRER).
  NIWO and HARV are unchanged.
- **Commands and results:** `BOOT_PORT=7414 bash ci/local.sh` PASS on macOS, R 4.5.2
  (climate test 86 passed and 5 skipped; the release check; restore contracts; index
  drift; the feed; `verify_bundle.R`; digest `b474336ea59b` from R and from the
  shell; boot; manifest 118 files). Headless Chromium (Playwright 1.62.1) at
  1440 x 900 and 390 x 844 on NIWO, SRER, HARV and PUUM: the card shows with the
  computed lines, no console error, no page-level overflow. Each chart drew once on
  first load (the community chart on Overview) and once on first show (the trend
  chart), on `main` and on the branch alike, and narrowing the window by 17 px and
  back, twice, redrew neither. At a 682 px window, where the community chart is 566
  px wide, just over its 560 px phone threshold, the same change redrew it 4 times on
  `main` and 0 times on the branch. Shots:
  `neon-polish-2026-12/shots/drivers-v3/ground-beetle/`.
- **Refresh:** the publisher deletes `data/` and unpacks the candidate tarball
  (`data manifest.json`), which the build job makes from its checkout, so the two
  climate files travel with it. In a local replay of the `skip_download` path on a
  `git archive` of the branch, the indexes built twice with identical bytes and
  `verify_bundle.R` passed. The tarball carried both files, the publisher's wipe and
  extract deleted nothing, both md5s stayed as released, and the published build
  digest equalled the candidate's.
- **Not verified:** the refresh workflow on GitHub (no dispatch); the package half of
  the manifest check, which only CI runs; a real Windows scrollbar (headless Chromium
  on macOS draws overlay scrollbars, so the 17 px change was made by resizing the
  window); WebKit.
- **Next action:** the lead reviews and merges; then `live` waits for the new digest,
  and the four cards read as above.

## 2026-12-04 MST - effort audit D2 to D7 and the Atlas feed, draft PR candidate / [Claude]

- **Scope:** branch `effort/2026-12` from `main` @ `ea9b5d9` in its own worktree,
  following `neon-polish-2026-12/EFFORT-BUILD-BRIEF.md` and the audit
  `effort-audit/ground-beetle.md`. Approved fixes D2 to D7 and the Atlas feed. Out of
  scope: the Atlas side (D1, D8), new per-trap fields in the producer, and
  `R/seasonal_env.R` with the driver cards. No site bundle changed;
  `data/precomputed.rds` (schema 2, now with `site_years`), `data/search_index.rds`
  and the new `data/annual_signals.rds` were rebuilt from the committed bundles. No
  NEON download was made.
- **Audit numbers reproduced** (macOS, R 4.5.2): 299 of 33,550 plot-bouts with traps
  open more than 21 days per trap; the eight no-rate site-years exactly (CLBJ, DSNY,
  JERC, ORNL, OSBS, SERC, TALL 2020; YELL 2022); CLBJ 2020 1.28 on 392 trap-nights;
  SERC 2020 13.89; YELL 2022 3,558 trap-nights, all long; HARV Bray-Curtis 0.42 to
  0.28; RMNP kept-plot ratio 0.53; GUAN 2021 Atlas 2.38 to 0.037; SRER 2021 Atlas 10.3
  to 5.14. *H. pensylvanicus* KONA 8.28 and STER 7.66 (the audit's 8.22 and 7.63 kept
  long plot-bouts in).
- **What changed:** long deployments leave every rate and get a QC flag; thin years
  (under half the site's median trap-nights, or no rate) are grey and out of every
  trend fit; range map, ordination, IndVal and the site table work per trap-night;
  IndVal fidelity counts plot-years with 5 or more bouts; the kept-plot note at BARR,
  MOAB, ORNL, PUUM and RMNP; the detection-frequency trap note; "How this site was
  sampled" (`R/sampling_notes.R`) on every effort chart, in About and on a PDF page;
  `effort_by_year.csv` and `sampling_notes.csv` in the zip; the feed
  `data/annual_signals.rds` under `neon-annual-signals-v1`, checked by `ci/test.sh`
  (`identical()` to a rebuild), `scripts/verify_bundle.R` (recount) and the refresh
  workflow (two builds, same bytes).
- **Lead decisions to confirm:** BARR has no plot-year with 5 bouts, so its fidelity
  cannot be assessed; `indicator_species()` leaves out a species when such a site would
  outscore its best indicator value on specificity (5 species, BARR has no indicator
  species). The long-deployment and no-rate ceilings in `verify_bundle.R` (2% and 5%)
  are provisional until cara signs them.
- **Side effects outside the brief's list:** the seasonal card and the driver scan read
  the shared rate helpers, so long deployments leave them too: the card's lead
  association moves at 14 sites (STER loses its adjusted-p pass, DEJU loses its card)
  and the scan's top hit changes at 5. Six trend verdicts change (ABBY, DEJU, DELA,
  HEAL, MLBS, TEAK). The PR body has the full before and after table.
- **Commands and results:** `BOOT_PORT=7412 bash ci/local.sh` PASS (static, parse,
  `ci/test.sh` with the feed `identical()` check, boot, manifest 116 files); build digest
  `fe3df6ca80cd`. The feed check fails as intended when one value moves by 1e-6.
  Headless Chromium at 1440 x 900 and 390 x 844 on SRER, CLBJ, YELL and RMNP across
  Trends, the sampling dialog, Overview, Seasonality, Biogeography and About: no
  console errors, no page-level overflow. Shots:
  `neon-polish-2026-12/shots/effort/ground-beetle/`.
- **Next action:** the lead reviews and merges; the Atlas session switches to the feed
  (D1, D8); cara signs the ceilings; the driver change follows.

## 2026-12-04 MST - suite `check` and `live` workflows replace ci.yml and post-deploy.yml / [Claude]

- **Scope:** branch `ci/check-live` from `main` @ `3cf1087`. CI files and docs only;
  no published file, data file or `manifest.json` changed, and `refresh-data.yml` is
  untouched.
- **What changed:** `ci.yml` became the shared `check` workflow (`check.yml` plus
  `ci/`), and `post-deploy.yml` became the shared `live` workflow (`live.yml`, with
  `ci/live.sh` calling `scripts/post_deploy_smoke.sh` on the same `build=` marker).
  The manifest is no longer required to equal a CI rebuild byte for byte: file
  checksums are compared with the files (`node ci/manifest.mjs check`, fix with
  `node ci/manifest.mjs fix`), and package records by name, version and source. The
  old in-place index rebuild plus `git diff --exit-code -- data` is now
  `scripts/check_index_drift.R`, which rebuilds the indexes in a scratch copy and
  compares content. The OpenBLAS probe, the exact-revision proof, the offline
  source step and the manifest artifact uploads were dropped.
- **Local proof:** `BOOT_PORT=7472 bash ci/local.sh` passed on macOS, R 4.5.2. A
  hand-edited `data/precomputed.rds` made `check_index_drift.R` fail as intended.
- **Next action:** get `check` green on the draft PR, then a person merges it and
  confirms the first `live` run passes.

## 2026-12-04 17:20 MST - December polish candidate, stacked on PR #25 / [Claude]

- **Scope and identity:** the 2026-12 suite polish brief plus the owner's README
  addendum, on branch `polish/2026-12-cleanup` (draft PR against `main`), worked in
  its own worktree. It is stacked on PR #25's head `edb2956` because #25 already
  fixes every `main` finding in the 2026-12-04 probe and lint and carries the
  review-branch candidate; this branch's own commits start at `8282bde`. No
  statistic, estimator, QC rule, data schema or bundle changed. Driver package
  decision: NONE (no Driver artifact or contract changed).
- **Probe faults, checked against the code:** the job-level `NEON_TOKEN` and the em
  dashes in the cover title, `server.R`, `ui.R` and `www/pincards.js` exist only on
  `main`; PR #25 (`46f4579`) fixes them, and the em dashes left are code comments
  and the PDF sanitizer's own regex. `www/app.js` is absent by design: nothing
  references it and the shell-contract check passes. The publisher had no warning
  for replacing a waiting candidate; `8282bde` adds one (warning and step summary,
  never a block), unit-tested against a scratch repo.
- **Review branch:** `automation/ground-beetle-data-refresh` (head `152f994`, 5 ahead
  of `main`, 0 behind) is PR #25's data commits: the 47-site candidate with PUUM. The
  2026-11-07 scheduled run `42376608807` ran `main`'s workflow, pulled the release
  again and its publisher logged "No validated data change; no review branch
  created", so the November build did not publish. Verdict: merge PR #25, which
  contains the branch; issue #28 closes when post-deploy runs on that merge.
- **App fixes and polish (commits `9d8b8b3`, `0c93b23`, `dbd5aeb`):** charts use the
  page font stack; outside bar labels no longer clip; the phone community chart shows
  the top 12 with abbreviated genus names; stray spaces before punctuation (`.noWS`)
  and two contradicting tab intros are gone; the seasonal card greys its r under 6
  years; the phone hero, the Meet cards, the QC heading and the Biogeography tables
  are tighter; the toast no longer warns in the console.
- **README and hygiene (`45123ae`, `060a427`):** the README follows the Small Mammal
  model with a seven-step walkthrough and ten fresh screenshots (SRER, 1440 x 900 at
  2x, plus one phone shot), each under 400 KB in `assets/` (not in the manifest); the
  six pre-redesign screenshots were referenced only by the README and are removed.
  `DATA-TAKEAWAYS.md` no longer describes the old tab layout. `.gitignore` adds
  `.DS_Store` and `rsconnect/`. No secrets, tokens or local paths are tracked. No
  LICENSE file exists (owner decision).
- **Commands and results (macOS, R 4.5.2, after `060a427`):** R parse PASS;
  `scripts/test_helpers.R` PASS; `scripts/test_server_restore.R` PASS; handler,
  cover and shell-contract checks PASS; offline source of the app PASS; digest
  equality PASS (`27a70f3ee60a`); `scripts/verify_bundle.R` passes the bundle,
  oracle and release checks (47 bundles, 101,365 rows) and failed only on the
  manifest checksums of the six edited app files until the CI artifact was
  promoted, then passed in full; actionlint reports 3 findings that all exist on
  `edb2956` (2 SC2016 info, 1 SC2034 warning).
- **Browser walk (Playwright Chromium, port 7417, after `060a427`):** desktop 1440 x
  900 and phone 375 x 812; SRER, HARV, BARR and PUUM through all seven tabs; QC
  inspector, QC report and per-flag CSV, data zip, PDF report and chart PNG
  downloads all produce files. Zero page errors, zero failed responses, no
  zero-width widgets, no empty plots, no horizontal overflow, no em dashes; console
  shows only the bootstrap-datepicker DEPRECATED language-code notices. The server
  ran from a scratch library holding only the README's 15 packages, which proves
  the README install line is complete.
- **CI finding, fixed in `74aabaa`:** the PR's first CI run `47452947687` started
  with a cold package cache and regenerated a manifest with shiny 1.15.0 and ggplot2
  4.0.5 from live CRAN plus a new compiled dependency, watcher 0.2.0. setup-r lists
  RSPM (the 2026-07-15 snapshot) and CRAN (a live mirror) as two repos and pak takes
  the newest version across both; the October runs hid this behind a warm cache.
  `CRAN` now points at the same snapshot in `ci.yml` and `refresh-data.yml`, so the
  deployed package closure does not change. Until this PR merges, a cold-cache CI
  run on `main` (for example the merge of #25 alone) will fail its byte-match step
  for the same reason; that failure is the CI environment, not #25's content.
- **Manifest promotion:** CI run `47455394127` on `74aabaa` regenerated the
  manifest with the same 91 packages and versions (terra 1.8-50, no neonUtilities)
  and uploaded `ground-beetle-manifest-74aabaa80fef458dea323b5ceb07de3099b21e72`;
  it is committed byte for byte (sha256 `444ff7f4...6e55e`). Besides the six app
  checksums it differs only in glue's `Built` stamp (RSPM rebuilt the snapshot
  binary on 2026-12-01) and pak's install metadata for plotly 4.12.0 (same version,
  same repository). `scripts/verify_bundle.R` then passes locally.
- **Expected after merge:** post-deploy must report `build=27a70f3ee60a` (the digest
  covers app code and data, not the manifest).
- **Residual risks:** the live Connect app still serves `main` (46 sites, old copy)
  until #25 and this PR merge; the 60-day schedule cutoff is 2026-12-21, so a merge
  before then re-arms the refresh schedule; the welcome dialog still opens on a first
  visit (lead's call); `plot_ly` prints "No trace type specified" a few times per
  session, which predates this branch.
- **Next action:** the lead merges PR #25, then this PR; confirm post-deploy green on
  the merged digest and run the browser walk against Connect.

## 2026-10-26 MST - finish the 2026-10-18 audit, PR #25 candidate / [Claude]

- **Scope:** every remaining Ground Beetle finding in the 2026-10-18 audit appendix
  (P1 to P3) and the suite finish ledger's cross-cutting list, on PR #25's branch
  `claude/beetle-wave2-production-closeout` (base `main` `9680014`), so the app
  lands in one PR. Per-finding accounting: the suite status file
  `neon-audit-2026-10-18/reports/status/ground-beetle.md`. Lead on Opus 5.5 at max
  (Fable capped), coding workers on Opus 5.5 at medium; one independent four-lens
  review (Opus 5.5 max) found 4 P2s and 14 P3s, all fixed or recorded.
- **Science:** a trend is "statistically clear" only with at least 6 years and when
  it also holds without 2023 and on a season-standardised series with partial
  seasons and 2023 left out together; an untestable check reads "cannot be
  confirmed". On the 46 pre-PUUM sites: clear down BLAN, DELA; clear up OSBS; 8
  apparent; 3 too few; 32 flat. The seasonal card is gated on adjusted p over
  comparable years only. Accumulation runs over sampled plot-bouts; species
  seasonality fills sampled zeros; sampled-zero sites no longer break the index.
  *Trechus obtusus* and *Agonum muelleri* join the introduced list (PUUM, ABBY).
- **Provenance and pipeline:** release pinned (`GBT_RELEASE` RELEASE-2026, DOI
  https://doi.org/10.48443/q9ne-6b77) in `data/release.rds` and shown in the app,
  PDF and export; release-watch, keepalive and review-issue jobs; token mapped only
  on the download step; the publisher stages before its no-change test and rejects
  unexpected archive paths; env overlays sync from the Small Mammal Tracker with a
  schema check; the post-deploy smoke proves the revision with a 59-file content
  digest (`build=` marker) and checks title and lang; CI rebuilds both indexes in
  the pinned runtime; `verify_bundle.R` has an independent oracle for individuals,
  richness, years, trap-nights and catch rate.
- **Data runs (pinned Ubuntu 22.04, R 4.5.2):** full refresh with download, dispatch
  run `40348422926` on `46f4579` (2026-10-26 15:20 to 16:22 UTC, every job green):
  all 46 existing site bundles reproduced byte for byte; PUUM added (1,202 rows,
  538 sampled plot-bouts, 6,970 beetles, 15 species, 2019 to 2023); bot commit
  `f6a9d50`. Skip-download rebuild run `40359069043` on `19659ce` (introduced list):
  bot commit `152f994`, search index and two manifest checksums only. Release
  record: 47 sites, data through 2023-12-20. Manifest: 91 packages, 114 files,
  terra 1.8-50, no neonUtilities.
- **Commands and results (PASS):** R parse; `scripts/test_helpers.R`;
  `scripts/test_server_restore.R`; the handler, cover and shell-contract checks;
  digest equality (R `DDL_BUILD` = `bash scripts/build_digest.sh` =
  `10b79b67b639` at `152f994`); `scripts/verify_bundle.R` (47 bundles, 101,365
  rows, oracle over 47 sites, exact manifest); suite lint 0 red, 0 yellow (was 0
  red, 7 yellow on 2026-10-22); EnvKit checker 12 settings, 0 findings. PUUM loads
  through the real server code with every view rendering.
- **Residual risks:** axe-core was not rerun (not in the toolchain); the plot-matched
  2023 estimator, the species range map's dot size and the "Amara cupreolata group"
  membership are owner decisions; CARTO_BASEMAP_KEY on Connect, branch protection
  and the Actions policy are Tim's settings. The keepalive job is a trial.
- **Next action:** Tim merges PR #25; the post-deploy job must go green on the
  `build=` digest; rerun the headless harness on Connect and record it here.

## 2026-10-21 22:15 MST - suite audit wave 2 production closeout / [Claude]

- **Release identity:** PR #24 exact head `eb9351c3c3cbea5e135a4a10f1fe205bdc833a40`
  (the pinned producer's bot commit from dispatch run `39692587669`, a direct child
  of fix commit `8867dd4`) merged at 2026-10-22 05:08:04 UTC as
  `9680014e647580a67932988e7ac0bb89560c8172`. Exact-head CI `39692994645`,
  merged-main validation `39726281467` (now including the pinned index rebuild
  before the committed-bytes check), Pages `39726280935` and semantic production
  `39726281393` all passed.
- **Live revision proof (the static marker is not proof):** 37 s after the merge
  the Connect app served `www/styles.css` with md5
  `8491e26a370561f7d544de3a6487058e`, equal to the merged file and different from
  the previous `8401332cee063caa03a418eb5f494373`, plus the new `<title>` and
  `lang="en"`. Behaviour that only the merged server code produces (SRER boot,
  binomial counts, the rank-free banner, the ABBY verdict) confirmed it. The
  signed-in Connect deployment history was not inspected.
- **Command:** `NODE_PATH=$(npm root -g) BASE=<Connect URL> node verify_beetle.mjs`
  (Playwright 1.62.1, headless Chromium, script kept in the session scratchpad and
  summarised in the shared notes), run 2026-10-22 05:09 UTC, plus a focused probe
  for the trend chart and the phone Seasonality banner.

  | Check | Before (2026-10-21 21:53 UTC) | After (2026-10-22 05:09 UTC) |
  |---|---|---|
  | Title, lang | empty, empty | "NEON Ground Beetle Tracker", "en" |
  | Boot selection | ND / DCFS | AZ / SRER, picker landing, nothing loaded |
  | Picker after Explore from the SRER popup | lat -85.05, 1,204 moves, popup open, 3 RangeErrors | lat 40.98, 1 move, popup closed, 0 errors |
  | Biogeography after a tab switch with a card open | lat -85.55, 0 tiles, 1,271 moves | lat 43.96, 24 tiles, popup closed |
  | Picker after change site | lat -86.31, 0 tiles | lat 40.98, 24 tiles |
  | ?site=CPER on a fresh profile | not loaded | CPER loaded, no welcome modal |
  | Remembered HARV | not loaded | HARV loaded, ?site=HARV written |
  | SRER species (hero) | 42 | 41 |
  | Biogeography banner | "ranks #27 of 46" | "41 species from 9,422 identified beetles over 7 sampled years ... not a ranking" |
  | Dot radii (picker, Biogeography) | 37 distinct on Biogeography | 9 px and 11 px, one each |
  | ABBY trend verdict | (not measured) | amber "apparent decline (~-9%/yr, p = 0.039), but it rests on the 2023 value: without 2023 ... p = 0.15" |
  | Trend chart markers | none | two dashed lines, labels "4 to 3 traps" and "10 to 6 plots" |
  | Phone banners at 375 px | split into 4 to 9 flex items, clipped | every visible banner 2 children, 0 overflow, page overflow 0 |

- **Pages cover (same run):** HTTP 200, `lang="en"`, one h1, one main, one CTA
  inside the first viewport, art loaded, 0 horizontal overflow and 0 console
  errors at 1280, 390 and 320 px.
- **Expected/actual:** every row above matched the expected result. No failure.
- **Residual risks:** all 48 production tile requests still go to
  `server.arcgisonline.com` because `CARTO_BASEMAP_KEY` is absent on Connect (owner
  dashboard step). The Pages `<title>` still contains an em dash (audit copy item,
  not in this scope). The other suite site pickers still carry `keepInView = TRUE`
  and need the client `closePopup()` pattern, not only the option change. Search
  tables still order sites by activity-density, and "Amara cupreolata group"
  membership is unconfirmed (cara). The Driver suite register in the Driver repo
  is not yet updated for this pass.
- **Next action:** owner restores `CARTO_BASEMAP_KEY` on Connect and republishes;
  update the Driver suite register and implication backlog row for Ground Beetle
  from the package addendum; port the picker pattern in the suite batch.

## 2026-10-21 MST - suite audit wave 2 items 15, 17, 18 candidate / [Claude]

- **Scope and source:** branch `claude/audit-wave2-beetle-15-17-18` from `main`
  `5a72edcfdbc5a5761f0f258fade8b727ef877a9b` (after PR #23). The first planning
  pass (audit read, three lead rulings, worker briefs) ran on Claude Fable 5.1
  until the account's Fable limit was reached; from then on the lead, review and
  acceptance ran on Claude Opus 5.5 at max effort (fleet policy fallback, approved
  by Tim 2026-10-21). All coding workers ran on Opus 5.5 at medium effort.
  Audit source: `neon-audit-2026-10-18` report items 15, 17, 18 plus the shell
  items 21 (title, lang) and 23 (QC flag keys) for this app.
- **Item 15, species key:** `clean_beetle()` now keeps `scientificName_verbatim`
  and collapses species and subspecies names to the binomial with subgenus tags
  stripped; a species-group call (slash form, or "X y group") counts only when no
  member species was caught at the site. Lead ruling recorded in
  `docs/SCIENCE-CONTRACT.md`. `data/precomputed.rds` and `data/search_index.rds`
  were regenerated with the real builders (search index 2,523 taxon-by-site rows,
  767 taxa; two local builds byte-identical). No site bundle byte changed.
- **Derived bytes come from the pinned runtime, not a laptop:** dispatch run
  `39682167595` ("Propose NEON data refresh", `skip_download=true`) on exact head
  `c48c543` passed gate, build and publish and pushed bot child `895bea4`. Its
  `data/search_index.rds` was byte-identical to the macOS build, but
  `data/precomputed.rds` was not: only the PCoA ordination differed (379 rows, max
  absolute difference 2.3e-15), from BLAS rounding; every count, index row and
  indicator was identical. A macOS-built file would make the next scheduled refresh
  propose a spurious data change, so promotion uses the pinned producer's bytes,
  and ci.yml now rebuilds both indexes before its committed-bytes check.
- **Before/after species counts (local R 4.5.2, same 46 bundles):**

  | Site | Before | After | Dominant after |
  |---|---|---|---|
  | GRSM | 60 | 51 | Carabus goryi 53.7% |
  | UNDE | 42 | 39 | Pterostichus melanarius 25.2%, introduced |
  | SRER | 42 | 41 | Discoderus robustus 83.0% |

  Sites inflated: 36 of 46 before, 0 after. UNDE's "dominant species is
  introduced" flag now fires; ONAQ's dominance warning now fires at 64%.
- **Item 15, 2023 plot cut:** the four copies that said per-trap-night effort
  absorbs the 2023 cut from 10 to 6 plots now say it does not; the trend chart and
  PDF carry design-change markers at 2018 and 2023. The plot-matched estimator is
  not built (separate HK decision).
- **Item 15, rank:** the "#N of 46" Biogeography rank, the richness-sized dots on
  both maps and the richest-first default order of the site table are removed. The
  HELD gate stays; the contract records why. (The front-door picker dots and the
  table order were caught by the independent review, not by the first pass.)
- **Item 17:** boot default is SRER; ?site= links and the remembered site load;
  Explore on the pre-selected site loads; a loaded site writes ?site=; all nine
  verdict banners wrap their text in one span.
- **Item 18:** `keepInView = FALSE` on both maps; the picker's resize kicks run
  only when the map has width; open popups close before the splash hides and on
  every tab switch through a client helper, because `leaflet::clearPopups()` does
  not remove marker-bound popups (measured: the popup stayed open with it).
- **Shell:** `title` and `lang = "en"` replace `window_title`; QC flags call
  `preventDefault()` on Enter and Space. New `scripts/check_shell_contracts.mjs`
  guards all of the above in CI and the refresh workflow.
- **Commands and results (PASS unless noted):** R parse of every R file;
  `node scripts/check_custom_message_handlers.mjs` (4 handlers);
  `node scripts/check_cover.mjs`; `node scripts/check_shell_contracts.mjs`;
  `Rscript --vanilla scripts/test_helpers.R` (new merge fixture); offline source
  of global.R, ui.R and server.R. `scripts/verify_bundle.R`: 46 bundles, 100,163
  rows, 33,012 anchors, 67,151 catch rows; FAIL only on the expected manifest
  checksums for 9 changed runtime files. The manifest is not hand-edited; it comes
  from the pinned producer's bot commit.
- **Local browser evidence (localhost, R 4.5.2):** fresh boot lands on the picker
  with AZ and SRER selected; popup Explore on pre-selected SRER loads it, writes
  ?site=SRER, closes the popup, 0 map move events, no errors; Biogeography card
  open then tab switch and back: popup closed, centre latitude 44, zoom 3, 16
  tiles, 46 markers, 4 move events, no errors; fresh ?site=CPER loads CPER with no
  welcome modal; remembered HARV and remembered SRER both load; at 375 px every
  visible banner has 2 children and 0 overflow, no page overflow; Space on a QC
  flag opens the inspector without a page jump; trend marker labels do not overlap.
- **Independent review (Opus 5.5 at max, fresh context) and fixes:** confirmed the
  merge keeps individuals identical at all 46 sites, never merges two different
  species, and that boot/restore/Explore produce exactly one load in every order
  traced. It found, and an Opus 5.5 medium worker fixed: richness-sized picker dots
  and a richest-first site table (HELD leak, P1); trend verdicts that called a
  trend "statistically clear" only because of the 2023 value (P2); a shell check
  that passed a broken boot skip (P2); labels that called demoted species-group
  rows "genus/family"; years counted from catch rather than effort (DSNY, OSBS and
  YELL were one short); a stray `fillable` body attribute; "expert IDs ." spacing.
- **Trend verdict rule (lead decision, recorded in the contract):** "statistically
  clear" only when the fit also holds without 2023. Across the 46 bundles, clear
  down: BARR, BLAN, DELA, UNDE; clear up: DEJU, DSNY, OSBS; now "rests on the 2023
  value": ABBY and MLBS (down), HEAL and JORN (up); TEAK has too few years; 34 flat.
  Plotted values, slope and the seasonal driver inputs are unchanged.
- **New regression guards:** `scripts/test_server_restore.R` drives the real server
  with `shiny::testServer` through five boot/restore/Explore orders and counts
  loads (mutation-tested: an unconditional boot skip, a deleted Explore same-site
  branch and a deleted restore same-site branch each fail it).
  `scripts/check_shell_contracts.mjs` now parses the observer bodies and the
  `page_fillable()` call; all 12 mutations tried were caught. ci.yml rebuilds both
  indexes in the pinned runtime before its committed-bytes check.
- **Production baseline, same headless harness (Playwright 1.62.1 Chromium,
  2026-10-21 21:53Z, Connect app at `e136aeb`-era code):** title "" and lang "";
  boot on ND/DCFS; after Explore from the SRER popup the hidden picker map sat at
  latitude -85.05 with 1,204 move events, 3 "Maximum call stack size exceeded"
  page errors and the popup still open; Biogeography after a tab switch with a card
  open: latitude -85.55, 0 tiles, 1,271 move events; picker after change site:
  latitude -86.31, 0 tiles; ?site=CPER and a remembered HARV never loaded; banner
  "ranks #27 of 46"; 37 distinct dot radii; all 48 tile requests went to
  server.arcgisonline.com (CARTO key absent on Connect).
- **Same harness on this head, local:** picker after popup Explore latitude 40.98,
  1 move event, popup closed, 0 page errors; Biogeography after tab switch latitude
  43.96, 24 tiles; picker after change site latitude 40.98, 24 tiles; ?site=CPER
  and remembered HARV load; every phone banner has 2 children and 0 overflow; one
  dot radius.
- **Residual risks:** the deployed app is unverified until Tim merges and Connect
  republishes. Other suite apps still carry `keepInView = TRUE` (a separate suite
  batch). `CARTO_BASEMAP_KEY` on Connect is an owner dashboard step outside this PR.
- **Next action:** promote the pinned producer's bot commit as the exact PR head,
  require green CI on it, Tim merges, then rerun the harness on the deployed Connect
  app and record the result here.

## 2026-08-05 21:31 MST - Plotly lifecycle repair production closeout / [Codex]

- **Validated source and promotion:** implementation source
  `1f600ef729e21f690542ecc65072874583711d36` moved all three handlers to raw
  event-priority Shiny triggers. Independent review confirmed Plotly 4.12 semantics
  and produced correction source
  `76459ec4c17cea668507f64175cbaec1af49e69f`, which also corrected the current
  release header and strengthened the executable gate to require one registered
  renderer, one raw-event observer, and no eager `event_data()` trigger per source.
  Exact run `31070700866` passed every runtime, scientific, bundle, and offline-source
  gate before the intentional stale-manifest stop. Validated artifact `8955558168`
  has ZIP digest
  `sha256:65cf82b845ca1a47507d952ed7d1b69b0330ee3f8de59eaf6fcdaaf8da3fcfe4`;
  its only manifest delta is `server.R` checksum
  `8ef2bf95b51862f46cf7fb214d7b7514` to
  `6b9765788fa67e8282af2a17638a5cf5`.
  The exact artifact byte (SHA-256 `5575c63d0889fcf5591b7347b542bf6c687866349e547697d01995dfba119e10`)
  was promoted as direct-child head
  `832991e273d971c78c820cbfd40537b24f8e620c`.
- **Reviewed release:** PR #20 exact head `832991e...` passed run `31071059592`
  including committed manifest/data equality and merged only that reviewed head as
  `a5d3e0efe0aada84ccbaf7f2e3fb6c38d13ec54c`. Exact-main run `31071173398`
  passed all contracts and retained artifact `8955707659` with digest
  `sha256:cdda04b031590dfcd80ae95d88f178de6e18d70a453441249c83e045566f084b`.
  Pages run `31071172870` deployed that exact merge with artifact `8955687366` /
  digest `sha256:0d260a01003fa8a40fa374e3871a0d7617c82bbffacc26f23d111f66dbee1890`;
  semantic-production run `31071173390` passed both public surfaces.
- **Exact Connect and live interaction evidence:** Connect deployment #75 fetched
  exact `a5d3e0e`, publish request `c8e163f6-de4f-44d9-9a06-ee1ec00603db`, and
  started under R 4.5.2 with all 91 packages. Startup logs contain only the known
  package-built-under-R-4.5.3 warnings for `plotly` and `shinyjs`; the prior
  `commBar`, `ordPlot`, and `envrank` registration warnings are absent. Live DCFS
  rendered 2,717 individuals, 90 species, 24.51 effective species, 543 bouts, and
  22,644 trap-nights. A `commBar` click opened the 542-individual
  *Syntomus americanus* reveal twice from the same point; `ordPlot` opened the
  honest unloaded BART-2014 community boundary; `envrank` selected `temp` and
  opened the advanced overlay. No Shiny output error appeared.
- **Authority and non-impact:** runtime authority advances from cover merge
  `1be09b7...` to lifecycle merge `a5d3e0e...`; audited data/science authority
  remains `a615d6c...`. No bundle, opportunity denominator, taxonomy, estimator,
  index, Living Poster, asset, ecological claim, or Driver byte changed. This
  append-only closeout is documentation only and does not replace the runtime
  authority it records.

## 2026-08-05 20:58 MST - production Plotly click lifecycle repair / [Codex]

- **Exact production trigger:** cover PR #19 passed exact-head validation
  `31068718372` at candidate `746f909a35e1aa99a739dc4cbed4111d036d2d81`
  and merged as `1be09b7bd287b8206fdef5347d8e40ecebf0659c`. Pages run
  `31069631437` and production run `31069632097` passed. Signed-in Connect
  evidence independently binds content `019ec8ff-2a4b-e0e9-871d-07a047a571d3`
  to exact `1be09b7` under R 4.5.2 with all 91 packages.
- **Fresh-worker finding:** the app started and served normally, but its worker log
  emitted repeated Plotly 4.12 warnings that `plotly_click` was not registered for
  `commBar`, `ordPlot`, and `envrank`. Each widget already called
  `event_register("plotly_click")`; the warning occurred because the corresponding
  observer called `event_data()` as its trigger before `renderPlotly()` had recorded
  that registration for the session.
- **Repair:** each handler now observes the raw event-priority Shiny input
  `plotly_click-<source>` and reads `plotly::event_data(..., priority = "event")`
  only after an actual browser click. This preserves identical repeated clicks and
  the existing species-record, ordination-member, and environmental-overlay
  behavior while removing the startup race. The executable handler contract now
  requires this lifecycle for all three sources.
- **Local evidence:** JavaScript syntax, the four-message-handler contract, the new
  three-source Plotly lifecycle contract, both cover contracts, complete `server.R`
  parsing, and `git diff --check` pass. The local library lacks `dplyr`, so
  `scripts/test_helpers.R` could not start; the pinned validator owns that gate and
  the identical scientific/helper bytes already passed on PR #19. No bundle,
  opportunity denominator, taxonomy, estimator, search-index, visual-cover, asset,
  or Driver byte changed.
- **Independent review correction:** a fresh read-only review confirmed the handler
  implementation and Plotly 4.12 event semantics, then found that this handoff's
  current-release header still named the older data/science merge and that the first
  regression check did not explicitly require widget registration or reject an eager
  `observeEvent(event_data(...))` path. The header now separates current production
  from audited data/science authority; the executable contract pairs all three
  renderers with `event_register()`, requires exactly one raw-event observer, and
  rejects eager reads. Identical repeated clicks remain a required live-browser gate.
- **Publication boundary:** this focused runtime source is not yet a release. Push
  it to a non-production review branch, run the immutable validator, promote only
  its exact manifest artifact as a direct child, require green exact-head CI, and
  then re-verify Connect logs plus real chart clicks after merge. Decision:
  **SUITE-PLATFORM RUNTIME REPAIR / NONE / NO DRIVER BYTE CHANGE**.

## 2026-08-05 20:31 MST - exact manifest candidate accepted for promotion / [Codex]

- **Exact reviewed source:** PR #19 head
  `830297004c9028032c3daa4b31d8490b80088627`. This head contains the cover-label
  removal, exact `bslib@0.11.0` workflow closure, corrected superseded-run receipt,
  and an explicit separation between prior production authority `a615d6c` and the
  current candidate.
- **Validator evidence:** run `31067737268`, job `92508958760`, passed checkout
  identity, the deterministic OpenBLAS guard, static and scientific contracts,
  pinned-runtime manifest generation, bundle/index verification, complete offline
  app source, and validated-artifact upload. It then failed only at the intentional
  committed-generated-byte comparison because the reviewed cover runtime had not
  yet promoted its new manifest checksums.
- **Accepted artifact:** the run retained exactly one artifact,
  `ground-beetle-manifest-830297004c9028032c3daa4b31d8490b80088627`, ID
  `8954748741`, ZIP digest
  `sha256:ade5eeeebec5e89a4695cae84dc3a73cc2dde74adb1a44cf5d2514ea8de19dd1`.
  The ZIP contains only `manifest.json`; the extracted byte has SHA-256
  `beb75aa363da707e04f4d19f223fcd7b88f4ef7f29edef6916e3e3bb8e8ccc59`.
- **Scoped manifest delta:** only `ui.R` changes from
  `19b6c308b04b918542a7829e988480fc` to
  `9281ef451428219b3f379866c0e34c3e`, and `www/styles.css` changes from
  `857c7f713937ebc2c2c716325965e4c7` to
  `8401332cee063caa03a418eb5f494373`. R `4.5.2`, 91 packages, 112 files,
  `bslib` `0.11.0`, and the dated 2026-07-15 repository remain unchanged.
- **Decision/next gate:** accept this exact manifest byte for a direct-child
  promotion commit. Do not merge or claim Pages/Connect authority until the
  resulting literal head passes the complete PR validator including committed-byte
  equality, followed by exact-main CI, Pages, and production checks. Decision:
  **SUITE-PLATFORM / NONE / NO DRIVER BYTE CHANGE**.

## 2026-08-05 19:53 MST - bslib manifest-producer drift hardening / [Codex]

- **Trigger/evidence:** the reviewed Ground Beetle manifest records exact
  `bslib` `0.11.0` from the dated 2026-07-15 RSPM lane. Confirmed Small Mammal
  and Vegetation Structure runs proved that a versionless `bslib` request now
  resolves `0.12.0` from moving `https://cran.rstudio.com`; that same drift would
  make Ground Beetle's exact generated-byte gate fail closed.
- **Repair:** pinned `bslib@0.11.0` in both jobs that generate a manifest:
  `Validate Ground Beetle Tracker` in `.github/workflows/ci.yml` and the candidate
  builder in `Propose NEON data refresh`. Rolled only their dependency-cache
  namespaces to `ground-beetle-geo-closure-bslib-0.11.0-v2` and
  `ground-beetle-refresh-geo-closure-bslib-0.11.0-v2`; no fetch-only or
  post-deploy lane changed.
- **Withheld pre-fix run:** PR validation run `31066412418`, job `92504945802`
  (`Validate Ground Beetle Tracker` / `contracts`), started from pre-fix source
  `6a52737f84a64f46ed6984dbc1484c8fb29ad063`. It is diagnostic evidence only and
  must not be published as the final candidate even though its manifest artifact
  passed every gate before the intentional committed-byte comparison.
- **Validation/scope:** Ruby safe-loaded both workflow files; static assertions
  proved an exact `bslib@0.11.0` pin and fresh cache in each manifest producer,
  no remaining versionless manifest lane, and the retained manifest's exact
  `bslib` `0.11.0`. `scripts/write_manifest.R` parsed and `git diff --check`
  passed. No gate, science, data, runtime, manifest, Pages, Connect, or Driver
  artifact byte changed. Decision: **SUITE-PLATFORM / NONE / NO DRIVER BYTE
  CHANGE**.
- **Next action:** validate from the corrected exact head, promote only its
  `ground-beetle-manifest-<corrected-source-sha>` artifact, require green checks
  on the resulting literal head, and keep every artifact from `31066412418`
  superseded.

## Historical baseline release audit (2026-07-22)

At that baseline, the tracked manifest declared R 4.5.2, 91 packages, 104 files,
`terra 1.8-50`, and a moving `jammy/latest` repository. Eight tracked-file
checksums disagreed:

- `data-sample/env_demo.csv`
- `global.R`
- `R/helpers.R`
- `R/report_pdf.R`
- `R/site_metadata.R`
- `server.R`
- `ui.R`
- `www/styles.css`

At that baseline, `.github/workflows/refresh-data.yml` used moving action tags and
runner/package inputs, combined refresh/build/write/deploy authority, directly
pushed to `main`, and let a watched-branch push trigger Connect publication. It had
no separate immutable read-only validator, exact artifact-promotion boundary, or
semantic post-deploy gate.

## Historical baseline scientific audit (2026-07-22)

The source at that baseline preserved several valuable protections: expert-ID
override, species-rank richness filtering, introduced-carabid context,
activity-density language, support floors, a circular-shift/permutation null for
best-of-scan environmental relationships, and trend small-sample gates.

The primary blocker at that baseline was upstream of those estimators.
`assemble_beetles()` started from positive Carabidae sorting records, dropped
non-positive counts, grouped catch, then left-joined `bet_fielddata` effort onto
that outcome table. Valid field bouts with zero Carabidae were not emitted into the
bundle, so downstream effort and occupancy-like denominators were catch-conditioned.
The production release recorded above closed this blocker with an independent
opportunity table and adversarial contract fixtures.

## Release gates satisfied by production authority

1. Static R/JavaScript/workflow parsing and assertion-based scientific fixtures.
2. Opportunity-complete field-effort resolution, including valid zero-catch bouts,
   duplicate effort, missing effort, expert-ID, rank, and protocol-era cases.
3. Full site-bundle/index schema, row, key, support, and deterministic-byte checks.
4. Pinned R 4.5.2 / Ubuntu 22.04 / one-thread build with exact package provenance.
5. Validator-generated manifest with exact runtime file/checksum equality.
6. Bundle-only offline boot and exactly one argument for every Shiny message
   handler.
7. Green exact review head and merge; Connect deploys that merge identity.
8. App-specific semantic-ready marker plus representative interaction without an
   unexpected first-party console/server error.
9. Pages and in-app Living Poster verified at desktop, 390 px, and 320 px for
   accessibility, responsive art, metadata, local dependencies, and no overflow.
10. Final knowledge-package and Driver register/backlog disposition.

## 2026-07-22 MST - pass 5 baseline / Codex

- Began on `main` at `ff82104`, matching fetched `origin/main`, then created
  `agent/ground-beetle-pass5-baseline`.
- Preserved a pre-existing unstaged modification to
  `data-sample/beetle_demo.csv`. Inspection showed a line-ending-only
  normalization affecting the whole file; it is outside this pass and must not be
  staged or discarded.
- Public Connect verification found a rendered 46-site picker and live Shiny
  connection, correcting the stale outage record. No semantic-ready marker was
  present. The console reported the one-argument handler error. Source inspection
  found zero-argument handlers for `kickMaps` in `ui.R` and `smtRevealQc` in
  `www/pincards.js`; both require repair and tests.
- Static manifest inspection found the eight checksum mismatches, moving repository
  alias, and workflow authority risks summarized above. No R runtime is available
  locally, so no R parse, bundle, manifest regeneration, or boot result is claimed.
- Scientific source inspection found the opportunity/outcome conflation summarized
  above. Existing expert-ID, rank, introduced-species, permutation-null, caveat,
  and support logic is retained as valuable source behavior, not yet deployed
  evidence.
- Claude's shared `ddl-fleet` NEONize context and lessons were read from the
  canonical `TG-Data-Apps` source. Applied lessons include exact manifest/file
  equality, semantic rather than HTTP-only health, one-argument message handlers,
  and the structural Living Poster contract. Current Driver records remain the
  suite authority where older fleet guidance conflicts with the newer restricted
  review/promotion design.
- Changed only governance, contract, handoff, and knowledge-package documents in
  this baseline tranche. No app code, bundle, manifest, workflow, public release,
  or Driver artifact byte changed.
- Classification: `scientific-contract`, `suite-platform`, `release-foundation`,
  and `Driver-impacting`. Driver disposition is `CONTEXT / HOLD METRIC ADOPTION`.
- Next concrete action: commit this evidence-only baseline without the dirty CSV;
  update the Driver suite register with restored-startup/release-unsafe evidence;
  then implement one-argument message handlers, semantic health, pinned validation,
  and the opportunity-complete effort resolver with adversarial fixtures before the
  Living Poster/product pass.

## 2026-07-22 MST - release/science implementation candidate / Codex

- Preserved the pre-existing line-ending-only modification to
  `data-sample/beetle_demo.csv`; it remains unstaged and outside this pass.
- Added `ground-beetle-tracker-v1`, content-aware Connect/Pages smoke, issue-based
  production incident handling, and a static contract requiring one payload
  argument on all four Shiny custom-message handlers.
- Replaced catch-conditioned effort with explicit opportunity anchors built from
  distinct `bet_fielddata` trap identities where `sampleCollected == "Y"` and
  trapping days are valid. All rate, trend, seasonal, environmental, and
  detection-frequency denominators now use that opportunity table; raw unmatched
  catches remain visible but cannot receive a fabricated rate.
- Corrected an inherited taxonomy bug found against NEON's current table
  relationships: expert determinations are joined by `individualID`, not taxonID.
  Pinned individuals move through sorting -> parataxonomist -> expert one specimen
  at a time; the unpinned residual retains sorting taxonomy and total sorting count
  is conserved.
- Renamed the occupancy-like panel to detection frequency, removed site-health and
  generic bioindicator claims, and aligned UI, export, codebook, README, and PDF
  language with the science contract.
- Added adversarial helper fixtures covering valid zero-catch opportunities,
  physical-effort deduplication, missing effort, all-zero sites, conflicting
  effort, individual expert override, count conservation, coarse-ID exclusion, and
  legacy catch-only fallback.
- Added exact roster/schema/key/index/manifest verification and a pinned R 4.5.2 /
  Ubuntu 22.04 / one-thread validator. The refresh workflow now builds in an empty
  staging directory, promotes only the exact canonical roster, validates all
  derived bytes, and opens/updates a review PR rather than pushing `main`.
- Local evidence: every workflow parses as YAML; JavaScript syntax and the
  four-handler assertion pass; shell smoke syntax and `git diff --check` pass for
  all in-scope files. No local R parse/test/boot result is claimed.
- Classification remains `scientific-contract`, `suite-platform`,
  `release-foundation`, and `Driver-impacting`. Driver disposition remains
  `CONTEXT / HOLD METRIC ADOPTION` until pinned candidate generation, green review
  head, merge, Connect semantic health, representative interaction, and final
  bundle evidence pass.
- Next concrete action: commit/push the candidate without the dirty demo CSV, run
  pinned CI, generate and promote the opportunity-complete bundles via the
  restricted refresh workflow, resolve exact failures, then complete the Ground
  Beetle Living Poster and post-merge evidence loop.

## 2026-07-22 MST - Living Poster implementation candidate / Codex

- Replaced the dense Pages report cover with the final suite frame: “What moves
  at ground level?”, the promise “Explore the ground beetles NEON pitfall traps
  encountered, site by site and season by season.”, one “Pick a place” CTA, and
  one Driver Cascade route.
- Built a code-native moss-and-copper beetle/pitfall illustration rather than a
  field photograph or data-like mark. The art boundary is disclosed on both
  surfaces; the footer retains the activity-density, population/site-health,
  detection-frequency/occupancy, and association/causality boundaries.
- Ported the same hook, promise, CTA, claim boundary, and visual world into the
  Shiny first-run screen. The former dashboard hero is now a loaded-site `h2` and
  is shown only after a site loads, leaving exactly one first-run `h1`.
- Removed the Google Fonts request and replaced the two export CDNs with the exact
  SweetAlert 11.10.0 and html-to-image 1.11.11 bytes already used by the validated
  Small Mammal suite pattern.
- Added a cache-busted 1200x630 social card, its code-native SVG source, and a
  hash/dimension/static contract wired into both CI and refresh validation.
- Local Pages evidence: one `h1`, one CTA, one Driver route, no external runtime,
  no horizontal overflow, and visually reviewed layouts at 1440x900, 390x844,
  and 320x720. The 390 and 320 covers retain the full promise and 52 px CTA.
- Local static evidence: cover contract, handler contract, JavaScript syntax,
  shell syntax, and `git diff --check` pass. No local R parse/app-render result is
  claimed; the pinned remote validator remains authoritative.
- Next concrete action: push the poster candidate, resolve pinned CI and generated
  bundle/manifest evidence, then verify the exact deployed Pages and Connect
  identities before promotion.

## 2026-07-23 MST - Static artistic Living Poster refresh / Codex

- Replaced the sparse code-native beetle diagram on both entry surfaces with one
  static, production-grade editorial screenprint. The illustration shows a
  recognizable carabid crossing moss and leaf litter beside a flush-buried
  pitfall cup in a forest-floor cutaway.
- Kept the approved hook, promise, one CTA, one Driver route, source attribution,
  and activity-density/population/occupancy/causality boundaries unchanged.
- Removed the hero halo, beetle drift, and trail animations. The main art is now
  still at every motion preference; only ordinary CTA hover feedback remains.
- Added identical PNG/WebP assets for Pages and Connect, a responsive 840 px
  derivative, high-priority preload metadata, exact asset hashes, a dimension
  assertion, and `docs/IMAGE-PROVENANCE.md`.
- Local Pages evidence: the cover was visually reviewed at 1280 x 720, 390 x 844,
  and 320 x 720. The beetle and trap remain legible, the full CTA remains at
  least 52 px high, and no horizontal overflow appears at any reviewed width.
- Local static evidence: the cover contract, custom-message-handler contract, and
  `git diff --check` pass. No local R parse/app-render result is claimed because
  this host does not expose an R runtime; pinned CI remains authoritative.

## 2026-08-03 EDT - restricted publisher repair candidate / Codex

- Audited scheduled refresh run `30736780782`. Producer and validator jobs
  passed and published exact candidate `3010bef7f02199fe093635c72baeea2bfdbc76fc`
  to `automation/ground-beetle-data-refresh`; only workflow-authored PR creation
  failed because the repository correctly forbids Actions from creating or
  approving pull requests.
- Replaced that prohibited final action with a reviewer-authenticated handoff.
  The publisher now rejects a stale `main`, requires the promotion commit to be a
  direct child of the validated producer revision, force-pushes only with a lease,
  polls the remote branch to its exact SHA, and refuses ambiguous or mismatched
  PR identity.
- When no PR exists, the successful run summary exposes the exact branch, head,
  validator run, and GitHub compare link for a repository write user. When one
  exact PR exists, the workflow comments the exact-head approval requirement; it
  never creates or merges a PR and never writes `main`.
- Local evidence: the workflow parses as YAML, all 10 embedded shell blocks pass
  `bash -n`, and `git diff --check` passes. This is a workflow-only repair; no
  scientific helper, bundle, data, manifest, app, or Pages byte changed.
- Next concrete action: publish this repair through exact-head review CI, merge it,
  then open and validate the already-produced refresh candidate with a
  reviewer-authenticated PR before any production promotion.

## 2026-08-03 EDT - deterministic scheduled-refresh repair production closeout / Codex

- Scope was limited to closing the derived-refresh determinism defect and binding
  the repaired candidate to review, merge, and production evidence. The source
  family remains NEON `DP1.10022.001`; the scientific opportunity, taxonomy, zero,
  support, and claim contracts did not change.
- Controlled derived-only run `30863099574` checked out exact `main`
  `43b6b5175f77a0da802c05ebbb4ba5c2a7a13cce` with the network fetch skipped.
  Expected: unchanged committed bundles would rebuild to identical derived bytes
  and produce no review branch. Actual: all science/release gates passed, but
  `scripts/build_search_index.R` embedded `Sys.time()`, so the run published
  superseded direct-child candidate
  `92bbb2effb397cdc280b161f0cbc0431fa88f9bd`. It changed only
  `data/search_index.rds` and that file's manifest checksum despite unchanged
  source data. Artifact `8875112150` was 722,514 bytes with digest
  `sha256:9d98ec6cbef5dc3b43e139d5f2befc2f29d37f37390194da00ef5380de79413a`;
  it was not reviewed or merged and was replaced with a lease by the repaired
  candidate.
- Fix source `1a65342e83e7a5c763dff88ef00511c4d2459af0` removes the wall clock by
  recording `built = NA_character_`, makes the verifier reject any other value,
  and runs `Rscript --vanilla scripts/build_search_index.R` twice in separate R
  processes with an intervening copy and byte-for-byte `cmp --silent`. This turns
  determinism into an executable producer gate rather than a semantic assumption.
- Repaired derived-only producer/validator/publisher run `30863698398` passed on
  exact source `1a65342`. Its artifact `8875330379` was 722,500 bytes with digest
  `sha256:03d2c1abdb1e8c4f4dcfd409cd7f1de2b742faecdf7a8b2dae5fb1824686cd02`.
  The restricted publisher produced exact direct child
  `226a45934ecfc6e1a51207344787b6837a5cfaab`, changing only
  `data/search_index.rds` and `manifest.json` after the three-file fix source.
- Reviewer-authenticated PR #17, `main <- automation/ground-beetle-data-refresh`,
  reviewed literal head `226a459`; exact-head run `30864009177` passed before the
  PR merged as `a615d6cdf550ea19ea13448bd234004f94de312e`. Merged-main validation
  `30864227238` passed the pinned OpenBLAS, source/static, scientific-helper,
  manifest, complete-bundle/index, offline-source, and exact-generated-byte gates.
- The released family remains exactly 46 site bundles, 100,163 rows, 33,012
  independent opportunity anchors, and 67,151 catch rows. The deterministic search
  index contains 2,630 taxon-by-site rows, 816 distinct taxa, 46 sites, and 41
  introduced taxon-by-site rows representing 10 introduced species. Its `built`
  field is exactly `NA_character_`; the 32,032-byte file has SHA-256
  `1360ecc3559a978268647ef969af21ac8459da933edbb0a1694e48ef5a0a4a17`.
  No site-bundle byte changed.
- The R 4.5.2 manifest still records 112 runtime files and 91 packages. Its
  `data/search_index.rds` checksum is now
  `27c2c412ad0546971103b1de603b60c4`; the complete committed manifest SHA-256 is
  `9dc3b0ff85b42ffada7ee0b7388027f796d08931a6fe398134433ccbff2aa2d2`.
  Merged-main run `30864227238` uploaded exact manifest artifact `8875517238`
  (61,350 bytes; digest
  `sha256:a6dadd095f04f752673a200d57e50d11f0a4f718ee67fad00df9036b889af9c0`).
  Downloaded artifact content was byte-identical to the committed manifest.
- Pages run `30864226376` published exact merge `a615d6c` as deployment
  `5735600639`. Content-aware production run `30864227265` then returned HTTP 200
  plus the required semantic bodies for both Pages and Connect on its first
  attempt, with no Startup Error text.
- Signed-in Connect deployment history binds publication #72 at 2026-08-03
  20:01 EDT to exact `main` commit `a615d6c`. It reports “Successfully published”
  with primary `ui.R`, R 4.5.2, 8 GB memory, 2 CPUs, and a five-second publish;
  the deployment log explicitly fetched the full merge SHA and supplied all 91
  required packages.
- Fresh live Connect QA at
  <https://019ec8ff-2a4b-e0e9-871d-07a047a571d3.share.connect.posit.cloud/>
  selected and loaded the default `DCFS` bundle. The rendered release showed 2,717
  individuals, 90 species-level taxa, 543 trap bouts, and 22,644 trap-nights;
  charts, QC, and downloads were present; the app-specific semantic marker was
  true; there were zero `.shiny-output-error` nodes, zero root horizontal overflow,
  and no Startup Error.
- Classification: `suite-platform` and app-local release integrity. Driver
  disposition remains `CONTEXT / HOLD DRIVER INGESTION / NO DRIVER BYTE CHANGE`;
  no ecological Driver decision, adapter, or data byte changed.
- Residual risk: these runs deliberately skipped the live NEON download, so they
  prove deterministic derivation and the restricted review/publish path, not a new
  upstream fetch. Next concrete action: let the next controlled full refresh run
  with download enabled, independently review its source/data delta, and promote it
  only through the same exact-head reviewer PR and production gates.

## 2026-08-05 19:31 MST - visible illustration-badge removal candidate / [Codex]

- **Outcome/source:** implemented on isolated branch `codex/remove-visible-art-badge`
  from GitHub-verified default `main`
  `1a768b4ae676e44dcc171ee756ae2595b04d26cb`. Classification is `product/UI` plus
  `suite-platform`; scientific and Driver disposition remains
  `CONTEXT / HOLD DRIVER INGESTION / NO DRIVER BYTE CHANGE`.
- **Scope:** removed only the visible Pages and in-app illustration `figcaption`
  and the dead `.art-note` / `.gbt-poster-art figcaption` styling. The exact static
  art and hashes, descriptive alt text, provenance, hook, promise, one CTA, one
  Driver route, DPID, activity-density/population/site-health/occupancy/causality
  limits, bundles, estimators, and exports are unchanged. No historical receipt was
  rewritten.
- **Executable/normative policy:** `scripts/check_cover.mjs` now fails if the badge
  sentence, markup, or CSS returns on either entry surface. Current AGENTS,
  provenance, and Driver package put illustration status in meaningful alt text and
  durable provenance without an ornamental badge while retaining visible scientific
  claim limits.
- **Static/local results (PASS):** all R files parsed under local R 4.5.3; Node
  syntax, the four-handler contract, `check_cover.mjs`, shell syntax for
  `post_deploy_smoke.sh`, and `git diff --check` passed. `test_helpers.R` and the
  complete bundle verifier cannot run in this local library because `dplyr`/`tibble`
  are absent; pinned Ubuntu 22.04/R 4.5.2 remains authoritative.
- **Focused visual/accessibility result (PASS):** read-only local Pages renders at
  1280×900, 390×844, and 320×720 retained the approved beetle/trap crop, art-first
  compact order, unchanged alt, zero badge nodes, 52 px CTA inside the first
  viewport, root client/scroll equality of 375/375 and 305/305, and no console
  warning/error. Keyboard order is Skip → Driver → CTA with a 3 px visible outline.
  This is local Pages evidence, not an in-app or production receipt.
- **Expected manifest gate (BLOCKED pending pinned regeneration):** manifest file
  comparison shows only intended runtime drift: `ui.R`
  `19b6c308b04b918542a7829e988480fc` →
  `9281ef451428219b3f379866c0e34c3e` and `www/styles.css`
  `857c7f713937ebc2c2c716325965e4c7` →
  `8401332cee063caa03a418eb5f494373`. `verify_bundle.R` stopped earlier on the
  missing local `tibble` package; do not hand-edit the manifest or treat this
  noncanonical runtime as a release producer.
- **Exact derived-byte route:** this repository has no dedicated manual manifest
  workflow. After the source commit is pushed to a review branch, literal-head
  **`Validate Ground Beetle Tracker`** PR CI regenerates and validates the pinned
  manifest, uploading `ground-beetle-manifest-<source-sha>` after the preceding
  gates pass (`ground-beetle-manifest-UNVALIDATED-<source-sha>` is diagnostic only
  and must never be promoted). Commit the validated artifact byte-for-byte in the
  same review branch and require the next exact head to pass. The broader
  **`Propose NEON data refresh`** dispatch with `skip_download=true` is available
  for controlled derived-data rebuilds, but is not required for this focused code
  change.
- **Post-merge publication/health route:** Connect content
  `019ec8ff-2a4b-e0e9-871d-07a047a571d3` is git-backed to watched `main`; a reviewed
  main merge automatically triggers Connect publication. Main push also runs
  **`Verify production after main publication`** / job `semantic_health` after a
  45-second delay. `scripts/post_deploy_smoke.sh` rejects host error text and
  requires exact marker `ground-beetle-tracker-v1`, emitted as the content of the
  UI meta named `ddl-app-ready`, while separately checking Pages. Confirm the exact
  Connect deployment identity; the marker alone is not revision proof.
- **Writes/cleanup/residual risk:** no push, PR, dispatch, manifest edit, Connect
  action, Pages deployment, production probe, bundle/science change, or Driver write
  occurred. Temporary preview server and browser tab were closed. Exact pinned
  manifest bytes, complete science/bundle/offline boot, in-app runtime geometry,
  merge identity, Connect restore, and semantic production health remain unclaimed.
- **Next action:** commit this source candidate locally. When authorized, push it to
  review, promote only `ground-beetle-manifest-<exact-source-sha>`, require green
  literal-head CI, merge intentionally, confirm the exact Connect-deployed revision,
  and close with public Pages/Connect 1280/390/320 plus representative-site QA.
