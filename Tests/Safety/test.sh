#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -warnings-as-errors Sources/SafetyLayout.swift Sources/SafetyTools.swift Tests/Safety/SafetySmoke.swift -o "$tmp/SafetySmoke"
"$tmp/SafetySmoke"
