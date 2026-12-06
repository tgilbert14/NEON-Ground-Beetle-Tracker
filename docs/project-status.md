# Project status: NEON Ground Beetle Tracker

As of: 2026-12-04 · Version: `main` @ `ea9b5d9` plus the effort-audit draft PR
(`effort/2026-12`) · Stage: live on Posit Connect Cloud (git-backed from `main`) and
GitHub Pages.

> Cold-boot agents: read this, `docs/BUILD-TEST-HANDOFF.md` and
> `docs/SCIENCE-CONTRACT.md` before flagging anything. The **Deliberately deferred**
> section is binding: those items were decided, with the reason recorded.

## Now (blocks a ship, a demo or a user)

- [ ] **Review and merge the effort-audit PR** (`effort/2026-12`, lead). It applies
  the approved fixes from `neon-polish-2026-12/effort-audit/ground-beetle.md`:
  long deployments (more than 21 days per trap) leave every rate and 8 site-years
  have no rate (D2); the range map, ordination, indicator species and site table
  work per trap-night (D3, D4, D6); the 2023 kept-plot note (D5); the 4-to-3-trap
  note on detection frequency (D7); "How this site was sampled" with dated notes;
  and the Atlas feed `data/annual_signals.rds` (contract `neon-annual-signals-v1`).
  Trend verdicts change at ABBY, DEJU, DELA, HEAL, MLBS and TEAK (see the PR table).
  PRs #25, #29 and #30 to #32 merged on 2026-12-04.
- [ ] **Set `CARTO_BASEMAP_KEY` on the Connect content and republish** (Tim, Connect
  dashboard). Every live tile currently comes from the keyless Esri fallback.

## Next (real, not urgent)

- [ ] **Plot-matched annual estimator** for the 2023 cut from 10 plots to 6
  (`glm(count ~ factor(plotID) + factor(year), offset = log(trapnights))`), with a
  synthetic test that 6-plot and 10-plot estimates agree. Needs HK sign-off because
  it changes the units the trend, the seasonal card and the PDF read. Until then the
  app marks 2023 as a design break and does not call a trend clear when it rests on
  2023. Owner: cara (method), HK (estimator), lead.
- [ ] **Confirm what "Amara cupreolata group" covers** (cara). It counts as one
  species where no member species is present; at BLAN and CLBJ it sits next to
  *A. impuncticollis*.
- [ ] **Sign the effort ceilings in `scripts/verify_bundle.R`** (cara): at most 2%
  of plot-bouts may be long deployments and at most 5% of site-years may have no
  rate (RELEASE-2026: 0.89% and 10 of 393, the 8 long-deployment years plus DSNY
  and OSBS 2013 with no beetle record). Both are provisional until signed.
- [ ] **Name a cause for the 33 long deployments in 2021** at DELA, LENO, SJER,
  SOAP and TEAK (cara). They leave the rate like the others, but no NEON note
  explains them, so their sampling note says nothing about why.
- [ ] **The Atlas reads `data/annual_signals.rds`** (Atlas session, effort audit D1
  and D8): `beetle_activity` divides by every sampled trap-night, so the Atlas's
  catch-only rates fall (SRER 2021: 10.3 to 5.14; GUAN 2021: 2.38 to 0.037).
- [ ] **The driver cards follow** (separate change, lead): `R/seasonal_env.R` was
  not edited, but the seasonal card and the exploratory scan read the shared rate
  helpers, so long deployments now leave their annual values too. The seasonal
  card's lead association moves at 14 sites; at STER it no longer survives the
  adjustment (r -0.68 on 7 years, adjusted p under 0.001, became r -0.50 on 8,
  adjusted p 0.43), and DEJU has too few years for a card. The scan's top hit
  changes at DEJU, NIWO, OAES, RMNP and SERC. Thin years still enter the card.
- [ ] **Branch protection on `main`** (Tim): a ruleset requiring a PR and the
  `contracts` check, no force-push or deletion.
- [ ] **Two layout calls from the December polish** (lead): whether the welcome
  dialog should still open over the cover on a first visit, and whether the
  Seasonality tab should lead with the monthly activity chart instead of the
  seasonal climate card and the exploratory driver scan above it.
- [ ] **Actions policy** (Tim): allow only selected actions and require full-SHA pins
  (every workflow already pins SHAs).

## Later (polish)

- [ ] Run axe-core on the landing and a loaded site once it is available in the
  toolchain (every serious finding from the 2026-10-18 audit was fixed and checked
  by direct DOM measurement; no axe rerun has been done).
- [ ] The phone poster wraps the long Atlas name to four lines; the CTA still sits
  inside the first screen.

## Deliberately deferred (do not re-flag; decided, with the reason)

- **Provisional NEON records stay out.** The bundle is released data only, pinned
  to one release (`GBT_RELEASE`), because expert identifications arrive after the
  provisional window. Adopting a newer release is a reviewed bump of `GBT_RELEASE`;
  the `release_watch` job opens an issue when NEON publishes one.
- **No cross-site richness rank.** `docs/SCIENCE-CONTRACT.md` holds cross-site
  rankings until protocol-change fixtures exist; raw richness moves sites up to 18
  rank places once rarefied. The rank banner, richness-sized dots and the
  richest-first table order were removed on purpose.
- **`scripts/write_manifest.R` reserialises the manifest with jsonlite** instead of
  targeted text edits (connor doctrine). Accepted: the output is deterministic, and
  the `check` workflow compares file checksums with the files and package names,
  versions and sources with what CI installs, ignoring build stamps.
- **No CSP, HSTS or framing headers on the app or cover.** Both hosts (Connect Cloud
  share URLs and GitHub Pages) control their headers; no repo change can set them.
  Revisit only if a client embed needs them (custom domain behind Cloudflare).
- **Playwright tile canary in CI** (audit GB-15): not added. The basemap fallback is
  an owner configuration issue (the Connect content variable), and the `live`
  job already proves the deployed revision; a browser in CI was judged not worth its
  weight for this one check.
- **The keepalive job is a trial.** Whether re-enabling an enabled workflow resets
  GitHub's 60-day inactivity clock is undocumented; a merged commit is the
  documented re-arm.
- **Doctrine drift in `neonize.md`** (single Atlas route on the cover vs a ten-app
  grid) is not an app defect: the cover follows the playbook's Living Poster V1
  frame. The doctrine session owns that text.
