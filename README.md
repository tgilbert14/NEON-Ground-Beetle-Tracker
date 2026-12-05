# NEON Ground Beetle Tracker

A Shiny app for exploring the ground beetles (Carabidae) caught in pitfall traps by the
[National Ecological Observatory Network](https://www.neonscience.org/) (NEON), data product
[DP1.10022.001](https://data.neonscience.org/data-products/DP1.10022.001). Pick one of 47 NEON sites to
see which species were caught, how diverse the identified community is, which months beetles are most
active, how the catch rate changed from year to year, and how the site's community compares with the
rest of the network. Catch per trap-night is an activity index, not a population density or a
site-health score, and the app keeps that caveat next to the numbers.

[![Shiny](https://img.shields.io/badge/built%20with-Shiny-1f9bcf?logo=rstudio)](https://shiny.posit.co/)
[![R](https://img.shields.io/badge/R-4.5.2-276DC3?logo=r)](https://www.r-project.org/)
[![Data](https://img.shields.io/badge/data-NEON%20DP1.10022.001-1a7f37)](https://data.neonscience.org/data-products/DP1.10022.001)

**Live:** the [Posit Connect Cloud app](https://019ec8ff-2a4b-e0e9-871d-07a047a571d3.share.connect.posit.cloud/)
and the [GitHub Pages cover](https://tgilbert14.github.io/NEON-Ground-Beetle-Tracker/).

![The app's first screen: a poster of a ground beetle beside a pitfall trap, the question "What moves at ground level?" and a Pick a place button](assets/hero-first-screen.jpg)

## Use it in a minute

1. **Pick a site.** Press **Pick a place** to reach the national map, tap a dot, and choose
   **Explore this site** on its card. You can also pick a state and site by name in the panel under the
   map, or press **Surprise me**. Santa Rita Experimental Range (SRER, Arizona) is the default.

   ![The national site map with the Santa Rita Experimental Range card open, showing 41 species, 10,787 individuals and Explore this site and About this site buttons](assets/walkthrough-01-pick-a-site.jpg)

2. **Read the site at a glance.** The band under the title names the site and its years, with
   **change site**, **report (PDF)** and **data + codebook** beside it. The five tiles count individuals,
   species, effective species (q1), trap bouts and trap-nights for the date window.

   ![SRER loaded: the site band, five summary tiles, the tab bar and the top of the community chart](assets/walkthrough-02-site-overview.png)

3. **Tap a bar in the community chart.** The Overview tab ranks species by individuals caught, and each
   label gives catch per 100 trap-nights. Tapping a bar lists every record behind it, with a CSV
   download.

   ![The records dialog for Discoderus robustus at SRER: 7,823 individuals across 77 sampling bouts and 10 plots, with a table of records and a Download (CSV) button](assets/walkthrough-03-species-records.png)

4. **Check the data-quality flags.** At the bottom of Overview, each flag is something to verify, not an
   error, ranked high, warn or info. Tap a flag to list the exact records behind it, then download those
   rows or the whole QC report as CSV.

   ![The data-quality review with three flags and the open record table for the flag "One species is 83% of the named catch"](assets/walkthrough-04-quality-flags.png)

5. **Open Diversity.** The banner sums up the community in one line, and the note under it says how many
   records were left out of richness because they are not named to species. The left chart gives Hill
   numbers (q0 richness, q1 common species, q2 dominant species); the rarefaction curve compares
   richness at an equal number of individuals.

   ![The Diversity tab: a banner reading 41 beetle species, q1 = 2.3, q2 = 1.4, a note on excluded records, the Hill-number bars and the rarefaction curve](assets/walkthrough-05-diversity.png)

6. **Open Seasonality.** The curve is mean catch per 100 trap-nights by calendar month for every ground
   beetle trapped. Tick **Split by species** to see when each common species peaks; in the heatmap below,
   a month that was never sampled is blank, not zero.

   ![The monthly activity curve for SRER, with peaks in April and September, above the start of the phenology heatmap](assets/walkthrough-06-seasonality.png)

7. **Open Trends.** Each point is one year's catch per 100 trap-nights, with a least-squares trend line.
   Dashed lines mark NEON's design changes (4 to 3 traps per plot in 2018, 10 to 6 plots in 2023), and
   the banner calls a trend clear only if it also holds without 2023 and without partial-season years.

   ![The Trends tab for SRER, 2016 to 2023, with a banner reading roughly flat, p = 0.73, and dashed markers at the 2018 and 2023 design changes](assets/walkthrough-07-trends.png)

## Highlights

**National picker map.** Every site gets the same size of dot, so the map is not a ranking; dot colour
shows how many beetles were caught there. Each dot opens a card with the site's species count, individuals
and most abundant species. **Browse all 47 sites** under the map gives the same choices as a list.

**Meet the beetles.** Cards for the six most-caught named species at the site, with a short note on the
genus where one is known and a marker on introduced European species.

**Biogeography.** A national map that can show one species' range, sized by local abundance; a
Bray-Curtis ordination of every site-by-year community; each site's indicator species (Dufrêne-Legendre
IndVal); and a site table labelled as observed totals, not a ranking.

![The Biogeography tab: the national site map with SRER highlighted, a note that the species count is not a ranking, and the ordination card below](assets/highlight-biogeography.jpg)

**Search the network.** Find one beetle and see every site where it was caught, or list the sites with
introduced European species, or with activity-density above a cutoff you set.

**Seasonal climate read.** Where NEON measures climate at the site, the Seasonality tab asks whether
beetle activity tracks the season that limits it (summer monsoon rain, winter rain or spring warmth). It
says so when there are too few years to read a link. An exploratory monthly scan sits below it, dimmed
unless a permutation test says its best match beats chance.

**Compare two sites.** Choose **Compare with** in the panel under the map to overlay a second site on the
Diversity and Seasonality charts.

**Downloads.** A one-page PDF site report; the site's records as a tidy table zipped with a column codebook
and a provenance README; each chart as a PNG with any pinned cards; and the rows behind every QC flag as
CSV.

**Phone layout.** The same app at phone width, with the site band and tiles reflowed to fit.

<img src="assets/phone-site-first-screen.png" alt="The app on a phone: the title card, the SRER site band with change site, report and data buttons, and the summary tiles in two columns" width="300">

## How the numbers work

Definitions and caveats are copied from the app's help text, methods dialog and code
(`R/helpers.R`, `server.R`).

| Number | How it is computed | How to read it |
| --- | --- | --- |
| Catch per 100 trap-nights (activity-density) | 100 × individuals ÷ trap-nights. Effort is resolved from distinct collected trap records before taxon catches are joined, so sampled bouts with zero Carabidae stay in the denominator. | An activity-density index, not population density. Pitfall catch ∝ activity × density, so fast, large, surface-active hunters score high regardless of true abundance. Per-trap-night effort absorbs the 2018 change from 4 to 3 traps per plot. In 2023 NEON cut sampling from 10 plots to 6, and the plots it kept can catch more or fewer beetles than the old set, so the 2023 value is not directly comparable with earlier years. |
| Individuals | Every beetle trapped in the date window, including records left at genus or family. | Total abundance, before any effort correction. |
| Species (richness) | Distinct species among records named to species, keyed on NEON's expert-taxonomist rank with a scientific-name test as backstop. | Records left at genus or family are kept in total abundance but excluded from every richness-type metric, so they can't inflate diversity. A long singleton tail means richness is a minimum. |
| Effective species (Hill numbers) | q0 richness (all species count equally); q1 exp(Shannon), common species; q2 inverse Simpson, dominant species (Hill 1973; Jost 2006). | When q1 sits near q0 the community is even; far below, a few species dominate. The banner calls evenness q1/q0 of 0.6 or more even, 0.35 to 0.6 moderately uneven, and below 0.35 dominated by a few species. |
| Rarefaction | Expected species in a random subsample of n individuals (Hurlbert 1971), with an approximate ±1 SD band (an independent-species approximation; Heck et al. 1975). | Comparing at equal n stops a site that simply caught more beetles from looking falsely richer. |
| Species accumulation | Cumulative species as sampled plot-bouts accumulate, averaged over random bout orders (Gotelli & Colwell 2001). | A flattening curve means the site's fauna is well sampled. |
| Detection frequency | Share of sampled plot × collection bouts in which each species was caught at least once. The denominator includes valid bouts with zero Carabidae. Species-level IDs only. | Not occupancy: it is not corrected for imperfect detection, and a pitfall encounter depends on movement as well as presence. |
| Monthly activity | Mean catch per 100 trap-nights by calendar month, pooling every ground beetle trapped at the site, including records left at genus or family. | In the heatmap, a sampled month with none of a species is a real 0; a month never sampled is blank (a gap, not a zero). |
| Trend | Annual catch per 100 trap-nights (raw counts when a bundle lacks effort) with an ordinary-least-squares line. | Under 6 years, the app shows the direction only. A trend is called clear only if p < 0.05 and it still holds (p < 0.05, same sign, at least 6 years) without the 2023 value and with partial-season years left out. A hollow marker is a partial-season year. |
| Seasonal climate read | Each driver aggregated by season (monsoon rain Jul to Sep, winter rain Oct to Mar, spring temperature Mar to May), one value per year, correlated with the site's yearly catch rate in the same year. Partial-season years and 2023 are left out. | Per-site n is only a handful of years, so it is suggestive, not significant. Under 6 years it says there are too few to read a link, and it reads "Apparent" unless the season-corrected p is below 0.05. The multi-site test is in the NEON Cross-Product Response Atlas. |
| Monthly driver scan | Both series deseasonalised, lags of 0 to 12 months scanned, the strongest correlation kept; a permutation null asks whether that best match beats chance. | Correlation, not cause. Drivers co-vary and many lags are scanned, so read it as a lead to investigate. |
| Ordination | Each site × year community placed by Bray-Curtis dissimilarity (PCoA), across all bundled sites. | Similar communities sit close together; points from the same site or biome cluster. |
| Indicator value (IndVal) | Dufrêne-Legendre IndVal (0 to 100) = 100 × specificity × fidelity. Specificity is the share of the species' abundance at that site; fidelity is the share of that site's samples (plot × year) where it turns up. | High on both marks a signature species of that place. Computed across all bundled sites. |
| Site comparison | Observed totals per site. | Sites differ in habitat, years sampled and trapping effort, so these counts are not a ranking. |
| Data-quality flags | High: the most abundant named species is an introduced European carabid. Warn: 25% or more of individuals not named to species; one species is 60% or more of the named catch; catch with no trap-night effort. Info: names not resolved to one species; 5 or more species seen just once. | Flags to verify, not errors. Flagged rows are kept, never deleted. |

Design reference: Hoekman et al. 2017, *Ecosphere* 8(4):e01744 (the NEON ground-beetle sampling design).
Introduced species follow Bousquet 2012 and Lindroth 1961-69.

## Data

- **Product:** NEON [DP1.10022.001, Ground beetles sampled from pitfall traps](https://data.neonscience.org/data-products/DP1.10022.001).
- **Release pin:** RELEASE-2026, released data only (`include.provisional = FALSE`), 47 sites, data through
  2023-12-20. Newer provisional records stay out until a release includes them; moving to a newer
  release is a reviewed change to `GBT_RELEASE`. `data/release.rds` records the tag, DOI, citation and
  data-through date, and the app shows them on the landing page, in About, in the export README and in
  the PDF report.
- **Bundles:** one `data/sites/<SITE>.rds` per site, monthly climate overlays in `data/env/`, and the
  cross-site index, ordination and indicators precomputed to `data/precomputed.rds`, so the app starts
  without a network call. The bundles were last rebuilt on 2026-10-26; the scheduled pull on 2026-11-07
  found no change.
- **Cite NEON:** NEON (National Ecological Observatory Network). Ground beetles sampled from pitfall traps
  (DP1.10022.001), RELEASE-2026. <https://doi.org/10.48443/q9ne-6b77>. NEON data are licensed
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Run it locally

Tested with R 4.5.2 on macOS. From a terminal:

```bash
git clone https://github.com/tgilbert14/NEON-Ground-Beetle-Tracker.git
cd NEON-Ground-Beetle-Tracker
Rscript -e 'install.packages(c("shiny", "bslib", "bsicons", "shinyjs", "shinycssloaders", "plotly", "dplyr", "tidyr", "tibble", "RColorBrewer", "leaflet", "DT", "htmltools", "htmlwidgets", "ggplot2"), repos = "https://cloud.r-project.org")'
Rscript -e 'shiny::runApp(port = 7417)'
```

Then open <http://127.0.0.1:7417>. The app runs from the committed bundles. `neonUtilities` (4.0.1 or
newer) is needed only to rebuild the bundles with `scripts/refresh_data.R`, which also needs a NEON API
token in `NEON_TOKEN`; `.env.example` lists every setting the project reads.

## How it refreshes and deploys

- **Refresh.** `.github/workflows/refresh-data.yml` runs every Saturday at 06:17 Arizona time and goes
  ahead only in the first week of the month. It checks the NEON token against a data endpoint, pulls the
  pinned release into an empty staging folder, rebuilds the precomputed files and the manifest, and runs
  the tests and `scripts/verify_bundle.R`. The fetch and build jobs are read-only.
- **Review branch.** Only the last job can write. It pushes the validated candidate to
  `automation/ground-beetle-data-refresh`, never to `main`, and opens or updates one issue, "Data refresh
  ready for review: ground-beetle". It warns when it replaces a candidate that was still waiting. A
  separate job opens an issue when NEON publishes a release newer than the pin.
- **Deploy.** Posit Connect Cloud serves `main`. A person reviews and merges the refresh (or any other)
  pull request, and that merge is the deploy. `.github/workflows/live.yml` then waits until the
  live app serves the merged build and closes the refresh issue.
- **Checks on every pull request.** One workflow, `check` (`.github/workflows/check.yml`), has to pass.
  It lints the workflows and scripts, parses every R file, runs the shell, cover and message-handler
  checks and the helper and server tests, rebuilds the derived indexes in a scratch copy and compares
  their content with what is committed, runs `scripts/verify_bundle.R`, starts the app and loads its
  first page, and checks `manifest.json` (file checksums, then package versions and sources). Run the
  same steps locally with `bash ci/local.sh`; after changing a published file, `node ci/manifest.mjs fix`
  updates its checksum. [`ci/README.md`](ci/README.md) explains each step.

## Repo layout

```
global.R            packages, theme, data loaders, site index, release identity, optional live fetch
ui.R                page layout: top bar, cover poster, picker map and panel, the seven tabs
server.R            data flow, charts, tables, QC review and downloads
R/                  metrics and QC flags (helpers.R), picker map, PDF report, seasonal read, site metadata
www/                styles.css, pincards.js (pinned cards and chart downloads), poster art, vendored JS
data/               per-site bundles (sites/), climate overlays (env/), precomputed and release files
data-sample/        small demo CSVs used only when a bundle is missing (not real NEON data)
scripts/            refresh, precompute, manifest writer, bundle verifier, tests, smoke and shell checks
docs/               the GitHub Pages cover (index.html), science contract, build log and project status
assets/             README screenshots (not deployed)
manifest.json       Posit Connect Cloud manifest (neonUtilities left out, terra pinned to 1.8-50)
.github/workflows/  check.yml, live.yml, refresh-data.yml
ci/                 what the check and live workflows run (see ci/README.md)
AGENTS.md           working rules for coding agents in this repo
.env.example        every setting the project reads, with no values
```

## The rest of the suite

Ten NEON explorers from Desert Data Labs, each built on a different NEON dataset. The hub is the
[NEON Cross-Product Response Atlas](https://tgilbert14.github.io/NEON-Driver-Cascade/).

| App | NEON product |
| --- | --- |
| [Small Mammal Tracker](https://tgilbert14.github.io/NEON-Small-Mammal-Tracker-App/) | DP1.10072.001 |
| [Plant Diversity Explorer](https://tgilbert14.github.io/NEON-Plant-Diversity/) | DP1.10058.001 |
| [Breeding Bird Explorer](https://tgilbert14.github.io/NEON-Breeding-Birds/) | DP1.10003.001 |
| [Plant Phenology Explorer](https://tgilbert14.github.io/NEON-Plant-Phenology-Explorer/) | DP1.10055.001 |
| [Vegetation Structure Explorer](https://tgilbert14.github.io/NEON-Vegetation-Structure-Explorer/) | DP1.10098.001 |
| Ground Beetle Tracker (this app) | DP1.10022.001 |
| [Water Chemistry Analyte Viewer](https://tgilbert14.github.io/NEON-WaterChemistry-Analyte-Viewer-App/) | DP1.20093.001 |
| [Mosquito Pulse](https://tgilbert14.github.io/NEON-Mosquito-Pulse/) | DP1.10043.001 |
| [My Little Inverts](https://tgilbert14.github.io/NEON-My-Little-Inverts/) | DP1.20120.001 |
| [NEON Cross-Product Response Atlas](https://tgilbert14.github.io/NEON-Driver-Cascade/) | cross-product |

Built by Desert Data Labs, Tucson, AZ (desertdatalabs@gmail.com). An independent educational tool, not
affiliated with or endorsed by NEON, Battelle or the NSF.

## License

The code in this repository is released under the [MIT License](LICENSE): use it, change it and share it, and keep the copyright and license notice with any copy. Copyright (c) 2026 Desert Data Labs LLC.

The NEON data shown here is not covered by that license. It belongs to the National Ecological Observatory Network and is used under [NEON's data policy](https://www.neonscience.org/data-samples/data-policies-citation), which asks that you cite the data product and release you use.
