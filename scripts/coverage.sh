#!/usr/bin/env bash
# Runs the tests with coverage and fails if any library file is below the floor.
set -euo pipefail
floor="${COVERAGE_FLOOR:-85}"
cd "$(dirname "${BASH_SOURCE[0]}")/.."
scripts/swift-test.sh --enable-code-coverage
report="$(swift test --show-codecov-path)"
jq -r --argjson floor "$floor" '
  .data[0].files[]
  # SwiftUI views are declarative layout, covered end to end, so no line floor applies to them.
  # The Mac canvas and painter route input and draw, so they are held to it.
  | select(.filename | test("/Sources/AnyColour(Core|Canvas)/|/Sources/AnyColourUI/(AppModel|CanvasPainter|CanvasView[+]Mac)"))
  | "\(if .summary.lines.percent < $floor then "FAIL" else "ok  " end) \(.summary.lines.percent | floor)% \(.filename | split("/Sources/")[1])"
' "$report" | tee /dev/stderr | { ! grep -q '^FAIL'; }
