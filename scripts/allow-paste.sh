#!/usr/bin/env bash
# Lets the app paste in one simulator without being asked about it: allow-paste.sh UDID
# The iPadOS 27.3 simulator cannot show "Allow Paste" (its pasteboard service lacks the entitlement for it) and refuses instead,
# and `simctl privacy` has no service for the pasteboard.
set -euo pipefail
store="$HOME/Library/Developer/CoreSimulator/Devices/$1/data/Library/TCC/TCC.db"
xcrun simctl bootstatus "$1" -b > /dev/null
sqlite3 "$store" "insert or replace into access
  (service, client, client_type, auth_value, auth_reason, auth_version, flags)
  values ('kTCCServicePasteboard', 'io.github.shaunpatterson.anycolour', 0, 2, 3, 4, 0)"
