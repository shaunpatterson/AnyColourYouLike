#!/usr/bin/env bash
# Runs the iPad app's UI tests in a simulator, and says which failed: xcodebuild's own quiet output does not.
# A test that fails is tried once more, because simulators on busy machines drop taps. Both tries are reported.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
results="${RESULTS:-.build/ipad-tests.xcresult}"
rm -rf "$results"
status=0
xcodebuild test -project App/AnyColour.xcodeproj -scheme AnyColour \
  -destination 'platform=iOS Simulator,name=iPad (A16)' -resultBundlePath "$results" \
  -retry-tests-on-failure -test-iterations 2 -quiet "$@" || status=$?
xcrun xcresulttool get test-results summary --path "$results" | jq -r '
  "\(.passedTests) passed, \(.failedTests) failed, \(.skippedTests) skipped",
  (.testFailures[]? | "FAILED \(.testName): \(.failureText)")'
exit "$status"
