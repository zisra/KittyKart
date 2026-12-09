# Later

The plan for the game, with what has been done.

Status, 8 December 2026: both phases are built. The last section, "Potential future features", has not been started and still needs the user to ask for it by name.

## Waiting for the user to judge

The plan said to stop for feedback at several points. The user asked for all of it in one go, so these were built without stopping:

- The worlds in motion. Claude has only seen still pictures.
- The seven karts: how they look, and their prices (400 to 1200 coins).
- All sound and music. Claude cannot hear it and only checked loudness and clipping.
- The driving feel: steering, bumps, landings and the camera.
- Controllers. Only tested with a simulated one, so rumble and the stick's feel need real hardware.
- The app icon in the Dock, in its dark, clear and tinted versions.

# First phase

## Get the best performance possible

**Done.** GPU time at 3024 x 1964 is 4.7 to 5.4 ms typical in every world, and 5.3 to 6.3 ms for the slowest 5% of frames. 120 fps needs 8.3 ms. CPU time is about 0.9 ms. Measure again with `--scenes folder`, with the game closed.

Noted 8 December 2026. This is a fun project, but performance matters: aim for a steady 120 fps at full resolution on an M6 MacBook.

### 1. Measure first

Record the frame rate and GPU time in every world, with six karts on screen and boost effects running. Use Instruments (Game Performance or Metal System Trace) to see whether the CPU or the GPU is the limit.

### 2. Tune the SceneKit version

Likely wins, in the order to try them:

1. Merge each kart's fixed parts. Every kart is dozens of separate nodes, and each is drawn again for shadows. Keep the moving parts (wheels, head, arms, tail, scarf) separate.
2. Simplify the sky and water shaders, starting with the aurora loop.
3. Lower the cost of shadows, ambient occlusion and 4x antialiasing.

Measure again after each one, and keep only what helps.

### 3. Consider moving from SceneKit to RealityKit

Why: Apple soft-deprecated SceneKit in 2025, so it only gets critical fixes. RealityKit is actively developed and has better tools for drawing many copies of an object.

It is not an automatic speed-up. The custom shaders and effects would probably cost about the same in either, so do steps 1 and 2 first. If it does happen, do it before adding many more worlds.

- Mostly carries over: track shapes, driving rules, progress and saving, sound, the SwiftUI interface.
- Needs rewriting: shaders, lighting, camera effects, particles, and the code that puts karts and worlds on screen.

Try one world and one kart in RealityKit, and compare frame times before porting the rest.

Decision, 8 December 2026: not now, and no trial version was made. SceneKit already meets the target, so a port would be a lot of rewriting for no visible gain. Look at it again if a macOS update breaks something in SceneKit.

### Decided against

- Leaving Swift: the game logic is light, so another language would not noticeably help.
- A custom Metal renderer: the highest ceiling, but far too much work for a fun project.

## Sandbox mode in Settings

**Done.** It is in Settings. The user later asked that no change made in it is kept, so sound and display settings also go back when it is turned off. Settings also has "Reset game", which asks first and is unavailable in Sandbox and during races.

Noted 8 December 2026. Small, and useful for testing everything below, so do it early.

What the user asked for: a developer mode in Settings, or a better name for it, that lets you play and do anything for testing. If it is on, it must not be saved when the app quits.

Suggested name: "Sandbox". Suggested details:

- Everything is open: all worlds, events, racers, paints, trails and upgrades, with unlimited coins.
- Testing tools: choose any gift, keep the boost tank full, skip to the last lap, finish in any place, and show the frame rate.
- It works on a temporary copy of the save. Nothing done in Sandbox (coins, stars, unlocks, records, ghosts, missions) is ever written to disk.
- Turning it off, or quitting, brings back the real progress exactly as it was. The game always starts with Sandbox off.
- A small "Sandbox" label stays visible while it is on, so it is never mistaken for real progress.
- Test that the save file is unchanged after using Sandbox, including after a force quit.

## Keyboard controls screen

**Done.** It is in Settings and the Help menu. It also shows the controller's buttons when one is connected.

Noted 8 December 2026. The user asked for a button in Settings that shows all the keyboard commands with a neat UI.

Suggested details:

- A "Keyboard controls" button in Settings opens a glass panel, and Esc or Back returns to Settings. It also works from Settings while paused.
- Draw the keys as keycaps, grouped into Driving, Menus and App. No emojis.
- Keys light up when pressed, so players can try them out safely.
- List every shortcut that exists when this is built, including mute and full screen if they are in by then. Check the list against the key handling code and the menus.

## Make the worlds cuter, more advanced and more polished

