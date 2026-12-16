#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat Sources/Routes.swift Sources/Engine.swift Tests/*.swift > "$tmp/main.swift"
xcrun swiftc "$tmp/main.swift" -o "$tmp/tests"
"$tmp/tests"
dir="$tmp/Library/Application Support/Skydive Brain"
mkdir -p "$dir"
printf '{"expires":%s.25,"next":"Example"}' "$(( $(date +%s)+60 ))" > "$dir/cue.json"
HOME="$tmp" /bin/zsh -f skills/skydive-brain/scripts/cue.zsh | grep -q Example
printf '{"expires":1.25,"next":"Old"}' > "$dir/cue.json"
HOME="$tmp" /bin/zsh -f skills/skydive-brain/scripts/cue.zsh | grep -q 'No current'
echo 'PASS · skill reads a fresh cue and ignores an expired one'
xcrun swiftc Sources/ExportTools.swift Tests/Exports/main.swift -o "$tmp/exports"
"$tmp/exports"
./Tests/Skills/test.sh
./Tests/Safety/test.sh
./dashboard-test.sh
./Tests/Approved/test.sh
./Tests/Recovery/test.sh
./Tests/Context/test.sh
