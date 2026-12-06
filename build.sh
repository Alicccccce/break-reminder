#!/bin/sh
set -eu
cd "$(dirname "$0")"

stage=$(mktemp -d "${TMPDIR:-/tmp}/break-reminder.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="休息提醒.app"

swiftc -swift-version 5 -target "$(uname -m)-apple-macosx11.0" -O \
    -module-cache-path "$stage/module-cache" \
    -framework AppKit -framework QuartzCore Cycle.swift Theme.swift main.swift -o "$stage/BreakReminder"

mkdir -p "$app/Contents/MacOS"
install -m 644 Info.plist "$app/Contents/Info.plist"
install -m 755 "$stage/BreakReminder" "$app/Contents/MacOS/BreakReminder"
/usr/bin/codesign --force --sign - "$app"
printf '已建立 %s\n' "$app"
