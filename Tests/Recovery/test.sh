#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc Sources/Routes.swift Sources/Engine.swift Sources/Recovery.swift Tests/Recovery/main.swift -o "$tmp/check"
"$tmp/check" "$tmp"
