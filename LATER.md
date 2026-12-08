# Later

Ideas to come back to once the game is finished. Nothing here has been started.

## Get the best performance possible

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

### Decided against

- Leaving Swift: the game logic is light, so another language would not noticeably help.
- A custom Metal renderer: the highest ceiling, but far too much work for a fun project.
