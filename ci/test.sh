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
Rscript --vanilla scripts/test_server_restore.R

# The committed precompute and search indexes must be what the committed site
# bundles produce.
Rscript --vanilla scripts/check_index_drift.R

# The Atlas feed (contract neon-annual-signals-v1): rebuilt from the committed
# bundles into a temporary file, it must be identical() to the committed one.
feed_tmp=$(mktemp "${TMPDIR:-/tmp}/annual-signals.XXXXXX")
trap 'rm -f "$feed_tmp"' EXIT
GBT_ANNUAL_SIGNALS_OUT="$feed_tmp" Rscript --vanilla scripts/build_annual_signals.R
# shellcheck disable=SC2016 # R code, not shell expansions
if ! GBT_FEED_TMP="$feed_tmp" Rscript --vanilla -e 'quit(status = if (identical(readRDS(Sys.getenv("GBT_FEED_TMP")), readRDS("data/annual_signals.rds"))) 0L else 1L)'; then
  echo "::error title=Atlas feed out of date::data/annual_signals.rds is not identical() to a rebuild from the committed bundles. Fix: run Rscript scripts/build_annual_signals.R and commit data/annual_signals.rds."
  exit 1
fi
echo "annual signals: committed data/annual_signals.rds is identical() to a rebuild"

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
