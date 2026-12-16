# Ground Beetle Tracker to Driver knowledge package

This package records what the companion app can safely contribute to Driver
Cascade. It does not authorize a Driver artifact change by itself.

## Current disposition

**`CONTEXT / HOLD DRIVER INGESTION / NO DRIVER ARTIFACT BYTE CHANGE`**

The app-side opportunity contract and release gates are complete. Production
authority `a615d6cdf550ea19ea13448bd234004f94de312e` backs the verified Pages
showcase and the Connect runtime that serves the validated opportunity-complete
activity-density family. The remaining hold applies only to Driver integration: a
separate pinned Driver adapter has not yet been reviewed, and its eligible
site-month/year join and support have not yet been measured. That integration
review must also register the seasonal mechanism and prove old/new Driver parity
before suite synthesis. No Driver artifact byte changed.

## Source identity

- Repository: `tgilbert14/NEON-Ground-Beetle-Tracker`
- Source product: NEON `DP1.10022.001`
- Production source: `main` at
  `a615d6cdf550ea19ea13448bd234004f94de312e` (short `a615d6c`)
- Historical audit baseline: `main` at
  `ff82104db2fb944af897df9c12dc2cff108ce52e` (short `ff82104`)
- Release family: 46 bundles / 100,163 rows / 33,012 opportunity anchors /
  67,151 catch rows; R 4.5.2 / 91 packages / 112 runtime files
- Pages: <https://tgilbert14.github.io/NEON-Ground-Beetle-Tracker/>
- Connect: <https://019ec8ff-2a4b-e0e9-871d-07a047a571d3.share.connect.posit.cloud/>

## What is scientifically useful

- Expert-taxonomist reconciliation and a species-rank gate provide a defensible
  species-level composition/richness basis.
- Catch per 100 trap-nights is the right form for a within-site activity-density
  index when its denominator is built from every valid field sampling opportunity.
- Introduced European carabid context is already represented and should be retained.
- The deseasonalized environmental scan with a circular-shift/permutation null is a
  useful exploratory screen; the null and candidate-search disclosure must travel
  with any result.
- Small-series trend gates and the explicit activity-density caveat are reusable
  scientific protections.

## Deployed opportunity-complete implementation

The released `assemble_beetles()` starts from the independent field-effort
table and emits one explicit opportunity anchor per sampled plot-bout, including
valid zero-carabid bouts. Taxonomy is reconciled at the documented individualID
grain: expert overrides parataxonomist for one pinned specimen, while unpinned
residual counts retain sorting taxonomy. Rate numerators accept only catches with a
matching valid opportunity.

Adversarial fixtures cover zero catch, duplicate and conflicting effort, missing
effort, all-zero sites, expert override without count multiplication, and legacy
fallback. The 46-bundle family, complete indexes, exact manifest, offline source,
custom handlers, cover contract, and semantic-ready behavior passed pinned review
and production validation. The latest deterministic-refresh repair changed only
`data/search_index.rds` and its manifest checksum; no site-bundle or scientific
metric byte changed.

## Remaining Driver adapter and eligible join

App validation is complete. Driver ingestion remains contextual until an
independent adapter is reviewed against this exact production source and measures:

- spatial: `siteID`
- temporal: a reviewed month/year derived from the collection bout
- response: opportunity-complete activity-density, with valid attempted
  trap-nights and zero-catch bouts represented
- taxonomy: authoritative expert-reconciled Carabidae result, with species-level
  gate for richness/composition

The Driver must not interpret this response as population density, ecosystem
health, or causal response to a climate/plant driver.

## Engineering learning for the suite

- A non-missing denominator column on positive outcome rows is not proof of
  complete sampling opportunity. Validate the field-effort roster independently
  and reconcile it to outcomes.
- Shiny 1.13 rejects zero-argument custom-message handlers. Every handler must take
  one payload, even when ignored.
- Public app health requires an app-specific semantic-ready marker and a real Shiny
  session/interaction. HTTP 200 and visible first paint are insufficient.
