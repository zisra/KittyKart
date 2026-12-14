#!/bin/bash
# Makes the game's pictures (racers, karts, coins and worlds, in every look) for the iOS app, by running the Mac build of the same code
# with --assets, as build.sh does for the Mac. Kept in .build/ until the code that draws them changes, so most builds just copy them.
# Usage: iOS/assets.sh <folder to copy them into>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; OUT="${1:?a folder to put the pictures in}"; CACHE="$ROOT/.build/ios-assets"
cd "$ROOT"
HASH=$( { find Sources/Engine Sources/Play -name '*.swift' -print0 | sort -z | xargs -0 shasum; shasum Sources/DevTools.swift; } | shasum | cut -c1-16)
if [ ! -f "$CACHE/$HASH/done" ]; then
    echo "Making the pictures with the Mac build (about a minute)…"
    rm -rf "$CACHE"; mkdir -p "$CACHE/$HASH/pictures"
    # Xcode's iOS settings would point the compiler at the wrong SDK, so it runs with a clean environment.
    env -i PATH=/usr/bin:/bin HOME="$HOME" ${DEVELOPER_DIR:+DEVELOPER_DIR="$DEVELOPER_DIR"} xcrun --sdk macosx swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx26.0" $(find Sources -name '*.swift') -o "$CACHE/$HASH/kittykart-mac"
    env -i PATH=/usr/bin:/bin HOME="$HOME" "$CACHE/$HASH/kittykart-mac" --assets "$CACHE/$HASH/pictures"
    touch "$CACHE/$HASH/done"
fi
mkdir -p "$OUT"; cp "$CACHE/$HASH/pictures/"* "$OUT/"
