# Later

Ideas that haven't been built. Do not build them, even when asked to follow this file, unless the user asks for them by name.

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