- Connect manifests must match every runtime byte. The promoted R 4.5.2 manifest
  now covers 112 runtime files and 91 packages; merged-main validation and Connect
  publication #72 passed on exact `a615d6c`.
- The shared Living Poster family is structural, not palette-based. Production
  authority `a615d6c` established the one-hook, one-promise, one-CTA,
  one-Driver-route frame in the Ground Beetle moss-and-copper beetle/pitfall visual
  world and passed exact Pages and Connect verification. The current cover source
  keeps that frame while placing illustration status in meaningful alt text and
  durable provenance rather than an ornamental badge; scientific limits remain
  visible. It becomes production authority only after its own exact-head,
  default-branch, Pages, and Connect receipts; never inherit `a615d6c`'s receipt.

## App promotion evidence satisfied

All app-side gates are satisfied for production authority `a615d6c`:

1. Opportunity-complete effort, taxonomy, zero-catch, and adversarial fixtures pass.
2. All 46 site bundles, derived indexes, exports, and claims validate against the
   registered contract; the unsupported site-health claim is absent.
3. The exact manifest, bundle-only offline source, custom-message handlers, and
   deterministic two-process search-index build pass.
4. Exact-head CI `30864009177`, merged-main validation `30864227238`, Pages
   `30864226376`, semantic production `30864227265`, and Connect publication #72
   bind the same production authority.
5. Pages and in-app Living Posters passed desktop, 390 px, and 320 px verification.

The only remaining hold is the separate Driver adapter and measured eligible join;
it is not unfinished companion-app promotion. Driver artifacts remain unchanged.

## 2026-08-03 EDT - deterministic derived-release addendum

Reviewer-authenticated PR #17 promoted fix source
`1a65342e83e7a5c763dff88ef00511c4d2459af0` and its exact direct-child candidate
`226a45934ecfc6e1a51207344787b6837a5cfaab`; production authority is merge
`a615d6cdf550ea19ea13448bd234004f94de312e`. Exact-head run `30864009177`,
merged-main run `30864227238`, Pages run `30864226376`, and semantic-production
run `30864227265` passed. Merged-main manifest artifact `8875517238` has digest
`sha256:a6dadd095f04f752673a200d57e50d11f0a4f718ee67fad00df9036b889af9c0`.

The reusable engineering lesson is stricter than “rebuild the index.” A derived
artifact must be a pure function of immutable reviewed inputs. Do not embed
`Sys.time()`, a CI run time, or another wall clock in published bytes. A time may
travel only when it is itself part of a reviewed upstream receipt; when no such
authority exists, record an explicit unavailable value. Then invoke the producer
twice as two independent processes in the pinned runtime and require byte equality
with `cmp`, before manifest generation and candidate publication. Semantic equality
inside one process is not a substitute for this two-process byte proof.

The Ground Beetle repair applies that rule to `data/search_index.rds`: the index
now carries `built = NA_character_`, its verifier fails closed on any other value,
and the workflow compares two independent builds. Controlled no-download run
`30863099574` exposed the defect by producing superseded candidate `92bbb2e` from
unchanged bundles; repaired run `30863698398` produced the reviewed deterministic
candidate. The release still contains 46 bundles, 100,163 rows, 33,012 opportunity
anchors, and 67,151 catch rows; only the derived search-index byte and its manifest
checksum changed.

Driver decision for this addendum is **`NONE`** for ecological integration, layered
on the existing **`CONTEXT / HOLD DRIVER INGESTION`** disposition. The repair does
not alter the activity-density estimand, opportunity denominator, zero rule,
eligible Driver join, mechanism status, or scientific claim boundary. No Driver
artifact or ecological data byte changed. The next dependency remains a separately
reviewed, pinned Driver adapter with measured join/support at suite synthesis; the
next app-release check is a full-download refresh through the same exact-head
review path.

## 2026-10-21 MST - species-key and copy addendum (suite audit wave 2)

