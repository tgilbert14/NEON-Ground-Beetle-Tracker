# Ground Beetle Tracker science contract

This contract separates sampling opportunities from biological outcomes and defines
what the application may claim. It is the scientific source of truth for tests,
bundles, labels, exports, and Driver integration.

## Source and scope

- NEON data product: `DP1.10022.001`, Ground beetles sampled from pitfall traps.
- Intended population: observations made under NEON's pitfall-trapping protocol at
  the terrestrial sites and dates represented by the committed source data.
- Primary outcome: Carabidae individuals caught, reconciled to the authoritative
  expert taxonomic identification where available.
- Release policy: the bundle holds released data only, pinned to one NEON release
  (`GBT_RELEASE`, today RELEASE-2026, DOI https://doi.org/10.48443/q9ne-6b77) with
  `include.provisional = FALSE`. Expert identifications arrive after NEON's
  provisional window, so provisional records stay out until a release includes
  them. Adopting a newer release is a reviewed change to `GBT_RELEASE`; the refresh
  workflow's release watch opens an issue when NEON publishes one.
- Interpretation: effort-normalized catch is **activity-density**, not absolute
  population density, site health, habitat quality, or a causal climate response.

## Opportunity and outcome grains

The physical sampling opportunity is a valid pitfall-trap deployment represented
by the field-effort table. Its most specific available identity is:

`siteID x plotID x collection bout x trap identity`

The application may aggregate that to plot-bout or site-time grains only after the
physical opportunities are resolved. A valid sampled opportunity with no carabid
catch contributes effort and a zero outcome, except in a site-year where no
opportunity holds a carabid record: that zero is not confirmed (below). Missing,
invalid, or indeterminate effort contributes neither a zero nor an estimated
denominator.

The biological outcome grain is a taxon catch record within a sampled opportunity.
Positive sorting records cannot, by themselves, enumerate zero-catch sampling
opportunities.

## Required estimator behavior

### Activity-density

For an eligible scope:

`100 x sum(Carabidae individuals caught) / sum(valid attempted trap-nights)`

- Deduplicate physical effort before summing it across taxa.
- Include valid zero-carabid opportunities in the denominator.
- Do not silently fall back to raw counts in a panel labelled catch per 100
  trap-nights.
- Suppress or label unavailable when the denominator cannot be established.
- Long deployments (effort audit D2, 2026-12). A plot-bout whose traps stayed open
  more than 21 days per trap (trap-nights divided by traps sampled; the protocol
  bout is 14 days) leaves both the catch and the trap-nights of every rate, and the
  QC panel flags it (`longdeploy`). The trap-night tile and the effort totals still
  count it. RELEASE-2026 has 299 such plot-bouts out of 33,550 (0.89%).
- A site-year where long deployments gave more than half of its trap-nights has no
  rate: CLBJ, DSNY, JERC, ORNL, OSBS, SERC and TALL in 2020 (COVID-19) and YELL in
  2022 (the Yellowstone flood). The trend leaves the point out and the effort
  table says "no rate".
- A site-year in which no sampled plot-bout, long ones included, holds a carabid
  record has no rate (lead decision 2026-12-06). The data cannot tell traps that
  caught none from samples never sorted, so that zero is not confirmed. There is no
  threshold: one beetle in one plot-bout keeps the year's rate. RELEASE-2026 has two
  such years, DSNY 2013 (68 plot-bouts, 3,654 trap-nights in the rate) and OSBS 2013
  (49 plot-bouts, 2,506 trap-nights), which read 0.00 before. The rule lives in
  one place, `beetle_plot_bouts()` (`no_record`, reason `NO_RECORD_REASON` in
  `R/helpers.R`). `beetle_site_years()` reads it, and the trend, its verdict, the
  driver card, the effort table and the Atlas feed read it there. The chart bands
  the year with its note.
- The pooled numbers follow the same rule (a second lead decision, 2026-12-06):
  every pooled view reads `beetle_confirmed_plot_bouts()` or
  `beetle_rate_plot_bouts()`, so the plot-bouts of a year with no carabid record
  leave the site rate, the species and month rates, the heatmap's sampled months,
  detection frequency, species accumulation, indicator values, the range map, the
  site table, the search index and the trend's season calendar. The trap-night tile
  and the effort totals still count them, and the yearly series, the site-years and
  the Atlas feed do not change. RELEASE-2026, before and after: DSNY's site rate
  4.67 to 5.10 per 100 trap-nights (43,405 to 39,751 trap-nights in the rate), OSBS's
  4.39 to 4.62 (49,592 to 47,086); detection frequency over 923 to 856 plot-bouts at
  DSNY and 1,044 to 995 at OSBS; the accumulation curve over 964 to 896, 1,064 to
  1,015, and 224 to 214 at YELL, whose 2022 has no record and was all long
  deployments. A site with no carabid record in any year has no pooled rate.
- The date window does not move the rule (a lead decision, 2026-12-06). A site-year
  is judged on the site's whole loaded record: `filter_window()` marks every row
  with its site-year's answer (`mark_record_years()`, column `year_has_record`)
  before it cuts, and `beetle_plot_bouts()` keeps the mark wherever a row carries
  it. A window that ends before a year's first record, or starts after its last,
  keeps that year's sampled plot-bouts as confirmed zeros. A table that never went
  through a window (a bundle, the precompute, the feed, a test fixture) carries no
  mark and is judged on its own rows. Before the fix, GUAN 2015-10-19 to
  2018-09-16 flagged 100 of its 360 plot-bouts and rated over 14,000 trap-nights;
  the whole-record answer is none flagged and 18,186.
- A site-year is thin when its trap-nights, after long deployments leave, are under
  half the site's median year. A thin year is drawn grey, keeps its value, and is
  left out of every trend fit and verdict.
- Every rate the app shows or exports carries its effort: the CSVs carry
  trap-nights and catch per 100 trap-nights, and the zip adds
  `effort_by_year.csv` and `sampling_notes.csv`.

### Species richness and composition

- Reconcile parataxonomist records to the authoritative expert identification.
- Count richness only for accepted species-level ranks. Coarser identifications may
  remain in total catch/activity summaries but never count as species.
- The species key is the binomial. Subgenus tags are stripped and every trinomial
  (nominal or not) is merged into its species, so one species never counts twice
  under two names. A species-group call ("Genus a/b") counts as one species only
  when no member species was caught at that site; otherwise it stays in abundance
  with `species_level = FALSE`. The verbatim NEON name travels in the export as
  `scientificName_verbatim`. (Lead ruling 2026-10-21, audit item 15.)
- Richness is observed/minimum richness unless an explicitly tested estimator and
  its uncertainty/support diagnostics are shown.
- Composition is compared on effort, not raw catch (effort audit D3, D4, D6). The
  ordination (Bray-Curtis, PCoA) and the indicator species use each species' catch
  per trap-night in each site-year or plot-year; the range map sizes its dots by
  catch per 100 trap-nights, with raw individuals in the tooltip; the site table
  carries a catch per 100 trap-nights column. Site-years with no rate stay out of
  the ordination. The indicator values, the range map and the site table leave out
  long-deployment plot-bouts and the plot-bouts of a year with no beetle record
  (DSNY and OSBS 2013). Indicator specificity is a share across sites, so that rule
  moves indicator rows at other sites too: on RELEASE-2026, 36 of 506 rows move,
  20 at DSNY and OSBS and 16 at ten other sites, where the indicator value moves by
  0.4 or less and Oxycrepis crenata's indicator site moves from TALL to OSBS (3.6 at
  both). The largest move is Pasimachus sublaevis at DSNY, 66.2 to 74.5. The
  ordination does not change.
