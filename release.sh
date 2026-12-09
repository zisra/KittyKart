#!/bin/bash
# Builds the game and packs it for download, in dist/. GitHub runs this for each release: ./release.sh 2.1
set -euo pipefail
cd "$(dirname "$0")"
APP="Kitty Kart.app"; FILE="KittyKart"; STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
VERSION="${1:?Which version? For example: ./release.sh 2.1}" ./build.sh
codesign --verify --strict "$APP"
# The build draws the menu pictures on the graphics chip. A machine without a working one could leave them empty
for f in world-{0..4}.jpg racer-{0..5}.png kart-{0..6}.png; do [ "$(stat -f %z "$APP/Contents/Resources/$f")" -gt 8000 ] || { echo "$f looks empty"; exit 1; }; done
rm -rf dist; mkdir dist
ditto -c -k --keepParent "$APP" "dist/$FILE.zip"
# The disk image opens on a styled window: the app on the left, Applications on the right, an arrow between. The window is 28 points taller than the 660x400 picture to make room for its title bar.
# create-dmg (a shell script) lays it out by scripting Finder. It's fetched at a fixed release, so this needs no Python or Node.
TOOL="$STAGE/create-dmg"; git -c advice.detachedHead=false clone -q --depth 1 --branch v1.3.0 https://github.com/create-dmg/create-dmg.git "$TOOL"
[ "$(git -C "$TOOL" rev-parse HEAD)" = a2b71d0fda6d0df2a86dc7f67082d4d73e84c59f ] || { echo "create-dmg v1.3.0 isn't the copy this was tested with"; exit 1; }
"$APP/Contents/MacOS/KittyKart" --dmg "$STAGE/art"   # the background, drawn by the game at 1x and 2x
tiffutil -cathidpicheck "$STAGE/art/background.png" "$STAGE/art/background@2x.png" -out "$STAGE/art/background.tiff"
mkdir "$STAGE/disk"; ditto "$APP" "$STAGE/disk/$APP"
pack() { rm -f "dist/$FILE.dmg"; "$TOOL/create-dmg" --volname "Kitty Kart" --volicon "$APP/Contents/Resources/KittyKart.icns" --background "$STAGE/art/background.tiff" \
    --window-pos 200 120 --window-size 660 428 --icon-size 128 --text-size 13 --icon "$APP" 165 205 --hide-extension "$APP" --app-drop-link 495 205 --hdiutil-quiet "dist/$FILE.dmg" "$STAGE/disk"; }
# If Finder times out, create-dmg only warns and still makes a plain disk image. Look inside to be sure the layout is there
laidOut() { local m bad=0; m="$(mktemp -d)"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$m" "dist/$FILE.dmg" || return 1
    [ -f "$m/.background/background.tiff" ] && [ -L "$m/Applications" ] && grep -q icvp "$m/.DS_Store" 2>/dev/null || bad=1; hdiutil detach -quiet "$m"; rmdir "$m"; return $bad; }
{ pack && laidOut; } || { echo "Finder didn't lay out the window. Trying once more"; pack && laidOut; } || { echo "The disk image came out without its window layout"; exit 1; }
ls -lh dist