**Done.** All five worlds.

Noted 8 December 2026. Do this before the new karts, so they can be designed to match the finished look. The user wants polish and cuter, more advanced worlds ahead of new game modes. The ideas below are Claude's suggestions, which the user asked to have added here.

### Cuter

- Little residents: bunnies having a picnic in Strawberry Meadow, a cat asleep on a Mochi Bay dock, penguins sledding on Aurora Peak, and similar for the other worlds.
- They notice you: ducks scatter, animals wave, the crowd jumps when you pass or land a trick.
- Cozy details: chimney smoke, glowing windows, laundry on a line, tiny shops and mailboxes.

### More advanced

- One showpiece per world that you drive through or under: a giant windmill (Strawberry Meadow), a whale leaping over the bridge (Mochi Bay), a lantern festival (Lantern Garden), an ice cave (Aurora Peak), a ringed planet up close (Stardust Skyway).
- Worlds that change during the race: the sun sets over three laps in Mochi Bay, lanterns light up one by one in Lantern Garden, the aurora grows on the final lap of Aurora Peak.
- Ground that reacts: petals swirl behind karts, puddles splash, snow keeps tire tracks.

### Better clouds, landscapes and overall quality

All five worlds have their own clouds, landscapes and ground. Compare pictures and GPU time with `--scenes folder`.

The user found Strawberry Meadow a bit distracting, so it steps back during a race (`calm` in `Themes.swift`). The user liked that, so the other worlds follow the same rules.

The user asked for this: make the clouds, the landscapes and the general quality better and more advanced, without making the game look photorealistic in a way that is annoying or goes against its spirit.

The test for every change: it should look like a beautifully made toy world or an animated film, never like a photo. If something looks more realistic but less cute, leave it out.

Suggested details:

- Clouds: they look a bit lumpy today. Give them big, soft, rounded shapes with fluffy edges, gentle light from the sun's side and a slow drift. Each world gets its own kind, such as cotton-candy puffs in Stardust Skyway.
- Landscapes: the mountains look a bit plain. Add clear layers of near hills, far hills and peaks, with smooth, rounded outlines, soft haze between them and small points of interest in the distance.
- Ground: richer color changes, flower patches, paths and softer edges where grass, sand, snow and water meet.
- Light: softer shadows, warmer sunlight and a gentle glow, in each world's own colors.
- Avoid: photo textures, gritty detail, gray or muddy colors, heavy blur, lens dirt, film grain, and anything that makes the road, rivals or coins harder to see.
- Compare before and after pictures from the same spots, and keep the frame rate target.

### Polish

- Trees: up close, the leaves look like flat paper squares, most noticeably in Strawberry Meadow.
- Characters: more expressions, such as blinking, looking at rivals, cheering, and sulking after a loss.

### Order

1. Measure performance in every world first (see the performance section above), so there is a baseline.
2. Finish Strawberry Meadow completely, including the shared work on clouds, landscapes, light, trees and characters.
3. Stop and let the user judge it. It sets the standard for the other four.
4. Do the other worlds one at a time, checking the frame rate after each.

## New karts for the garage: cute and cool

**Done.** The new starter and all six karts below. Lap times are within 3% of each other, checked by `--selftest`. The Trails tab shows the kart from behind with the chosen trail streaming, bought or not.

Noted 8 December 2026. Today every racer drives the same kart in different paint. The goal is a garage of more complex, cooler karts in two styles, "cute" and "cool", with a level of detail that stays balanced with the rest of the game.

The user asked for the two styles, a less cute base kart and balanced detail. The specific karts and rules below are Claude's suggestions, so they can change.

### Starter kart

About as detailed as the current one, but less cute: lower nose, cleaner bumper, smaller round headlights, slimmer side pods. It should suit either style.

### Kart ideas

Cute:

- Teacup: round china body, saucer bumper, spoon spoiler that wobbles.
- Macaron: soft stacked shell with cream trim.
- Cloud Nine: puffy body, little rainbow exhaust.

Cool:

- Apex: low formula-style racer whose rear wing tilts on boost.
- Dune: off-road buggy with a roll cage, big tires and bouncing suspension.
- Midnight: wide street racer with a light strip and underglow.

### Rules

- Shape first. Karts are mostly seen from behind at speed, so each needs a distinct outline and rear end. Skip tiny details.
- Keep the chunky proportions and glossy, toy-like finish, even on cool karts. All characters and karts stay original.
- One signature moving part per kart.
- Small trade-offs in speed, pick-up and handling. Neither style is better.
- Any racer can drive any kart, and every paint works on every kart.
- Karts are bought with coins. Existing saves must keep their coins, stars and unlocks.

