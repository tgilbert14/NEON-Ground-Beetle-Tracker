#!/usr/bin/env bash
# This app's own tests. check.yml runs this after the packages are installed;
# run it yourself with `bash ci/test.sh` before you push.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# The browser and the server must agree on message names, the cover page must
# keep its agreed content, and the shell keeps the audited picker and boot fixes.
node scripts/check_custom_message_handlers.mjs
node scripts/check_cover.mjs
node scripts/check_shell_contracts.mjs

# The numbers: helper maths, and the server's deep-link restore.
Rscript --vanilla scripts/test_helpers.R
# The sort record of each collected trap sample: its statuses and joins, and
# that no number reads it.
Rscript --vanilla scripts/test_sort_status.R
# The shared climate method: settings, seasons, the stated driver table.
Rscript --vanilla scripts/test_climate.R
# The climate card's shared files are the release, load, and are published.
Rscript --vanilla -e 'source("R/climate.R"); climate_ci_check("data", "terrestrial", "beetle_activity")'
Rscript --vanilla scripts/test_server_restore.R
# A site downloaded live is cleaned as a bundled one is (a stand-in loader, offline).
Rscript --vanilla scripts/test_live_load.R
# The site load runs before the plots that read input$site beside the values it
# sets, so Shiny's browser never gets a flush it refuses.
Rscript --vanilla scripts/test_setter_priority.R

# The committed precompute and search indexes must be what the committed site
# bundles produce.
Rscript --vanilla scripts/check_index_drift.R

# The Atlas feed (contract neon-annual-signals-v1): rebuilt from the committed
# bundles into a temporary file, it must match the committed one by content
# (value and effort within 1e-6, everything else identical). On a mismatch the
# check names scripts/build_annual_signals.R as the fix.
feed_tmp=$(mktemp "${TMPDIR:-/tmp}/annual-signals.XXXXXX")
trap 'rm -f "$feed_tmp"' EXIT
GBT_ANNUAL_SIGNALS_OUT="$feed_tmp" Rscript --vanilla scripts/build_annual_signals.R
Rscript --vanilla scripts/check_annual_signals.R "$feed_tmp" data/annual_signals.rds
# The feed builder on a made-up site: a year with no ground beetle record in any
# trap has no rate, and a year with one beetle in one plot-bout keeps its rate.
Rscript --vanilla scripts/test_annual_signals.R

# Every site bundle, index and the manifest's package provenance has the shape
# the app expects.
Rscript --vanilla scripts/verify_bundle.R

# ci/live.sh waits for the build digest from scripts/build_digest.sh, so it must
# equal the DDL_BUILD the app computes in global.R.
shell_digest=$(bash scripts/build_digest.sh)
# shellcheck disable=SC2016 # R code, not shell expansions
r_digest=$(Rscript --vanilla -e 'suppressMessages(source("global.R")); cat(DDL_BUILD)')
echo "build_digest.sh=${shell_digest} DDL_BUILD=${r_digest}"
if [[ -z "$shell_digest" || "$shell_digest" != "$r_digest" ]]; then
  echo "::error title=Build digest mismatch::scripts/build_digest.sh printed '${shell_digest}' but global.R DDL_BUILD is '${r_digest}'."
  exit 1
fi