- Indicator-species fidelity counts only plot-years with at least 5 bouts, said in
  one line under the table. A species is left out when a site whose fidelity cannot
  be assessed (no such plot-years; today only BARR) would outscore its best
  indicator value on specificity alone.

### Occupancy-like summaries

- The denominator is sampled opportunity units at the stated grain, including
  valid non-detections, and leaving out the units of a site-year with no carabid
  record (their non-detections are not confirmed).
- A ratio formed only from units containing positive carabid records is a
  catch-conditioned detection share and must not be called occupancy.
- No detection-probability correction is implied unless a separate reviewed model
  supports it.
- A plot-bout is 4 traps before 2018 and 3 from 2018, so a plot-bout detects more
  in the early years; the detection-frequency table says so in one line (effort
  audit D7).

### Temporal trends

- Annual values must share the same effort-opportunity contract as activity-density.
- Per-trap-night effort absorbs the 2018 change from 4 to 3 traps per plot. It does
  not absorb the 2023 cut from 10 plots to 6 per site: the kept plots can catch more
  or fewer beetles than the old set, so the 2023 value is not directly comparable
  with earlier years. Trend charts and the PDF carry design-change markers at 2018
  and 2023 and the copy must not claim the 2023 change is normalised away. A
  plot-matched estimator is a separate HK-reviewed methods decision.
