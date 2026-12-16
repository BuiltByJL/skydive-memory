#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Skydive Brain.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.builtbyjl.SkydiveBrain</string>
<key>CFBundleExecutable</key><string>SkydiveBrain</string>
<key>CFBundleName</key><string>Skydive Brain</string>
<key>CFBundleIconFile</key><string>Brain.icns</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleShortVersionString</key><string>0.5.0</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
mkdir -p "$app/Contents/Resources" "$tmp/Brain.iconset"
xcrun swift Icon.swift "$tmp/Brain.iconset"
iconutil --convert icns "$tmp/Brain.iconset" -o "$app/Contents/Resources/Brain.icns"
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -O Sources/*.swift -o "$app/Contents/MacOS/SkydiveBrain"
if [[ -n "${BRAIN_SIGN_IDENTITY:-}" ]]; then
  codesign --force --timestamp --options runtime --sign "$BRAIN_SIGN_IDENTITY" "$app"
  codesign --verify --strict -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
else
  codesign --force --sign - "$app"
  echo 'Local ad hoc build. A Developer ID is required for notarization.'
fi
codesign --verify --strict "$app"
ditto --noextattr "$app" "build/Skydive Brain.app"
codesign --verify "build/Skydive Brain.app"
echo "Built build/Skydive Brain.app"
