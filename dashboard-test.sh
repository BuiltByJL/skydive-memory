#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -D UI_TEST Sources/*.swift Tests/UI/Check.swift -o "$tmp/check"
"$tmp/check" "$tmp/brain"
if [ -n "${1:-}" ]; then mkdir -p "$1"; cp "$tmp/brain/"*.png "$1/"; fi