### Order

1. Measure performance, then merge each kart's fixed parts (see the performance section above). Six karts are on screen at once, so this makes room for more detail.
2. Build the new starter, one cute kart and one cool kart, with a way to choose karts in the garage.
3. Stop and let the user judge those before building the rest.
4. Build the remaining karts, then measure performance again.

# Second phase

Noted 8 December 2026. Start this only after the first phase is finished. The user chose these items; the details are Claude's suggestions.

## Sound and music

**Done.** All five worlds.

- Background sounds for each world, such as birds and windmills, waves, crickets and wind.
- A little voice for each racer, like a happy chirp or a grumpy squeak.
- Richer engine, drift and coin sounds.
- Music that builds on the final lap.
- Claude cannot hear the result, so the user needs to judge it. Do one world first and stop for feedback.

## Driving feel

**Done.** Race difficulty and time trial targets were re-checked with simulated players (`--balance` and `--trials`). Both stayed about the same, so no targets changed.

Tune steering, drifting, bumps, landings and the camera until just moving around is fun. Start from the user's play-test notes. Re-check race difficulty and time trial targets afterwards.

## A gentle first race

**Done.** Return or a click skips it. Help > Driving Lesson plays it again.

Teach drifting, boosting and tricks one at a time while driving, instead of relying on key hints. Let players skip it.

## Unlock moments

**Done.** For worlds, racers and karts.

A proper little celebration when a world opens or a racer is bought.

## Game controller support

**Done.** See `Pad.swift`.

Analog steering, rumble on controllers that support it, full menu navigation, and button hints that match the controller.

## Feel more at home on the Mac

**Done.** All four. The icon is `Icon/KittenKart.icon`, which opens in Icon Composer, and `build.sh` compiles it with `actool`. Redraw its pictures with `--icon folder` if the racer or kart changes.

Noted 8 December 2026. The user chose these four. Keep the game's own look: the Mac feel should come from menus, shortcuts and system settings working as people expect, not from standard toolbars or sidebars.

1. **A proper menu bar.** It only has About, Hide, Quit and a short Window menu today.
   - Settings in the app menu, with Command-comma.
   - A Game menu with Pause, Restart and Mute. Gray out items that don't apply, such as Pause outside a race. Plain Esc, R and M must keep working and never trigger twice.
   - A Help menu that shows the controls. Open the keyboard controls screen from the first phase instead of building a second one.
2. **Remember the window.** It opens at the same size in the middle of the screen every time. Reopen it at its last size and position, and keep it on screen if a display has been unplugged. Test modes must not change the saved position.
3. **Respect Reduce Motion.** When it is on in System Settings, replace sliding and bouncing menus with simple fades, and calm the camera shake, tilt and menu fly-bys. Follow changes while the game is running. Driving must feel the same.
4. **A layered app icon.** The icon is one flat picture drawn by `DevTools.swift`. Rebuild it in layers with Apple's Icon Composer, so it gets the Liquid Glass look and proper dark, clear and tinted versions in the Dock. Keep the character original. `build.sh` uses no Xcode project, so work out how to compile the new icon there first.

## Small fixes

**Done.** All five.

Spotted by Claude in the code and screenshots; the user asked for all of them. Check each is still a problem before fixing it.

- R restarts instantly and sits next to the driving keys. Require holding it for about half a second during a race, with visible progress.
- Keys held while pausing are forgotten on resume. Pick up the keys that are still held.
- The worlds screen opens on the last unlocked event. Open on the next event that still has stars to earn.
- Chrome on wheels and exhausts reflects bright green in every world. Match each world's colors.
- The pink boost glow at the screen edges is heavy. Cut it by about half.

# Potential future features: do not implement yet

The user is still unsure about these. Do not build them, even when asked to follow this file, unless the user asks for them by name.

## Comfort settings

In-game switches for reduced motion and less camera shake, colorblind-friendly colors, and custom keys. Following the Mac's own Reduce Motion setting is separate, and is in the second phase.

## Use less battery

Noted 8 December 2026. Not measured yet: check power use before and after.

1. On battery or in Low Power Mode, run at 60 frames a second automatically. Go back to 120 when plugged in. If the player has turned off "120 frames a second" in Settings, stay at 60 everywhere.
2. Limit the frame rate outside races, as many PC games do with separate menu and background limits:
   - Menus and the pause screen: 60. Not 30, because the menu animations would look choppy.
   - Game in the background: 30 or lower. It already pauses races when it loses focus.
   - Races go straight back to full speed.