- The 2023 kept-plot ratio (effort audit D5) is computed in `scripts/precompute.R`:
  the 2017 to 2022 rate on the plots NEON kept for 2023, divided by the rate on
  every plot. Where it falls outside 0.8 to 1.25 (RELEASE-2026: BARR 0.78, MOAB
  1.31, ORNL 0.66, PUUM 1.42, RMNP 0.53) the site's sampling notes say how far
  2023 reads high or low for that reason alone. It is a note only: no estimator,
  fit or driver scan changes with it.
- Every trend chart shows the site's design lines (dashed) and gap bands, each with
  a dated note and its source, and a "How this site was sampled" link opens the
  year-by-year effort table and the notes (`R/sampling_notes.R`). The COVID-19 band
  is drawn only where the site's own 2020 was a gap.
- A trend is tested only with at least 6 years (the suite standard); fewer years
  get a direction-only reading.
- A trend verdict may say "statistically clear" only when the fit also holds,
  with the same sign, after dropping the 2023 value (and at least 6 years remain),
  and when it also holds on a season-standardised series: core months are those
  sampled in at least 75% of years, a year missing a core month is a partial
  season (for example 2020, when NEON reduced sampling for COVID), and the check
  refits on full-coverage years only (at least 6). The calendar counts years and
  months from the plot-bouts behind the pooled rates, so a year with no carabid
  record does not count: at DSNY that makes May a core month and 2021 (no May bout)
  a partial season. The season check reads p = 0.28, not 0.17, and the verdict
  keeps its words; the paragraph under it and the 2021 hover add the app's usual
  line naming 2021 as a partial season. When 2023 is in the series the
  season check also leaves 2023 out, so both exclusions apply together. A check
  that lacks 6 comparable years is reported as "cannot be confirmed", not as a
  failure.
- The seasonal climate card tests every year the Atlas feed does not mark thin
  (`beetle_activity` rows of `data/annual_signals.rds` with `thin` FALSE). 2023
  stays in its annual response, and so does a partial-season year unless it
  missed at least half the usual season's trap-nights (the feed's partial-season
  rule, below); its n >= 6 and p gates count them. The trend verdict's checks
  above leave out 2023 and every partial-season year.
  When significance rests on 2023 the verdict reads as an apparent change that
  depends on a non-comparable year; the plotted values and the slope are unchanged.
- Preserve the existing small-series gate and show the number of supported years.
- OLS trend language is descriptive; it does not establish population change or a
  causal driver.

### Environmental relationships

- Preserve the deseasonalization, support floors, candidate-search disclosure, and
  circular-shift/permutation null.
- Label surviving or non-surviving associations as exploratory. Never present the
  best lag/correlation from a scan as causal evidence.

### The Atlas feed (`data/annual_signals.rds`)

The Cross-Product Response Atlas reads this app's yearly signals from one file,
built by `scripts/build_annual_signals.R` from the committed bundles with the app's
own helpers, under the suite feed contract `neon-annual-signals-v1`:

- A plain data frame with exactly `site` (chr), `year` (int), `signal` (chr),
  `value` (num), `unit` (chr), `effort` (num), `effort_unit` (chr), `thin` (lgl)
  and `note` (chr), one row per site, sampled year and signal. A year with no
  sampling has no row; `note` is `""` when there is nothing to say.
- `beetle_activity`: individuals per 100 trap-nights, every sampled plot-bout
  counted (zero-catch ones too), long deployments left out of both parts. It is
  the trend chart's yearly value. The Atlas used to divide by the trap-nights of
  catch-bearing plot-bouts only, which inflated the rate (SRER 2021: 10.3 on 1,666
  trap-nights, now 5.14 on 3,346; GUAN 2021: 2.38, now 0.037).
