#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -D UI_TEST Sources/*.swift tools/demo.swift -o "$tmp/ui"
for style in dark light; do
 mkdir -p "build/$style"
 if [[ "$style" = light ]]; then export BRAIN_LIGHT=1; else export BRAIN_LIGHT=0; fi
 "$tmp/ui" "$tmp/$style"
 cp "$tmp/$style/"*.png "build/$style/"
done
