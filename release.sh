#!/bin/bash
# Builds the game and packs it for download, in dist/. GitHub runs this for each release: ./release.sh 2.1
set -euo pipefail
cd "$(dirname "$0")"
APP="Kitty Cart.app"; FILE="Kitty-Cart"; STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
VERSION="${1:?Which version? For example: ./release.sh 2.1}" ./build.sh
codesign --verify --strict "$APP"
# The build draws the menu pictures on the graphics chip. A machine without a working one could leave them empty
for f in world-{0..4}.jpg racer-{0..5}.png kart-{0..6}.png; do [ "$(stat -f %z "$APP/Contents/Resources/$f")" -gt 8000 ] || { echo "$f looks empty"; exit 1; }; done
rm -rf dist; mkdir dist
ditto -c -k --keepParent "$APP" "dist/$FILE.zip"
ditto "$APP" "$STAGE/$APP"; ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Kitty Cart" -srcfolder "$STAGE" -format UDZO -ov "dist/$FILE.dmg"
ls -lh dist
