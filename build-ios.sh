#!/bin/bash
# Builds Kitty Kart for an iPhone or iPad simulator from the same Sources as the Mac game, then installs and opens it there.
# Needs Xcode 26 or later. ./build-ios.sh "iPad Air 11-inch (M4)" picks the simulator; the default is a booted one, or an iPhone 17.
# Extra words go to the game: ./build-ios.sh "iPhone 17" --selftest. To play on your own iPhone, open KittyKart.xcodeproj,
# choose your team under Signing & Capabilities, and press Run.
set -euo pipefail
cd "$(dirname "$0")"
NAME="${1:-}"; shift || true
if [ -z "$NAME" ]; then ID=$(xcrun simctl list devices booted | grep -oE '\(([0-9A-F-]{36})\)' | head -1 | tr -d '()'); [ -n "$ID" ] || NAME="iPhone 17"; fi
[ -n "${ID:-}" ] || ID=$(xcrun simctl list devices available | grep -F "    $NAME (" | head -1 | grep -oE '[0-9A-F-]{36}')
[ -n "$ID" ] || { echo "No simulator called \"$NAME\". Try one of these:"; xcrun simctl list devices available | grep -E "iPhone|iPad"; exit 1; }
xcrun simctl boot "$ID" 2>/dev/null || true
xcodebuild -project KittyKart.xcodeproj -scheme KittyKart -configuration Release -destination "platform=iOS Simulator,id=$ID" -derivedDataPath build/ios build -quiet
APP="build/ios/Build/Products/Release-iphonesimulator/Kitty Kart.app"
xcrun simctl install "$ID" "$APP"
xcrun simctl launch ${CONSOLE:+--console-pty} --terminate-running-process "$ID" local.kittykart.game "$@"
echo "Built and opened $APP"