The species-level composition basis this package calls defensible had a key defect:
NEON publishes one species under several names (nominal trinomials, subgenus tags
and species-group calls), and the app grouped on the raw name, so 36 of 46 sites
counted at least one species twice (GRSM 60 vs 51, UNDE 42 vs 39, SRER 42 vs 41).
`clean_beetle()` now collapses species and subspecies names to the binomial,
strips subgenus tags, and demotes a species-group call when a member species is
present at the site; the published name travels as `scientificName_verbatim`.
After the fix 0 of 46 sites are inflated and UNDE's dominant is the introduced
*Pterostichus melanarius* (25.2%).

The activity-density estimand, opportunity denominator, zero rule and abundance
totals are unchanged; no site bundle byte changed. Copy that claimed per-trap-night
effort absorbs NEON's 2023 cut from 10 plots to 6 is corrected, and the trend
chart marks 2018 and 2023. That cut is a real comparability limit for any Driver
use of the 2023 annual value: the kept six plots catch 0.53x to 1.33x the old set
at the extreme sites. The app now calls a trend "statistically clear" only when it
also holds without 2023: ABBY, MLBS, HEAL and JORN lose that label, BARR, BLAN,
DELA, UNDE, DEJU, DSNY and OSBS keep it. The cross-site richness rank stays HELD
and is no longer shown, and neither map sizes dots by richness.

Reusable engineering for the suite: a species key must be normalised once, where
the table is cleaned, so every downstream consumer inherits it; and
`leaflet::clearPopups()` does not close marker-bound popups, so closing them before
a map is hidden needs `closePopup()` on the client.

Driver decision: **`CONTEXT`** for composition and richness (richer and now
correct, still descriptive) and **`HOLD`** for any annual activity series that
includes 2023 until a plot-matched estimator is reviewed. No Driver artifact byte
changed. Next dependency: an HK-reviewed plot-matched annual estimator, then the
existing separately reviewed Driver adapter with measured join and support.

## 2026-10-21 22:15 MST - wave 2 production closeout

PR #24 merged exact head `eb9351c` as `9680014e647580a67932988e7ac0bb89560c8172`,
which is now both the runtime and the data/science authority. Exact-head CI
`39692994645`, merged-main validation `39726281467`, Pages `39726280935` and
semantic production `39726281393` passed. A headless Chromium harness confirmed
the deployed Connect app serves the merged code (stylesheet md5, title and lang)
and measured the species-key, rank-removal, 2023-verdict and site-picker fixes
live; the measurements are in `docs/BUILD-TEST-HANDOFF.md`.

Engineering learning for the suite: derived indexes that contain an ordination
must be built in the pinned runtime. A macOS build of `data/precomputed.rds`
differed from the pinned Linux build only in PCoA coordinates (at most 2.3e-15),
which is enough to make a scheduled refresh propose a false data change. CI now
rebuilds both indexes before its committed-bytes check.

Driver decision for this closeout: **`NONE`** beyond the addendum above, which
stands (`CONTEXT` for composition and richness, `HOLD` for any annual series that
includes 2023). No Driver artifact byte changed. Next dependency: record this pass
in the Driver suite register and implication backlog, then the HK-reviewed
plot-matched annual estimator.

## 2026-10-26 MST - audit finish addendum (PR #25 candidate)

What changed for Driver use, all on PR #25 (not merged at the time of writing):

- **Release identity is now explicit.** The bundle is pinned to NEON RELEASE-2026
  (DOI https://doi.org/10.48443/q9ne-6b77, generated 2026-01-23, released data only,
  data through 2023-12-20) and recorded in `data/release.rds`. A `release_watch`
  job opens an issue when NEON publishes a newer release or a change-log entry
  newer than the pinned release (today: the DELA closure, 2026-01-29).
- **Roster: 47 sites.** PUUM (Hawaii, D20) joined from RELEASE-2026: 5 years
  (2019 to 2023), 538 sampled plot-bouts, 6,970 beetles, 15 species. Its dominant
  species, *Trechus obtusus* (58%), is introduced; some state-listed taxa there are
  reported only above species rank, so its richness is a floor.
