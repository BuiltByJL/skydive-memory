#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Skydive Memory Beta.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.builtbyjl.SkydiveMemory</string>
<key>CFBundleExecutable</key><string>SkydiveMemory</string>
<key>CFBundleName</key><string>Skydive Memory Beta</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -O Sources/main.swift -o "$app/Contents/MacOS/SkydiveMemory"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto --noextattr "$app" "build/Skydive Memory Beta.app"
codesign --verify "build/Skydive Memory Beta.app"
echo "Built build/Skydive Memory Beta.app"
