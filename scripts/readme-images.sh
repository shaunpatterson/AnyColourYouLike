#!/usr/bin/env bash
# The README and docs/images agree: every picture the README shows is there, and every picture there is shown.
# AGENTS.md says a feature comes with a picture; whether it has a line in the README is for a person to see.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
shown="$(grep -o 'docs/images/[A-Za-z0-9_.-]*' README.md | sort -u)"
there="$(find docs/images -type f | sort)"
status=0
for path in $shown; do
  [ -f "$path" ] || { echo "README shows $path, which is not there." >&2; status=1; }
done
for path in $there; do
  grep -qxF "$path" <<< "$shown" || { echo "$path is not shown by the README." >&2; status=1; }
done
exit $status
