#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -O Sources/ContextStore.swift Sources/ContextGuard.swift Tests/Context/NeonChecks.swift Tests/Context/main.swift -o "$tmp/test"
"$tmp/test" "$tmp"
