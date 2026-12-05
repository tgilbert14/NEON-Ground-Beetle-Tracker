#!/usr/bin/env bash
# After a push to the watched branch, wait until Connect serves this commit.
# The app prints a digest of its own files in its ddl-app-ready meta tag;
# scripts/build_digest.sh computes the same digest from this checkout, and
# scripts/post_deploy_smoke.sh polls until the live page carries it, so a pass
# means this commit is what is live.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
digest=$(bash scripts/build_digest.sh)
if ! [[ "$digest" =~ ^[0-9a-f]{12}$ ]]; then
  echo "::error title=No build digest::scripts/build_digest.sh printed '$digest', not 12 hex characters."
  exit 1
fi
export SMOKE_APP_MARKER="ground-beetle-tracker-v1 build=${digest}"
echo "Expected live build: ${digest} (commit ${GITHUB_SHA:-$(git rev-parse HEAD)})" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
# About 10 minutes in all: 45 s, then 12 attempts backing off 15, 30, 45, then
# 60 s, which covers a Connect Cloud republish of this commit.
export SMOKE_MAX_ATTEMPTS="${SMOKE_MAX_ATTEMPTS:-12}"
export SMOKE_SLEEP_BASE="${SMOKE_SLEEP_BASE:-15}"
export SMOKE_SLEEP_CAP="${SMOKE_SLEEP_CAP:-60}"
sleep "${LIVE_FIRST_WAIT:-45}"
bash scripts/post_deploy_smoke.sh \
  "Connect Cloud app=$CONNECT_URL" \
  "GitHub Pages landing=$COVER_URL"
