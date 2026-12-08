#!/bin/bash
# Builds "Kitten Kart.app" next to this script. Needs Xcode 26 or later.
set -euo pipefail
cd "$(dirname "$0")"
APP="Kitten Kart.app"; TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT; NEW="$TMP/$APP"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx26.0" $(find Sources -name '*.swift') -o "$NEW/Contents/MacOS/KittenKart"
"$NEW/Contents/MacOS/KittenKart" --assets "$NEW/Contents/Resources"
mv "$NEW/Contents/Resources/icon.png" "$TMP/icon.png"; mkdir "$TMP/K.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon.png" --out "$TMP/K.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/K.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$TMP/K.iconset" -o "$NEW/Contents/Resources/KittenKart.icns"
cat > "$NEW/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Kitten Kart</string>
<key>CFBundleIdentifier</key><string>local.kittenkart.game</string>
<key>CFBundleExecutable</key><string>KittenKart</string>
<key>CFBundleIconFile</key><string>KittenKart</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.racing-games</string>
<key>LSSupportsGameMode</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$NEW" 2>/dev/null
rm -rf "$APP"; mv "$NEW" "$APP"   # only replaced once everything has worked
echo "Built $APP"
