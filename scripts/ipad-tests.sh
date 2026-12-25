#!/usr/bin/env bash
# Runs the iPad app's UI tests in a simulator, and says which failed: xcodebuild's own quiet output does not.
# A test that fails is tried once more, because simulators on busy machines drop taps. Both tries are reported.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
results="${RESULTS:-.build/ipad-tests.xcresult}"
rm -rf "$results"
# The newest iPadOS there is a simulator for, unless DEVICE names another.
device="${DEVICE:-$(xcrun simctl list devices available --json | jq -r '
  [.devices | to_entries[] | select(.key | contains("iOS-"))
    | (.key | split("iOS-")[1] | split("-") | map(tonumber)) as $version
    | .value[] | select(.name == "iPad (A16)") | {$version, udid}] | max_by(.version) | .udid // empty')}"
[ -n "$device" ] || { echo 'There is no iPad (A16) simulator.' >&2; exit 1; }
scripts/allow-paste.sh "$device"
status=0
xcodebuild test -project App/AnyColour.xcodeproj -scheme AnyColour \
  -destination "platform=iOS Simulator,id=$device" -resultBundlePath "$results" \
  -retry-tests-on-failure -test-iterations 2 -quiet "$@" || status=$?
xcrun xcresulttool get test-results summary --path "$results" | jq -r '
  "\(.passedTests) passed, \(.failedTests) failed, \(.skippedTests) skipped",
  (.testFailures[]? | "FAILED \(.testName): \(.failureText)")'
exit "$status"
