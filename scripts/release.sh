#!/usr/bin/env bash
# Builds what people download: the iPad app, unsigned, for AltStore, SideStore or signing yourself; and the Mac app.
# Usage: scripts/release.sh 0.2   (writes to .build/release)
set -euo pipefail
version="${1:?which version? for example 0.2}"
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || { echo "not a version number: $version" >&2; exit 2; }
cd "$(dirname "${BASH_SOURCE[0]}")/.."
name="Any Colour You Like"
derived=.build/release-build
out=.build/release
rm -rf "$out"
mkdir -p "$out/Payload"
# Every build of a version needs a higher number than the last; the number of commits always is.
number="$(git rev-list --count HEAD)"
xcodegen generate --quiet --spec App/project.yml

build() {
  xcodebuild build -project App/AnyColour.xcodeproj -configuration Release -derivedDataPath "$derived" -quiet \
    MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$number" "$@"
}

build -scheme AnyColour -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
cp -R "$derived/Build/Products/Release-iphoneos/$name.app" "$out/Payload/"
(cd "$out" && zip -qry "Any-Colour-You-Like-$version-iPad.ipa" Payload && rm -rf Payload)

build -scheme AnyColourDesktop -destination 'generic/platform=macOS'
codesign --verify --deep --strict "$derived/Build/Products/Release/$name.app"
ditto -c -k --keepParent "$derived/Build/Products/Release/$name.app" "$out/Any-Colour-You-Like-$version-Mac.zip"

(cd "$out" && shasum -a 256 ./*.ipa ./*.zip | tee SHA256SUMS)
