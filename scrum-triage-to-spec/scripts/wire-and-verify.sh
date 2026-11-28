#!/usr/bin/env bash
# Regenerate the suite's generated docs and run the drift checks after adding/renaming a spec.
# A new procedural spec needs a rule in tools/flow-docs/test-behaviour.ts FIRST, or
# docs:coverage:check fails. Module-suite specs classify themselves.
#
# Usage: wire-and-verify.sh <suite-dir>   (defaults to the current dir)
# Adjust the npm script names below to match your suite's doc generators/checks.
set -uo pipefail
SUITE="${1:-.}"
cd "$SUITE" || { echo "FAIL: no such dir $SUITE"; exit 2; }

echo "== regenerating in $(pwd) =="
npm run docs:coverage >/tmp/wv_cov.log 2>&1; echo "docs:coverage        -> exit $?"
npm run docs:flows    >/tmp/wv_flows.log 2>&1; echo "docs:flows           -> exit $?"

echo "== drift checks =="
npm run docs:coverage:check >/tmp/wv_covchk.log 2>&1; COV=$?; echo "docs:coverage:check  -> exit $COV"
npm run docs:flows:check    >/tmp/wv_flowschk.log 2>&1; FLOW=$?; echo "docs:flows:check     -> exit $FLOW"

echo "== files changed =="
git status --porcelain | sed 's/^/  /'

if [ "$COV" -eq 0 ] && [ "$FLOW" -eq 0 ]; then
  echo "RESULT: PASS — safe to commit the regenerated docs + your spec."
else
  echo "RESULT: FAIL — a check is red. Most common cause: a new procedural spec with no rule"
  echo "        in tools/flow-docs/test-behaviour.ts (or a renamed spec left in the docs)."
  echo "        Check: /tmp/wv_covchk.log , /tmp/wv_flowschk.log"
  exit 1
fi
