#!/bin/bash
# Builds "Kitty Cart.app" next to this script. Needs Xcode 26 or later. VERSION=2.1 ./build.sh sets the version shown in About.
set -euo pipefail
cd "$(dirname "$0")"
APP="Kitty Cart.app"; TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT; NEW="$TMP/$APP"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx26.0" $(find Sources -name '*.swift') -o "$NEW/Contents/MacOS/KittenKart"
"$NEW/Contents/MacOS/KittenKart" --assets "$NEW/Contents/Resources"
# The icon is an Icon Composer document, so macOS can draw its light, dark, clear and tinted versions
xcrun actool Icon/KittenKart.icon --compile "$NEW/Contents/Resources" --app-icon KittenKart --platform macosx --minimum-deployment-target 26.0 --output-partial-info-plist "$TMP/icon.plist" --errors >"$TMP/icon.log" || { cat "$TMP/icon.log"; exit 1; }
[ -f "$NEW/Contents/Resources/Assets.car" ] && [ -f "$NEW/Contents/Resources/KittenKart.icns" ] || { echo "The icon didn't compile:"; cat "$TMP/icon.log"; exit 1; }
cat > "$NEW/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Kitty Cart</string>
<key>CFBundleIdentifier</key><string>local.kittenkart.game</string>
<key>CFBundleExecutable</key><string>KittenKart</string>
<key>CFBundleIconFile</key><string>KittenKart</string>
<key>CFBundleIconName</key><string>KittenKart</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.racing-games</string>
<key>LSSupportsGameMode</key><true/>
<key>GCSupportsControllerUserInteraction</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
[ -z "${VERSION:-}" ] || plutil -replace CFBundleShortVersionString -string "$VERSION" "$NEW/Contents/Info.plist"
codesign --force --sign - "$NEW" 2>/dev/null
rm -rf "$APP"; mv "$NEW" "$APP"   # only replaced once everything has worked
echo "Built $APP"
