# Later

Ideas that haven't been built. Do not build them, even when asked to follow this file, unless the user asks for them by name.

## Rename everything to Kitty Kart

The game is called Kitty Cart (`KittyCart`) today. Rename every use to Kitty Kart (`KittyKart`), since "kart" is the word for the go-karts in the game: the title in the game and menus, the app name and bundle name in build.sh, the executable, release.sh and the download file names (KittyKart.dmg and KittyKart.zip), the icon document and its asset names, the README and its download link, the release workflow, and the GitHub repository (zisra/KittyCart). Also point the local git remote at the new repository; it still uses the old zisra/KittenKart address. Check whether changing the bundle identifier (local.kittycart.game) or the save folder would lose players' saved progress, and carry saves over if it would.

## Preview a locked racer's menu colors

In the garage, picking a racer you don't own yet already puts them in the kart to try on, but the menu colors stay those of the racer you own. Each racer has their own menu colors, so show the selected racer's colors while browsing too, including locked ones, so players see the whole look before unlocking.

- The colors come from `tint` and `tint2` in AppModel, which read `save.racer` (the racer you own and use). While in the garage, read the selected racer instead.
- Leaving the garage already puts back the racer you own, so the colors should go back with it. Check the other screens (home, worlds, races, results, unlock) always use the owned racer's colors.
- Fade the color change gently so flipping quickly through racers doesn't flash, the same way the music shouldn't change quickly while browsing worlds.

## Update the README pictures and text

After the visual overhaul (toon shading, smoother models and more detail) is finished, the README still shows the old look. Retake the pictures in docs/ (strawberry-meadow.jpg, mochi-bay.jpg, lantern-garden.jpg, aurora-peak.jpg, stardust-skyway.jpg, karts.jpg) in the new style, from the same views, and check logo.png and download.png still match. Then update the README text, for example anything describing racer or kart stats, upgrades or how the game looks. If the Looks below get built, take the pictures in the default look.

## Something to come back to after the worlds are done

Once every star is earned, there's little left to do. The answer should keep the game simple: no new points, currencies or scores to learn. Online and multiplayer features are ruled out. Racer and kart performance stays equal, with no upgrades and no automatic boosts as the game goes on, so getting better at driving is the only way to get faster.

### Free race

Choose the settings and just play. Pick a world or a generated track, the number of laps, and whether rivals race with you and how fast they are. No stars, prizes or missions. Lap times are the only result.

### Track maker

A "New track" button that builds a fresh track in the style of one of the worlds (meadow, bay, garden, peak or sky), so there's always somewhere new to drive.

- Each track comes from a short code made of cute words, like "strawberry-comet-42". Typing the code brings the same track back, to race it again or beat your best time.
- Generated tracks have to look and play as well as the hand-made ones. Give the maker rules for a fun track: a mix of fast curves and tight bends, a jump or two, and boost pads where they make sense. Reject layouts that cross themselves, are cramped, or have corners that can't be driven.
- The track code already handles bends, ramps and boost pads, so the maker can build on it.
- Maybe later: draw your own loop with the mouse and get a code for it. Build the automatic maker first.

## Comfort settings

In-game switches for reduced motion and less camera shake, colorblind-friendly colors, and custom keys. The game already follows the Mac's own Reduce Motion setting.

## Use less battery

Not measured yet: check power use before and after.

1. On battery or in Low Power Mode, run at 60 frames a second automatically. Go back to 120 when plugged in. If the player has turned off "120 frames a second" in Settings, stay at 60 everywhere.
2. Limit the frame rate outside races, as many PC games do with separate menu and background limits:
   - Menus and the pause screen: 60. Not 30, because the menu animations would look choppy.
   - Game in the background: 30 or lower. It already pauses races when it loses focus.
   - Races go straight back to full speed.

## Move from SceneKit to RealityKit

Not needed now. Apple only makes critical fixes to SceneKit, but the game already runs at 120 frames a second with it. Look at this again if a macOS update breaks something.

- Mostly carries over: track shapes, driving rules, progress and saving, sound, the SwiftUI interface.
- Needs rewriting: shaders, lighting, camera effects, particles, and the code that puts karts and worlds on screen.

Try one world and one kart first, and compare frame times before moving the rest.
