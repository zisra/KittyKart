<div align="center">

<img src="docs/logo.png" width="320" alt="Kitty Kart">

**A kart racing game for the Mac, based on Hello Kitty.**

<a href="https://github.com/zisra/KittyKart/releases/latest/download/KittyKart.dmg"><img src="docs/download.png" width="250" alt="Download for Mac"></a>

[ZIP](https://github.com/zisra/KittyKart/releases/latest/download/KittyKart.zip) · [All versions](https://github.com/zisra/KittyKart/releases)

Needs macOS 26 or later and Apple silicon (M1 or newer).

</div>

|                                              Strawberry Meadow                                              |                                        Mochi Bay                                         |                                       Lantern Garden                                       |
| :---------------------------------------------------------------------------------------------------------: | :--------------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------------: |
| <img src="docs/strawberry-meadow.jpg" alt="A road toward the start gate, past cheering fans, windmills and hot air balloons"> |       <img src="docs/mochi-bay.jpg" alt="A wooden bridge with a boost pad, over the sea at sunset">        |  <img src="docs/lantern-garden.jpg" alt="A cobbled road at night under red gates and a full moon">  |
|                                               **Aurora Peak**                                               |                                   **Stardust Skyway**                                    |                                      **Eight karts**                                       |
|                    <img src="docs/aurora-peak.jpg" alt="A snowy road toward an ice cave">                     | <img src="docs/stardust-skyway.jpg" alt="A rainbow road in space beside ringed planets"> | <img src="docs/karts.jpg" alt="Eight karts, including a teacup, a cloud and a sailboat"> |

Five worlds, each with a race, a coin rush and a time trial. Every racer and kart drives the same, so getting better is down to you.

**Free race** sets the laps and the rivals, with nothing to win or lose. Gentle, Normal, Fast and Expert mean the same in every world, and on Expert nobody waits for you. Race the world's **Original track**, or **draw your own**: sketch one loop with the mouse, and the game checks it, adds a jump and a boost pad, and builds it in any world where it fits. Drawings are kept with their best laps, ready to race again.

Choose how the game is drawn in Settings: Soft Plush, Cel Anime, Storybook, Clay Toy or Candy Pop.

Play with the keyboard or a game controller.

## Opening it the first time

The app isn't notarized by Apple, so macOS blocks it at first. You only need to do this once:

1. Drag **Kitty Kart** to Applications, open it, and close the warning.
2. Go to **System Settings > Privacy & Security** and scroll down to **Security**.
3. Click **Open Anyway** and enter your password.

Apple explains this in [Open a Mac app from an unknown developer](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac).

## Controls

|            |       Steer        | Drive  | Brake  | Drift, or trick in the air | Boost    | Look behind | Pause |
| :--------- | :----------------: | :----: | :----: | :------------------------: | :------: | :---------: | :---: |
| Keyboard   | ← → or A D         | ↑ or W | ↓ or S | Shift                      | Space    | C           | Esc   |
| Controller | Left stick, D-pad  | A      | B      | RT or RB                   | LT or LB | X           | Menu  |

With a controller connected, **Settings > Drive with** can put the pedals on the triggers instead: RT drives, LT brakes, A boosts, and B, LB or RB drifts.

In menus, the arrows or the stick move, Return or A chooses, Esc or B goes back, and Q and E or LB and RB change tabs.

Drifts pay in bends: hold one through a corner, steering into it, and let go for a burst. Come up faster behind a rival and steer your nose into a back corner to fishtail them. They can do it to you too: steer the other way to catch it.

## Build it yourself

With Xcode 26 or later, run `./build.sh`.

### Discord

The game can show your event, world, place and lap on your Discord profile, through the Discord app on the same Mac. It's off until you turn on **Settings > Show on Discord**, and it never sends the names of your drawn tracks.

The switch only appears in builds with a Discord application ID. To set one up, create an application at [discord.com/developers/applications](https://discord.com/developers/applications), upload the pictures in `docs/discord` under **Rich Presence > Art Assets** with their file names as keys, and put its Application ID in `appID` in `Sources/Play/Discord.swift`.

### iPhone and iPad

The same sources build an iOS app. `./build-ios.sh` builds it for a simulator, installs it and opens it there; name one to pick it, as in `./build-ios.sh "iPad Air 11-inch (M4)"`. To play on your own device, open `KittyKart.xcodeproj`, choose your team under Signing & Capabilities, and press Run. It is for your own devices only: nothing here signs for distribution.

On a touchscreen the kart drives itself forward. Slide a thumb anywhere on the left half to steer; on the right, hold Drift, tap Boost (hold it through the countdown for a rocket start), or hold the small button below it to brake and reverse. Settings › Controls offers tilt steering (turn the phone like a wheel), a left-handed layout, button size, vibration and a steering assist that eases you back onto the road. A game controller or keyboard works too, and hides the touch controls until you touch the screen again.

`iOS/tour.sh <simulator id> <folder>` races every world on autopilot and saves a screenshot at each stop; `CONSOLE=1 ./build-ios.sh "iPhone 17" --selftest` runs the iOS checks and prints the results.