- **Trend verdicts are stricter.** "Statistically clear" now needs at least 6
  years and must hold without 2023 and on a season-standardised series with
  partial seasons and 2023 left out together. On the 46 sites present before PUUM
  that leaves BLAN and DELA declining and OSBS rising; 8 sites show only an
  apparent change. The plotted annual values are unchanged.
- **New site-index columns:** total trap-nights and catch per 100 trap-nights per
  site, checked by an independent oracle in `scripts/verify_bundle.R`.

Engineering learning: a full refresh with download reproduced all 46 existing site
bundles byte for byte, so the producer is deterministic end to end; only the new
PUUM bundle and the derived files changed.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands (`CONTEXT` for composition and richness, `HOLD` for any annual series that
includes 2023). PUUM adds one site outside the current Driver calendar; it changes no
Driver input until the adapter is reviewed. No Driver artifact byte changed.

## 2026-12-04 MST - effort audit addendum (`effort/2026-12` draft PR)

What changed for Driver use (the effort audit, `neon-polish-2026-12/effort-audit/ground-beetle.md`):

- **A feed for the Atlas, under a suite contract.** `data/annual_signals.rds`
  (`neon-annual-signals-v1`) carries `beetle_activity` (per 100 trap-nights, every
  sampled plot-bout counted, zero-catch ones too) and `beetle_richness_rare` (expected
  species in 50 species-level individuals) for 393 site-years at 47 sites, each with
  its trap-nights, a `thin` flag and a `note`. `ci/test.sh` fails when the committed
  file is not `identical()` to a rebuild. The Atlas still reads the site bundles with
  its own catch-only formula until its session switches (effort audit D1 and D8): at
  SRER in 2021 that formula gives 10.3 per 100 trap-nights, the feed 5.14; at GUAN
  2021, 2.38 against 0.037.
- **Long deployments leave every rate.** 299 of 33,550 plot-bouts had traps open
  more than 21 days per trap. Eight site-years have no rate (CLBJ, DSNY, JERC, ORNL,
  OSBS, SERC and TALL in 2020; YELL in 2022); the feed keeps their rows, marked thin,
  with the reason in `note`.
- **The seasonal card and the driver scan moved without being edited.** Both read the
  shared rate helpers, so their annual values now leave long deployments out. The
  seasonal card's lead association changes at 14 sites; at STER it no longer survives
  the adjustment (r -0.68 on 7 years, adjusted p under 0.001, became r -0.50 on 8,
  adjusted p 0.43) and DEJU drops below the 3 years a card needs. The scan's top hit
  changes at DEJU, NIWO, OAES, RMNP and SERC. Thin years still enter the card; the
  driver change that follows decides whether they should.
- **The 2023 kept plots** caught 0.53 to 1.42 times the old all-plot rate at five
  sites (RMNP 0.53, ORNL 0.66, BARR 0.78, MOAB 1.31, PUUM 1.42); `site_index` carries
  `kept_ratio` and `kept_plots` for every site. This is a note only.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands (`CONTEXT` for composition and richness, `HOLD` for any annual series that
includes 2023). The feed is ready for the Atlas session to adopt; no Driver artifact
byte changed.

## 2026-12-05 MST - climate layer 2026-12-3 addendum (`drivers/2026-12-3` draft PR)

What changed for Driver use:

- **The stated-driver table is version 2026-12-3** (`R/climate.R` and
  `data/driver_priors.csv` are byte copies of the suite release). On the
  `beetle_activity` card no tier changes at any of the 47 sites (45 state no driver, 2
  show no clear link). Every no-driver card now says what it waits for: GUAN and LAJA
  gain "catch adjusted for how warm it was while the traps were open", and PUUM gains
  "a dated list of droughts and storms". The two no-link cards (JORN, SRER) also give
  the smallest r their record could show (±0.70 and ±0.79).
- **The build digest covers the card's data.** `data/climate.rds` and
  `data/driver_priors.csv` are now in `DDL_DIGEST_FILES`, so a deploy that lost
  either no longer matches the `live` check.

