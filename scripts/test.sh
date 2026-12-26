#!/bin/bash
# Runs the app tests and the engine tests at the same time, then the engine's timing tests alone,
# because a busy CPU makes them fail.
# The skipped engine tests need fixture files from other parts of the upstream repository.
set -uo pipefail
cd "$(dirname "$0")/.."
ENGINE=(swift test -c release -Xswiftc -enable-testing --package-path Vendor/TelexCore)
TIMING='PerfTests|BenchmarkTests'

swift test & app=$!
"${ENGINE[@]}" --parallel --skip "$TIMING" \
  --skip testCommittedTextUnchangedAcrossCorpora \
  --skip testParityFixtureMatchesEngine \
  --skip testEvalPrecisionRecall & engine=$!
wait $app; a=$?
wait $engine; e=$?
"${ENGINE[@]}" --skip-build --filter "$TIMING"; t=$?

echo "app: $a, engine: $e, timing: $t (0 = passed)"
[ $((a + e + t)) -eq 0 ]
