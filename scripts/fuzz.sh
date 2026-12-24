#!/usr/bin/env bash
# Looks for input that breaks the app. See the Makefile for MINUTES, JOBS, TARGET and SEED.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
swift build -c release --product anycolour-fuzz
fuzz=.build/release/anycolour-fuzz
. scripts/identity.sh
if [[ -n "${TARGET:-}" && -n "${SEED:-}" ]]; then
  exec "$fuzz" replay "$TARGET" "$SEED"
fi
exec "$fuzz" --minutes "${MINUTES:-10}" --jobs "${JOBS:-4}" --seed "${SEED:-1}" ${TARGET:+"$TARGET"}
