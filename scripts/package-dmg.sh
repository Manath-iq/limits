#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/build.sh
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)
STAGING=$(mktemp -d "${TMPDIR:-/tmp}/limits-dmg.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT
ditto dist/Limits.app "$STAGING/Limits.app"
ln -s /Applications "$STAGING/Applications"
cp Resources/INSTALL.txt "$STAGING/Установка.txt"
DMG="dist/Limits-${VERSION}-universal.dmg"
hdiutil create -volname "Limits" -srcfolder "$STAGING" -ov -format UDZO "$DMG"
hdiutil verify "$DMG"
(cd dist && shasum -a 256 "Limits-${VERSION}-universal.dmg" > SHA256SUMS.txt)
echo "Packaged: $DMG"
