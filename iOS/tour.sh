#!/bin/bash
# Runs the game's tour in a simulator and saves a screenshot at each stop: iOS/tour.sh <simulator id> <folder> [more launch arguments]
# The app must be installed there already (build-ios.sh does that).
set -uo pipefail
ID="$1"; DIR="$2"; shift 2; mkdir -p "$DIR"
xcrun simctl launch --console-pty --terminate-running-process "$ID" local.kittykart.game --tour "$@" 2>&1 | while IFS= read -r line; do
    case "$line" in
        SNAP*) n="${line#SNAP }"; n="${n//[$'\r']/}"; xcrun simctl io "$ID" screenshot --type=jpeg "$DIR/$n.jpg" >/dev/null 2>&1 && echo "shot $n";;
        RESULT*|PASS*|FAIL*) echo "$line";;
        "TOUR DONE"*) echo "$line"; xcrun simctl terminate "$ID" local.kittykart.game; break;;
    esac
done