- `beetle_richness_rare`: expected species-level taxa in 50 species-level
  individuals (Hurlbert rarefaction, the Diversity tab's formula); NA below 50.
- `effort` is the trap-nights behind the value; `thin` follows the thin and
  no-rate rules above. A value stays filled on a thin row wherever it can be
  computed; it is NA only with no trap-nights left (YELL 2022, TALL 2020), in a
  year with no beetle record in any plot-bout (DSNY and OSBS 2013, where `effort`
  still gives the year's trap-nights, long deployments left out), or under 50
  individuals, and `note` says why. The feed's `thin_rule` attribute states the no-record rule.
- Partial seasons (lead decision 2026-12-15, from the beetle specialist's review).
  The season calendar is the one the trend's season check reads
  (`beetle_season_calendar()` in `R/helpers.R`): trap-nights by year and month over
  the plot-bouts behind every rate, core months being those with trap-nights in at
  least 75% of the site's years. A year with a rate and no trap-nights in a core
  month is a partial season (`beetle_partial_season()`). Its share of the usual
  season missed is the usual trap-nights of the missed core months over those of
  all core months, a month's usual being its median over the site's full-season
  years (a year that skipped the month counts 0). At a site with no full-season
  year the median runs over every year in the calendar; a core month has
  trap-nights in at least three of those years in four, so the usual season is
  never 0 (no RELEASE-2026 site needs this). The row is thin when the share is at
  least 0.5 (`THIN_EFFORT_SHARE`), on top of the rules above, and its value stays.
  Every partial row's note reads "partial season: no Jun, Jul bout", and a row
  thin for this reason adds "68% of the usual season's trap-nights missed". Effort
  only: no catch enters either number. A year with no rate is not judged and keeps
  its own reason; all 10 such site-years also lack a core month. RELEASE-2026: 90
  site-years lack a core month, 80 of them with a rate. 21 of the 80 were thin
  already; of the 59 tested ones (57 without PUUM), six become thin: DELA 2017,
  HEAL 2015, KONZ 2015 (exactly half), TOOL 2020, UKFS 2015 and WREF 2020. Tested
  `beetle_activity` site-years go from 356 to 350 (351 to 345 without PUUM). No
  value or effort changes. The data zip's `effort_by_year.csv` gives each year's
  `partial_season`, `core_months_missed` and `season_share_missed`.
- Why the trend and the feed treat partial seasons differently. The trend's
  season check leaves out every partial year because it asks one question, whether
  the trend holds on like-for-like seasons. The feed marks thin only the years
  that missed half a season or more because each year's value is tested against
  that year's own weather (the climate card here, the Atlas across sites), and a
  year that missed a small part of its season reads close to its full-season rate.
  Re-rating each site's full-season years on only the months a tested partial year
  sampled moves the rate by a median factor of 1.07 (IQR 0.99 to 1.13) for the 53
  that missed under half, where a site's yearly rates typically spread by a
  factor of 1.5 (one standard deviation of the log rate); the six that missed
  half or more move by 0.28 to 1.27 (HEAL 2015 0.28, KONZ 2015 1.24). Marking every partial year thin would
  drop 57 of the 351 tested site-years outside PUUM (16%); the half-season rule
  drops 6 (1.7%). The specialist's scripts, rerun with R 4.5.2 on 2026-12-15.
- Values are rounded to 6 decimals, and the attributes (`contract`, `product`,
  `release`, `data_through`, `thin_rule`, `signals`) carry no build date, so the
  same bundles always give an `identical()` object. `ci/test.sh` rebuilds the feed
  into a temporary file and fails on any difference; `scripts/verify_bundle.R`
  recounts both signals for every site; the refresh workflow builds it twice and
  compares bytes.

## Claims matrix

### CAN

- Describe which expert-reconciled carabid taxa were caught in supported samples.
- Compare within-site activity-density through time when opportunity-complete
  effort and support gates pass.
- Show species-level observed richness, composition, introduced-species context,
  seasonal activity, and exploratory environmental associations with their stated
  gates and caveats.
- Treat PUUM (Hawaii, NEON domain D20) richness as a floor: NEON reports some
  state-listed taxa there only above species rank.

### CANNOT

- Estimate absolute beetle abundance or population density from pitfall catch.
- Treat catch-conditioned effort as complete sampling opportunity.
- Infer ecosystem/site health from carabid catch alone.
- Claim environmental causation from an observational best-lag correlation.
- Turn missing sampling into a biological zero.

### HELD

- Cross-site rankings and occupancy-like outputs remain held until committed
  bundles include opportunity-complete field-effort rows and adversarial fixtures
  prove zero-catch, missing-effort, duplicate-effort, and protocol-change behavior.
  The effort-row half is met (46 of 46 bundles carry explicit effort anchors); the
  protocol-change fixture half is not, and raw observed richness moves up to 18
  rank places once rarefied to a common catch. So on 2026-10-21 the Biogeography
  "#N of 46" rank banner, the richness-sized dots on both maps (the front-door
  picker and the Biogeography map) and the richest-first default order of the site
  comparison table were removed rather than the gate cleared. Any future rank must
  first clear this gate in writing here and then rank on rarefied richness with
  per-site coverage shown.
- Driver metric adoption remains held until the same source definition passes the
  pinned build, bundle, manifest, and deployed semantic-health gates.

## Required fixtures

1. A valid field opportunity with no carabid catch contributes trap-nights and zero
   catch.
2. Multiple taxa from one trap/bout do not multiply the effort denominator.
3. Missing or invalid effort is unavailable, not zero.
4. Expert ID overrides the provisional name/rank without duplicating catch.
5. Genus/family records do not inflate species richness.
6. Introduced-species flags survive aggregation and export.
7. Protocol-era changes remain comparable through actual attempted effort, not a
   hard-coded trap count.
8. Short time series and under-supported environmental scans fail closed.
9. Bundle, UI, codebook, CSV, card, and PDF labels agree with this contract.
10. Real-site regressions for the effort rules (`scripts/test_helpers.R`): CLBJ
    2020 has no rate and the site rate is 3.44 per 100 trap-nights; SERC 2020 and
    YELL 2022 have no rate; MLBS keeps its thin years out of the fit; HARV's
    Bray-Curtis distance is 0.276; Apenes iviei's GUAN fidelity is 7 (not 55); RMNP's
    kept-plot ratio is 0.53; the no-rate site-years are the audit's eight plus DSNY
    and OSBS 2013, which have no rate in the app, the trend, the driver card and the
    feed; no beetle_activity value the feed marks as not thin is zero; SRER 2021
    activity in the Atlas feed is 5.14.
11. A year with no carabid record in any plot-bout has no rate, and a year with one
    beetle in one plot-bout keeps it: `scripts/test_annual_signals.R` (a made-up
    site through the feed builder and the trend) and the oracle fixture in
    `scripts/verify_bundle.R`.
12. The pooled rule: the made-up site's pooled rate leaves its no-record year out
    (100 x 78 / 504, not / 672) in `scripts/test_annual_signals.R`; the real-site
    pooled values above (site rate, detection, accumulation, a monthly rate and a
    heatmap cell, the season check, indicator fidelity, the range map, YELL) in
    `scripts/test_helpers.R`; and `scripts/verify_bundle.R` recounts every site's
    pooled trap-nights and rate on its own, checks them against the site index, the
    range-map table and the search index, and carries a fixture for the rule
    (100 x 76 / 336, not / 504).
13. The rule through a date window, in `scripts/test_helpers.R`: a made-up year
    whose first two bouts caught nothing, windowed to end before its first record,
    keeps those plot-bouts in the denominator (168 trap-nights, none flagged); a
    window of a window keeps the whole-record answer; a plain subset that skipped
    the window is judged on its own rows; GUAN 2015-10-19 to 2018-09-16 flags none
    of its 360 plot-bouts and rates over 18,186 trap-nights; DSNY 2013 alone has no
    rate, and a window starting inside it keeps 2014's 4,901 trap-nights.
14. Partial seasons: `scripts/test_annual_signals.R` runs two made-up sites through
    the helper and the feed builder. At one, a year that missed 100 of 200 usual
    trap-nights is thin with its value kept, a year that missed 40 is noted and not
    thin, and a year with no rate is not judged. At the other, no year is a full
    season, so each month's usual is its median over every year. In
    `scripts/test_helpers.R` the helper's partial years equal the trend's at every
    site, the six newly thin site-years and the counts above hold, and the data
    zip's effort table gives the feed's thin years. `scripts/verify_bundle.R`
    recounts the rule from the bundle rows alone and carries a hand-written
    fixture.
