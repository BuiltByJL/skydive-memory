#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
# Local builds do not contact Apple. Only --notarize submits an artifact.
output="${1:-$PWD/build}"
mode="${2:-}"
if [[ "$output" == -* || $# -gt 2 || ( -n "$mode" && "$mode" != --notarize ) ]]; then
  echo 'Usage: ./package.sh [output-directory [--notarize]]' >&2
  exit 2
fi
if [[ "$mode" == --notarize ]]; then
  : "${BRAIN_SIGN_IDENTITY:?Use your Developer ID Application identity}"
  : "${BRAIN_NOTARY_PROFILE:?Use an existing notarytool keychain profile}"
fi
mkdir -p "$output"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/image"
app="$tmp/image/Skydive Brain.app"
dmg="$tmp/Skydive-Brain.dmg"
ditto --noextattr --norsrc "build/Skydive Brain.app" "$app"
codesign --verify --strict "$app"
if [[ -n "${BRAIN_SIGN_IDENTITY:-}" ]]; then
  codesign --verify --strict -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
fi
ln -s /Applications "$tmp/image/Applications"
hdiutil create -quiet -volname 'Skydive Brain' -srcfolder "$tmp/image" -format UDZO "$dmg"
if [[ -n "${BRAIN_SIGN_IDENTITY:-}" ]]; then
  codesign --timestamp --sign "$BRAIN_SIGN_IDENTITY" "$dmg"
  codesign --verify --strict "$dmg"
fi
if [[ "$mode" == --notarize ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "$BRAIN_NOTARY_PROFILE" --wait
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
else
  echo 'Local image only. Not submitted for notarization.'
fi
hdiutil verify "$dmg" >/dev/null
mv -f "$dmg" "$output/Skydive-Brain.dmg"
echo 'PASS · verified disk image'
