#!/usr/bin/env bash
# SwiftLint needs SourceKit from a full Xcode toolchain; the Command Line Tools copy does not load.
set -euo pipefail
xcode=/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain
if [[ "$(xcode-select -p)" == *CommandLineTools* && -d "$xcode" ]]; then export TOOLCHAIN_DIR="$xcode"; fi
exec swiftlint "$@"
