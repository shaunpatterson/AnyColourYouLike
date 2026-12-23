#!/usr/bin/env bash
# `swift test` that also works with only the Command Line Tools, which keep Swift Testing off the search path.
set -euo pipefail
developer="$(xcode-select -p)"
if [[ "$developer" == *CommandLineTools* ]]; then
  frameworks="$developer/Library/Developer/Frameworks"
  set -- -Xswiftc -F -Xswiftc "$frameworks" \
    -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
    -Xlinker -F -Xlinker "$frameworks" -Xlinker -rpath -Xlinker "$frameworks" \
    -Xlinker -rpath -Xlinker "$developer/Library/Developer/usr/lib" "$@"
fi
exec swift test "$@"
