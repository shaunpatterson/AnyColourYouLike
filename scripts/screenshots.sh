#!/usr/bin/env bash
# Puts pictures the iPad UI tests kept into docs/images, for the README: screenshots.sh RESULTS NAME[=FILE]...
# NAME is what the test gave to keep("NAME"); the picture is docs/images/FILE.png, or NAME.png.
# RESULTS is the .xcresult of a run, such as the one `make e2e-ipad` leaves in .build/ipad-tests.xcresult.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[ $# -ge 2 ] || { echo 'usage: screenshots.sh RESULTS NAME[=FILE]...' >&2; exit 2; }
results="$1"
shift
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun xcresulttool export attachments --path "$results" --output-path "$work" > /dev/null
for spec in "$@"; do
  name="${spec%%=*}"
  file="${spec#*=}"
  # The last one, as a test that was tried again keeps a picture of each try.
  exported="$(jq -r --arg name "$name" '[.[].attachments[] | select(.suggestedHumanReadableName | startswith($name + "_"))
    | .exportedFileName] | last // empty' "$work/manifest.json")"
  [ -n "$exported" ] || { echo "No picture was kept as $name." >&2; exit 1; }
  # The simulator keeps its pictures on their side. Wide enough to read on a README, small enough to keep light.
  sips -r 270 -s format png -Z 1600 "$work/$exported" --out "docs/images/$file.png" > /dev/null
  echo "docs/images/$file.png"
done
