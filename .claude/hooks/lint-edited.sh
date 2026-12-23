#!/usr/bin/env bash
# Agent edit hook: lint the Swift file just written and hand any findings back to the agent (exit 2).
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 0
file="$(jq -r '.tool_input.file_path // empty')"
[[ "$file" == *.swift && -f "$file" ]] || exit 0
findings="$(
  swift format lint --strict "$file" 2>&1
  command -v swiftlint >/dev/null && scripts/swiftlint.sh lint --strict --quiet "$file" 2>&1
  scripts/opengrep.sh scan "$file" 2>&1 | grep -A4 '❯'
)"
[ -z "$findings" ] && exit 0
printf '%s\n' "$findings" >&2
exit 2
