#!/usr/bin/env bash
# The one way tests are run: by `make`, the git hooks and CI.
set -euo pipefail

# A test that is stopped halfway cannot tidy up, and thousands of small boards add up. An hour old, because other
# runs may be going on. Only names that tests and the app make: a word of ours and a UUID.
uuid='[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}'
/usr/bin/find -E "$(getconf DARWIN_USER_TEMP_DIR)" -maxdepth 1 -mmin +60 \
  -regex ".*/((bench|e2e|fuzz|gym|live|net|poster|send|sync|sync-app)-$uuid(\.mov)?|$uuid\.anycolour)" \
  -exec rm -rf {} + 2>/dev/null || true

# First the build, as the compiler does not find its macros under a borrowed identity.
build=(--build-tests)
if [[ " $* " == *" --enable-code-coverage "* ]]; then build+=(--enable-code-coverage); fi
env -u CFProcessPath swift build "${build[@]}"
# shellcheck source=scripts/identity.sh
. "$(dirname "${BASH_SOURCE[0]}")/identity.sh"
exec swift test --skip-build "$@"
