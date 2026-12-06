#!/bin/sh
set -eu
cd "$(dirname "$0")"

stage=$(mktemp -d "${TMPDIR:-/tmp}/break-reminder-tests.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
swiftc -swift-version 5 -module-cache-path "$stage/module-cache" \
    Cycle.swift Theme.swift Tests/main.swift -o "$stage/CycleTests"
"$stage/CycleTests"