Engineering learning: a refresh that deletes `data/` and unpacks its candidate keeps
static shared files only because the build job packs its whole checkout. The
digest is what would catch a later change that packs a narrower tree, so it now
names both files.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands. The card is context on this app's own screen; no Driver artifact byte
changed.

## 2026-12-06 MST - no-record years addendum (`fix/unconfirmed-zero-years` draft PR)

What changed for Driver use (the lead's decision of 2026-12-06):

- **A year with no ground beetle record in any trap has no rate.** DSNY 2013 (68
  plot-bouts, 3,654 trap-nights in the rate) and OSBS 2013 (49, 2,506) have a
  collected sample for every plot-bout and no carabid record in any of them. The
  data cannot tell traps that caught none from samples never sorted, so neither
  zero is confirmed. In `data/annual_signals.rds` their `beetle_activity` rows go
  from a non-thin 0 to NA, thin, with the reason in `note`, the way the feed already
  carries YELL 2022 and TALL 2020; `effort` keeps the year's trap-nights. Their
  `beetle_richness_rare` rows were already NA and thin and gain the same reason.
  `thin_rule` names the case. No other row changes, and no non-thin
  `beetle_activity` value is zero: 356 site-years at 47 sites, 351 without PUUM.
- **The app's own series and the driver card read the same rule.** Both years leave
  the trend fit and the card. OSBS's trend is no longer called statistically clear,
  and its tried spring-temperature row moves from r = +0.79 (corrected p = 0.04) on
  10 years to +0.59 (0.27) on 9. Neither site states a weather driver for ground
  beetles, so no card line or tier changes.
- **The pooled rates are unchanged** and still count those plot-bouts as sampled
  with no catch (DSNY's site rate is 4.67 per 100 trap-nights with them, 5.10
  without). Whether they leave too is open for the lead.

Engineering learning: a zero in a rate built from count records needs evidence that
the samples were sorted. The feed's own checks tested shape, determinism and the
thin rule, and passed with both zeros in place. `scripts/verify_bundle.R` now
recounts from the bundle rows alone whether each year holds any record, and
`scripts/test_annual_signals.R` runs a made-up site through the feed builder.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands (`CONTEXT` for composition and richness, `HOLD` for any annual series that
includes 2023). The feed is ready for the Atlas session; its switch should read a
commit that carries this change. No Driver artifact byte changed.

## 2026-12-06 MST - design-change notes addendum (`fix/no-record-pooled` draft PR)

What changed for Driver use:

- **The feed names both network-wide design changes in their first year.** By the
  suite convention, both signals' 2023 rows at all 47 sites carry "6 plots per site from
  2023" in `note`, and at BARR, MOAB, ORNL, PUUM and RMNP also the kept-plot ratio
  ("2023 plots: 0.53x the old rate" at RMNP); both signals' 2018 rows at the 42 sites
  sampled before 2018 carry "3 traps per plot from 2018". A site names a design change
  only when it has a sampled year before it, as the trend chart draws it, so SOAP, WREF
  and YELL, which start in 2018, carry no 2018 note. These are the app's own labels
  from `R/sampling_notes.R`. Only those 178 `note` cells change; `value`, `effort`,
  `thin` and the attributes do not. Per-trap-night effort absorbs the 2018 change and
  not the 2023 one, so an Atlas that reads either year should read the note.
- **The climate card's years, stated as they are.** The card tests every year the feed
  does not mark thin, 2023 and partial-season years included; only the trend verdict's
  checks leave them out. The docs used to say otherwise; the card did not change.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands (`HOLD` for any annual series that includes 2023, which the note now marks in
the feed itself). No Driver artifact byte changed.

## 2026-12-06 MST - pooled-rule addendum (`fix/no-record-pooled-rule` draft PR)

What changed for Driver use (the lead's second decision of 2026-12-06):

- **The Atlas feed does not change.** `data/annual_signals.rds` built from this branch,
  twice, has the same bytes as the file on `main` at `dbd07ce` (md5 `593ff607...`). The
  feed reads `beetle_site_years()` and the eligible catches, and neither moves.
- **The app's pooled numbers follow the no-record rule.** The plot-bouts of a year with
  no ground beetle record in any trap (DSNY and OSBS 2013) leave the site rate, the
  species and month rates, detection frequency, species accumulation, indicator values,
  the range map, the site table, the search index and the trend's season calendar. DSNY's
  site rate goes from 4.67 to 5.10 per 100 trap-nights and OSBS's from 4.39 to 4.62. 36
  of 506 indicator rows move: 20 at DSNY and OSBS, and 16 at ten other sites by 0.4 or
  less, because specificity is a share across sites. The yearly series, the site-years
  and the ordination do not change. `data/precomputed.rds` carries schema 4.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands. The Atlas reads the feed, which is unchanged. No Driver artifact byte changed.

## 2026-12-06 MST - date-window addendum (`fix/no-record-pooled-rule`, second round)

What changed for Driver use:

- **The Atlas feed does not change.** The feed is built from whole site bundles, which
  never pass through the app's date window. Built twice from this branch, it has the same
  bytes as on `802f262` and `dbd07ce` (md5 `593ff607...`).
- **The app's date window no longer moves the no-record rule.** A site-year is judged on
  the site's whole loaded record and the answer is carried through the window
  (`filter_window()`, `mark_record_years()`). Inside a window, the app's pooled numbers now
  agree with the whole record: GUAN 2015-10-19 to 2018-09-16 rates over 18,186
  trap-nights, not 14,000. Engineering learning for the suite: a rule that judges a group
  of rows (a site-year) has to be decided before any row subset and carried on the rows,
  or a subset changes the answer.
- **The PDF report's layout (`733d26a`, 2026-12-06 18:15 MST) is app-only.** The
  no-record clause in the method paragraph prints only where a report's rows hold such a
  plot-bout, and the closing chart moves to page 3 only when it would reach the footer.
  No number, feed column or bundle changes.

Driver decision for this addendum: **`NONE`**. No Driver artifact byte changed.

## 2026-12-06 MST - compare-picker addendum (`fix/compare-none-value` draft PR)

What changed for Driver use:

- **The Atlas feed does not change.** No data file changes; `data/annual_signals.rds`
  keeps md5 `593ff607...`. The branch changes the app's compare picker, the site band in
  a date window with no ground beetle record, three printed wordings (the PDF diversity
  line, the long-deployment flag, "no rate" for a species with no rated catch) and the PDF
  closing chart's axis title. No number, feed column or bundle changes.
- **Engineering learning for the suite:** Shiny's `selectize-plugin-a11y.js` skips an
  option whose value is "", so a "none" entry with that value gets no role or id when the
  list opens from an unfocused field and is never named by `aria-activedescendant` or the
  live region. Give it a non-empty value held in one constant and read through one helper
  (Plant Phenology's `CLOCK_ALL_SPECIES` and `clock_species()`, here `COMPARE_NONE` and
  `compare_site()`). A missing rate prints in words ("no rate"), never "NA".

Driver decision for this addendum: **`NONE`**. No Driver artifact byte changed.

## 2026-12-09 MST - range picker, phone fit and dialog focus addendum (`fix/range-all-sites` draft PR)

What changed for Driver use:

- **The Atlas feed does not change.** No data file changes; `data/annual_signals.rds`
  keeps md5 `593ff607...`. The branch gives "All sites" in the Biogeography range picker a
  value of its own, moves the Seasonality heatmap's note into the chart's title so it fits
  a phone, keeps "r = " and "p = " values on one line outside the driver card, and loads
  the suite's dialog focus block (`www/dialog-focus.js`). No number, feed column or bundle
  changes.
- **Engineering learning for the suite:** plotly 2.25 draws a two-line title one line
  higher than a one-line title, and title automargin moves it up again, so a chart note
  placed from the figure's edge (`xref = "container"`) needs a top pad and a measured top
  edge. `climate_nbsp()` binds "r = " and "p = " only, so a phone can still break
  "p ≥ 0.05" and "p < 0.001".

Driver decision for this addendum: **`NONE`**. No Driver artifact byte changed.

## 2026-12-09 MST - sort record addendum (`feat/sort-status`, draft PR #46)

What changed for Driver use:

- **The Atlas feed does not change.** No data file changes on this branch, and
  `data/annual_signals.rds` keeps md5 `593ff607...`. From the next refresh each site
  bundle is schema 2: its effort anchors gain `sort_status` and `trap_level_year`, and the
  file carries the attributes `sort_evidence` (one row per collected trap sample) and
  `bundle_schema`. The feed reads bundles through `clean_beetle()`, which drops the
  attributes, and no feed column reads the two columns: built from schema 2 bundles in a
  dry run, the feed has the same md5.
- **Not a signal yet.** Whether a trap was sorted and held no carabid is recorded and
  printed only (Phase A). Nothing in the app or the feed counts it, and no Driver reader
  should until the lead decides Phase B from the first real refresh.
- **Engineering learning for the suite:** an attribute on a tibble survives `[`,
  `bind_rows()`, column assignment and `saveRDS()`. A per-file record kept as an attribute
  therefore reaches every subset (a QC flag's rows) unless the one loader drops it, and an
  `identical()` check then fails on the attribute, not on a number.

Driver decision for this addendum: **`NONE`**. No Driver artifact byte changed.

## 2026-12-15 MST - partial-season addendum (`feat/partial-season` draft PR)

What changed for Driver use (the lead's decision of 2026-12-15, from the beetle
specialist's review):

- **A partial season that missed half the usual season is thin in the feed.** A year
  with a rate and no trap-nights in a core month (a month with trap-nights in at least
  75% of the site's years, the calendar the trend's season check reads) is a partial
  season. When its missed months usually hold at least half the season's trap-nights,
  the row is thin and keeps its value. Six tested site-years become thin: DELA 2017,
  HEAL 2015, KONZ 2015 (exactly half), TOOL 2020, UKFS 2015 and WREF 2020, on both
  signals where the richness row was not thin already (HEAL 2015's was). Tested
  `beetle_activity` site-years go from 356 to 350, 351 to 345 without PUUM.
- **Every partial season is named.** The 80 partial site-years with a rate carry
  "partial season: no Jun, Jul bout" on both signals, and the six add the share of the
  usual season's trap-nights missed. The 10 site-years with no rate keep their own
  reason. In `data/annual_signals.rds` 11 `thin` cells, 160 `note` cells and the
  `thin_rule` attribute change; `value`, `effort` and every other attribute do not
  (md5 `593ff607...` to `f217e4ec...`).
- **How to read it.** A reader that tests a year against its own weather leaves out
  the thin rows, now including these six, as this app's climate card does. Its rows
  move at those six sites only, none of which states a weather driver for ground
  beetles, so no card line changes; the tried drivers in the detail dialog lose a
  year each (WREF falls to 5, under the card's 6-year floor). JORN (n 8, r -0.19,
  p 0.65) and SRER (n 7, r -0.22, p 0.59) do not move. A reader that needs like-for-like seasons, such as a trend, leaves out
  every row whose note names a partial season, as this app's trend check does.
- **Why the two differ.** A year that missed a small part of its season reads close
  to its full-season rate (a median factor of 1.07 over the 53 tested partial years
  that missed under half, against a typical spread of 1.5 between a site's years);
  the six that missed half or more move by 0.28 to 1.27. `docs/SCIENCE-CONTRACT.md`
  holds the numbers.

Driver decision for this addendum: **`NONE`** beyond the 2026-10-21 addendum, which
stands (`CONTEXT` for composition and richness, `HOLD` for any annual series that
includes 2023). The feed is ready for the Atlas session; its switch should read a
commit that carries this change. No Driver artifact byte changed.
