#!/usr/bin/env bash
# The one way tests are run: by `make`, the git hooks and CI.
set -euo pipefail
exec swift test "$@"
