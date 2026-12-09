# Later

Ideas that haven't been built. Do not build them, even when asked to follow this file, unless the user asks for them by name.

## Update the README pictures and text

After the visual overhaul (toon shading, smoother models and more detail) is finished, the README still shows the old look. Retake the pictures in docs/ (strawberry-meadow.jpg, mochi-bay.jpg, lantern-garden.jpg, aurora-peak.jpg, stardust-skyway.jpg, karts.jpg) in the new style, from the same views, and check logo.png and download.png still match. Then update the README text, for example anything describing racer or kart stats, upgrades or how the game looks. If the Looks below get built, take the pictures in the default look.

## Draw your own track

Draw a loop with the mouse and get a track code for it, built on the track maker.

- In Free race, a "Draw" choice next to the world's own track and New track: draw one closed loop over a top-down view of the chosen world, and the game smooths it into a track in that world's style.
- Run it through the track maker's own quality check (no crossings or crowding, no corner sharper than the hand-made tracks, not too steep, the right length, a straight start). If it fails, say why in plain words and point to the problem spot, rather than refusing silently. Add the jump and the boost pad automatically if the drawing has none.
- Hills come from the world's own ground, so drawing stays a simple 2D loop.
- Give each drawn track a code too, so it can be raced again. A drawn shape can't fit in three cute words, so either save drawn tracks in the save file with a name, or make a longer code. Decide which when it's built.
- Keep it simple: one loop, an undo and a clear button, no editing tools beyond that.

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
