#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat Sources/main.swift Tests/*.swift > "$tmp/main.swift"
xcrun swiftc -D TEST "$tmp/main.swift" -o "$tmp/tests"
"$tmp/tests"
mkdir -p "$tmp/project"
note=$(HOME="$tmp" /bin/zsh -f skydive-memory/scripts/note.zsh create "$tmp/project")
printf 'Fixture' > "$(dirname "$note")/Learned workflows.txt"
report=$(HOME="$tmp" /bin/zsh -f skydive-memory/scripts/note.zsh report "$tmp/project")
test "$(cat "$report")" = Fixture
echo 'PASS · optional skill locates project report'
