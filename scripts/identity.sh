#!/usr/bin/env bash
# Sourced by whatever runs our tests and tools from the command line, once they are built.
#
# PencilKit keeps a little state in the preferences of the app it is in, which it finds by the app's identifier. A
# program without one, as every bare executable is, has now and then been stopped there by a trap in CoreFoundation
# ("CFEqual() called with NULL first argument", macOS 26.4). So they borrow the identity of an app that does nothing.
identity="${TMPDIR:-/tmp}/AnyColourTools.app"
mkdir -p "$identity/Contents/MacOS"
cat > "$identity/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>io.github.shaunpatterson.anycolour.tools</string></dict></plist>
PLIST
touch "$identity/Contents/MacOS/tools"
export CFProcessPath="$identity/Contents/MacOS/tools"
