#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc Sources/{Routes,Engine,ApprovedRoutine}.swift Tests/Approved/main.swift -o "$tmp/test"
"$tmp/test"
