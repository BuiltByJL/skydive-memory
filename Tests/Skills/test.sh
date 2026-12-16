#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'if [[ -d "$tmp" ]]; then /usr/bin/find "$tmp" -depth -delete; fi' EXIT
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -O Sources/Skill*.swift Sources/ApprovedRoutine.swift Sources/Engine.swift Sources/Routes.swift Tests/Skills/main.swift -o "$tmp/test"
"$tmp/test" "$tmp/data"
