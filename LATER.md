# Later

Ideas that haven't been built. Do not build them, even when asked to follow this file, unless the user asks for them by name.

## Rename everything to Kitty Kart

The game is called Kitty Cart (`KittyCart`) today. Rename every use to Kitty Kart (`KittyKart`), since "kart" is the word for the go-karts in the game: the title in the game and menus, the app name and bundle name in build.sh, the executable, release.sh and the download file names (KittyKart.dmg and KittyKart.zip), the icon document and its asset names, the README and its download link, the release workflow, and the GitHub repository (zisra/KittyCart). Also point the local git remote at the new repository; it still uses the old zisra/KittenKart address. Check whether changing the bundle identifier (local.kittycart.game) or the save folder would lose players' saved progress, and carry saves over if it would.

## Update the README pictures and text

After the visual overhaul (toon shading, smoother models and more detail) is finished, the README still shows the old look. Retake the pictures in docs/ (strawberry-meadow.jpg, mochi-bay.jpg, lantern-garden.jpg, aurora-peak.jpg, stardust-skyway.jpg, karts.jpg) in the new style, from the same views, and check logo.png and download.png still match. Then update the README text, for example anything describing racer or kart stats, upgrades or how the game looks. If the Looks below get built, take the pictures in the default look.

## Draw your own track

Draw a loop with the mouse and get a track code for it, built on the track maker.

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
