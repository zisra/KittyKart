#if os(iOS)
import UIKit
import SceneKit
import AVFoundation
import GameController

/// Development tools for iPhone and iPad, started from the launch arguments, as on the Mac:
/// `--tour` walks every screen and races once in every world on autopilot, printing `SNAP name` at each stop so a script can take screenshots;
/// `--selftest` checks the parts that only iOS has and quits; `--bench` times each world's race on this GPU.
@MainActor enum PhoneTour {
    static func say(_ s: String) { FileHandle.standardOutput.write((s + "\n").data(using: .utf8)!) }
    static func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    static func snap(_ n: String) async { say("SNAP \(n)"); await wait(1.2) }

    /// Some progress, with every world open, so each screen has something on it.
    static func save() -> Save { var s = Save(); s.coins = 640; s.stars = ["0-0": 3, "0-1": 2, "1-0": 2, "2-0": 1, "0-2": 3, "3-0": 2, "4-0": 3]; s.racers = [0, 1, 2]; s.taught = true; s.fillMissions(); s.missions[0].progress = 40; s.bestTime["0-0"] = 78.4
        for w in Theme.all.indices { for k in 0..<3 { s.stars["\(w)-\(k)"] = max(s.stars["\(w)-\(k)"] ?? 0, w < 4 ? 3 : 1) } }; return s }

    static func run(_ c: PlayController) {
        let m = c.model, a = CommandLine.arguments, only = a.firstIndex(of: "--worlds").flatMap { Int(a[$0 + 1]) }
        Task { @MainActor in
            await wait(3.5); await snap("home")
            m.go(.garage); await wait(1.5); await snap("garage"); m.setTab(.karts); m.pick(5); await wait(1.4); await snap("garage-karts"); m.go(.home); await wait(1)
            m.go(.worlds); await wait(1.5); await snap("worlds")
            m.setSettings(true); await wait(1); await snap("settings"); m.setControls(true); await wait(1); await snap("controls"); m.setControls(false); m.setSettings(false); await wait(0.6)
            m.keyboardAttached = true; m.padName = "Controller"; m.setSettings(true); m.setControls(true); m.keyboardActive = true; await wait(1); await snap("controls-keyboard"); m.keyboardActive = false; m.padActive = true; await wait(0.8); await snap("controls-pad"); m.padActive = false; m.setControls(false); m.setSettings(false); m.padName = nil; m.keyboardAttached = false; await wait(0.6)
            m.go(.garage); m.setTab(.trails); await wait(1.4); await snap("garage-trails"); m.go(.home); await wait(1)
            m.go(.free); await wait(1.5); await snap("free"); m.showFreePage(.track); await wait(0.8); await snap("free-track"); m.showFreePage(.race); await wait(0.8); await snap("free-race"); m.showFreePage(.world); m.openDrawing(); await wait(0.8)
            for k in 0...64 { let t = Float(k)/64*2*Float.pi; m.stroke(SIMD2(0.5 + 0.36*cos(t) + 0.06*cos(3*t), 0.5 + 0.3*sin(t)), new: k == 0); if k % 8 == 0 { await wait(0.02) } }
            await snap("drawing"); m.finishDrawing(); await wait(3); await snap("free-drawn"); m.showFreePage(.track); await wait(0.8); await snap("free-drawn-track"); m.go(.home); await wait(1)
            for w in Theme.all.indices where only == nil || only == w {
                m.go(.worlds); m.selectWorld(w); m.selectEvent(0); await wait(1.2); m.startEvent(); await wait(1.6)
                m.game.run { $0.autopilot = true }; await wait(1.4); await snap("race\(w)-start")
                while m.hud.lap < 2 && m.screen == .race { await wait(0.5) }
                await wait(4); await snap("race\(w)-lap2")
                if w == 0 { m.touch.down = [.drift]; await snap("race\(w)-pressed"); m.touch.down = [] }
                if w == 0 { m.game.run { $0.player.magnet = 6; $0.player.shield = 4 }; await wait(0.8); await snap("race\(w)-powers") } // both power-ups running, in the top row
                m.setPaused(true); await wait(0.8); await snap("race\(w)-paused"); m.setPaused(false)
                var finishShot = false; while m.screen == .race { if m.banner == "Finish" && !finishShot { finishShot = true; await wait(0.5); await snap("race\(w)-finish") }; await wait(0.25) }
                await wait(3.5); await snap("race\(w)-results"); say("RESULT world \(w): \(m.outcome.map { "place \(($0.place ?? -1) + 1), time \($0.time.map { timeText($0) } ?? "-")" } ?? "none")")
                m.game.run { $0.autopilot = false }; m.leaveRace(); await wait(2)
                if w == 0 { m.go(.worlds); m.selectWorld(0); m.selectEvent(1); await wait(1.2); m.startEvent(); await wait(5); m.game.run { $0.finishNow(stars: 2) } // Coin Rush's results, without its whole minute
                    while m.screen == .race { await wait(0.25) }; await wait(3.5); await snap("rush\(w)-results"); m.leaveRace(); await wait(2) }
            }
            say("TOUR DONE")
        }
    }

    /// `--tour --tank`: the boost tank's ring, empty to full and while boosting in a drift.
    static func tank(_ c: PlayController) { Task { @MainActor in await wait(3.5); await TankTour.run(c.model, wait: wait, snap: snap); say("TOUR DONE") } }
    /// `--tour --audit`: every screen's margins measured, with a screenshot of each (see `Measure.audit`).
    static func audit(_ c: PlayController) {
        Task { @MainActor in await wait(3.5); _ = await Measure.audit(c.model, wait: wait, snap: snap, say: say); say("TOUR DONE") }
    }
    /// `--tour --hud`: the race screen in every case it can be in, each with as much on it at once as it can have:
    /// every kind of event, both power-ups running, Coin Rush's red last seconds, left-handed with the biggest buttons, tilt, a lesson, and a free race alone and with rivals.
    static func hud(_ c: PlayController) {
        let m = c.model
        Task { @MainActor in
            await wait(3.5)
            func go(_ e: Int) async { m.go(.worlds); m.selectWorld(0); m.selectEvent(e); await wait(1.2); m.startEvent(); await wait(1.6); m.game.run { $0.autopilot = true }; await wait(4.5) }
            func powers() async { m.game.run { $0.player.magnet = 7.5; $0.player.shield = 7.5 }; await wait(0.8) }
            func leave() async { m.game.run { $0.autopilot = false }; m.leaveRace(); await wait(1.8) }
            await go(0); await powers(); await snap("hud-race")
            m.setTouch { $0.leftHanded = true; $0.size = 1.25 }; await powers(); await snap("hud-race-lefty-big")
            m.setTouch { $0 = TouchPrefs(); $0.tilt = true }; await powers(); await snap("hud-race-tilt")
            m.setTouch { $0 = TouchPrefs() }; m.lesson = LessonCard(step: .drift, progress: 0.5); await powers(); await snap("hud-race-lesson"); m.lesson = nil
            await leave()
            await go(1); await powers(); m.game.run { $0.jumpClock(to: EventSpec.rushSeconds - 8) }; await wait(0.8); await snap("hud-rush-last-seconds"); await leave()
            await go(2); await powers(); await snap("hud-trial"); await leave()
            for (rivals, name) in [(0, "alone"), (3, "rivals")] {
                m.go(.free); await wait(1.2); m.freeTrack(nil); m.freeStep(.rivals, rivals - m.free.rivals.rawValue); m.startFree(); await wait(1.6)
                m.game.run { $0.autopilot = true }; await wait(4.5); await powers(); await snap("hud-free-\(name)"); await leave()
            }
            say("TOUR DONE")
        }
    }

    /// `--tour --options`: the touch options on screen, the captions of a first race, tilt's wheel and its Recentre, and the left-handed layout.
    static func options(_ c: PlayController) {
        let m = c.model
        Task { @MainActor in
            await wait(3.5); await snap("opt-home")
            m.setSettings(true); await wait(0.8); await snap("opt-settings"); m.setControls(true); await wait(0.8); await snap("opt-controls")
            m.setTouch { $0.tilt = true }; await wait(0.6); await snap("opt-controls-tilt"); m.setControls(false); m.setSettings(false)
            m.go(.worlds); m.selectWorld(0); m.selectEvent(0); await wait(1.2); m.startEvent(); await wait(1.6); m.hints = true
            m.game.run { $0.autopilot = true }; await wait(5); await snap("opt-tilt-race")
            m.setPaused(true); await wait(0.8); await snap("opt-tilt-paused"); m.setPaused(false)
            m.setTouch { $0.tilt = false; $0.leftHanded = true; $0.size = 1.2 }; await wait(1.5); await snap("opt-lefty-race")
            m.setTouch { $0 = TouchPrefs() }; await wait(1); await snap("opt-stick-race"); m.hints = false
            m.game.run { $0.autopilot = false }; m.leaveRace(); await wait(1.5)
            say("TOUR DONE")
        }
    }

    /// `--tour --pads`: a controller, checked rather than assumed, using one of iOS's virtual controllers.
    static func pads(_ c: PlayController) {
        let m = c.model
        Task { @MainActor in
            var bad = 0; @MainActor func check(_ ok: Bool, _ n: String) { say((ok ? "PASS " : "FAIL ") + n); if !ok { bad += 1 } }
            await wait(3.5)
            // A virtual controller: iOS's own connect and disconnect notices, as a real one sends them
            let cfg = GCVirtualController.Configuration(); cfg.elements = [GCInputLeftThumbstick, GCInputButtonA, GCInputButtonB]
            let v = GCVirtualController(configuration: cfg); try? await v.connect(); await wait(1.5)
            check(m.padName != nil, "a controller connecting is noticed"); v.disconnect(); await wait(1) // the Simulator still lists a controller afterwards, which the game rightly falls back to, so its going is checked below with `lose`
            // Buttons and sticks: a scripted controller, whose values can be set, handed to the game as a real controller's are (as the Mac's test does)
            let vc = GCController.withExtendedGamepad(), g = vc.extendedGamepad!
            func read() { c.pad.read(g, from: vc) }
            func press(_ b: GCControllerButtonInput) async { b.setValue(1); read(); await wait(0.3); b.setValue(0); read(); await wait(0.4) }
            func stick(_ x: Float, _ y: Float) async { g.leftThumbstick.setValueForXAxis(x, yAxis: y); read(); await wait(0.3); g.leftThumbstick.setValueForXAxis(0, yAxis: 0); read(); await wait(0.4) }
            m.homeIndex = 0; await stick(0, -1); check(m.padActive && m.homeIndex != 0, "the stick moves through the home menu"); check(!m.touchActive, "the touch controls step aside for it")
            await snap("pad-home"); m.homeIndex = 0; await press(g.buttonA); check(m.screen == .worlds, "A opens the worlds"); await snap("pad-worlds")
            await press(g.buttonB); check(m.screen == .home, "B goes back"); m.homeIndex = 0; await press(g.buttonA)
            await press(g.buttonA); await wait(7); check(m.screen == .race && m.game.phase == .racing, "A starts the race")
            g.rightTrigger.setValue(1); read(); await wait(2); check(m.hud.speed > 20, "the trigger drives"); await snap("pad-race")
            m.setPaused(true); await wait(0.8); await snap("pad-paused"); check(m.padSymbol(.boost) != nil, "the hints show the controller's buttons"); await press(g.buttonA); check(!m.paused, "A resumes")
            await wait(1); c.pad.lose(vc); await wait(1)
            check(m.paused && !m.padActive && m.touchActive, "losing it mid-race pauses, and the touch controls come back"); await snap("pad-unplugged")
            say(bad == 0 ? "PADS ALL PASS" : "PADS \(bad) FAILED"); m.setPaused(false); m.leaveRace(); await wait(1); say("TOUR DONE")
        }
    }
}

/// Checks for what only iPhone and iPad have: the touch controls' layout and stick, the keyboard's keys, the sound session, the save's home.
enum PhoneTests {
    static func run() -> Int32 {
        var bad = 0
        func check(_ ok: Bool, _ n: String) { print(ok ? "PASS" : "FAIL", n); if !ok { bad += 1 } }
        // Screens in landscape, with their safe areas: top, left, bottom, right
        let screens: [(String, CGSize, (CGFloat, CGFloat, CGFloat, CGFloat), Bool)] = [
            ("iPhone 17e", CGSize(width: 844, height: 390), (0, 47, 21, 47), true), ("iPhone 17", CGSize(width: 874, height: 402), (0, 62, 21, 62), true),
            ("iPhone 18 Pro Max", CGSize(width: 956, height: 440), (0, 62, 21, 62), true), ("iPad mini", CGSize(width: 1133, height: 744), (24, 0, 20, 0), false),
            ("iPad Air 11", CGSize(width: 1180, height: 820), (24, 0, 20, 0), false), ("iPad Pro 13", CGSize(width: 1376, height: 1032), (24, 0, 20, 0), false)]
        for (n, size, i, phone) in screens {
            let l = TouchLayout.make(size: size, insets: (i.0, i.1, i.2, i.3), phone: phone), spots = TouchLayout.Button.allCases.map(l.spot)
            check(spots.allSatisfy { l.safe.contains($0.frame) }, "\(n): the buttons are inside the safe area")
            check(spots.allSatisfy { $0.radius*2 >= 56 }, "\(n): every button is a comfortable target, more than 44 points")
            check(zip(spots.indices, spots).allSatisfy { a, s in spots[(a + 1)...].allSatisfy { hypot(s.center.x - $0.center.x, s.center.y - $0.center.y) > s.radius + $0.radius + 8 } }, "\(n): no two buttons touch")
            check(TouchLayout.Button.allCases.allSatisfy { l.button(at: l.spot($0).center) == $0 }, "\(n): each button answers on its own middle")
            check(spots.allSatisfy { !l.steerZone.intersects($0.frame) }, "\(n): the steering half never reaches the buttons")
            check(l.steerZone.minY >= l.safe.minY + 60 && l.steerZone.contains(l.steerRest), "\(n): steering leaves the top of the screen to the pause button")
            let s = WindowFit.of(size, phone: phone).scale
            check(14*s >= 11, "\(n): the smallest text is at least 11 points (\(String(format: "%.1f", 14*s)))")
            check(56*s >= 44 || !phone, "\(n): small buttons are at least 44 points on a phone")
        }
        for (n, size, i, phone) in screens { // every option, at both ends of the size slider
            for left in [false, true] { for tilt in [false, true] { for z in [0.85, 1.25] {
                let l = TouchLayout.make(size: size, insets: (i.0, i.1, i.2, i.3), phone: phone, prefs: TouchPrefs(tilt: tilt, leftHanded: left, size: z)), spots = TouchLayout.Button.allCases.map(l.spot)
                let what = "\(n), \(left ? "left-handed" : "right-handed"), \(tilt ? "tilt" : "stick"), size \(z)"
                if !(spots.allSatisfy { l.safe.contains($0.frame) && $0.radius*2 >= 44 }) { check(false, "\(what): buttons inside the safe area and at least 44 points") }
                if !(zip(spots.indices, spots).allSatisfy { a, s in spots[(a + 1)...].allSatisfy { hypot(s.center.x - $0.center.x, s.center.y - $0.center.y) > s.radius + $0.radius + 6 } }) { check(false, "\(what): no two buttons touch") }
                if !(TouchLayout.Button.allCases.allSatisfy { l.button(at: l.spot($0).center) == $0 }) { check(false, "\(what): each button answers on its own middle") }
                if tilt ? l.steerZone != .zero : (spots.contains { l.steerZone.intersects($0.frame) } || (left ? l.steerZone.minX < size.width/2 : l.steerZone.maxX > size.width/2)) { check(false, "\(what): the stick has its own half, or none with tilt") }
            } } }
        }
        // Resizable iPad windows, from the smallest allowed to full screen: always readable, never cut off
        for w in stride(from: 800.0, through: 1376, by: 48) { for h in stride(from: 480.0, through: 1032, by: 48) { let f = WindowFit.of(CGSize(width: w, height: h), phone: false)
            if 14*f.scale < 12.5 || (f.compact ? (h/f.scale < 480 - 0.5 || w/f.scale < 800 - 0.5) : (h/f.scale < 760 - 0.5 || w/f.scale < 1100 - 0.5)) { check(false, "a \(Int(w)) by \(Int(h)) window fits its layout and stays readable (scale \(f.scale))") } } }
        check(WindowFit.of(CGSize(width: 1376, height: 1032), phone: false).scale > 1.2 && !WindowFit.of(CGSize(width: 1133, height: 744), phone: false).compact, "a 13-inch iPad is filled, not left sparse, and an iPad mini keeps the full layout")
        check(bad == 0, "every screen keeps its buttons apart, inside the safe area and big enough, with every touch option")
        let l = TouchLayout.make(size: CGSize(width: 874, height: 402), insets: (0, 62, 21, 62), phone: true), o = CGPoint(x: 200, y: 300)
        check(l.steer(base: o, at: o).value == 0 && l.steer(base: o, at: CGPoint(x: 203, y: 300)).value == 0, "the stick has a small dead zone")
        check(l.steer(base: o, at: CGPoint(x: 150, y: 300)).value > 0.5 && l.steer(base: o, at: CGPoint(x: 250, y: 300)).value < -0.5, "left steers left, which the game counts as positive")
        let far = l.steer(base: o, at: CGPoint(x: 400, y: 300)); check(far.value == -1 && far.base.x == 400 - l.steerRadius, "past the edge the stick is full and its base follows the thumb")
        check(l.steer(base: far.base, at: CGPoint(x: 400 - l.steerRadius*1.6, y: 300)).value > 0.3, "so turning back the other way starts at once")
        let mags = stride(from: 0, through: 1, by: 0.1).map { l.steer(base: o, at: CGPoint(x: o.x - $0*l.steerRadius, y: o.y)).value }; check(zip(mags, mags.dropFirst()).allSatisfy { $0 <= $1 }, "the stick never steps back as it goes further")
        check(KeyboardInput.keys.values.contains(.boost) && KeyboardInput.driving[56] == .drift && Set(KeyboardInput.codes.values).isSuperset(of: KeyboardInput.keys.keys), "every game key has a key on an iPad keyboard")
        PhoneAppDelegate.sound(); check(AVAudioSession.sharedInstance().category == .ambient, "sound follows the silent switch and mixes with the player's music")
        check(Save.url.path.hasPrefix(NSHomeDirectory()), "progress is saved in the app's own container")
        check(abs(rgb(0xFF8000).redComponent - 1) < 0.01 && abs(rgb(0xFF8000).greenComponent - 0.5) < 0.01, "colours read back as they were made")
        check(Art.hasPictures, "the racers', karts' and worlds' pictures are in the app")
        print(bad == 0 ? "ALL PASS" : "\(bad) FAILED"); return bad == 0 ? 0 : 1
    }
}

/// Times each world's race on this device's GPU, at this screen's size, as the Mac's `--scenes` does.
enum PhoneBench {
    static func run(width W: Int, height H: Int) {
        let gpu = MTLCreateSystemDefaultDevice()!, queue = gpu.makeCommandQueue()!, r = SCNRenderer(device: gpu, options: nil), dt: Float = 1/60, samples = Quality.antialiasing == .multisampling4X ? 4 : 2
        func texture(_ f: MTLPixelFormat, _ n: Int) -> MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: W, height: H, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private; if n > 1 { d.textureType = .type2DMultisample; d.sampleCount = n }; return gpu.makeTexture(descriptor: d)! }
        let pass = MTLRenderPassDescriptor(); pass.colorAttachments[0].texture = texture(.bgra8Unorm_srgb, samples); pass.colorAttachments[0].resolveTexture = texture(.bgra8Unorm_srgb, 1); pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = texture(.depth32Float, samples); pass.depthAttachment.loadAction = .clear; pass.depthAttachment.clearDepth = 1; pass.depthAttachment.storeAction = .dontCare
        if let n = CommandLine.arguments.first(where: { $0.hasPrefix("look=") }).flatMap({ Int($0.dropFirst(5)) }) { Toon.setLook(Look.saved(n)) }
        print("GPU frame time at \(W)x\(H), \(samples)x multisampling, look \(Toon.look.name):")
        if CommandLine.arguments.contains("garage") { // the garage's turntable, with the camera blur it used to have and without, like for like
            for t in Theme.all { let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; Post.attach(r); var now = 1.0
                g.park(); g.shot = .garage; for _ in 0..<120 { g.update(dt); now += Double(dt) }
                var res: [String] = []
                for blur in [true, false] { var ms: [Double] = []
                    for k in 0..<400 { g.update(dt); now += Double(dt); let c = g.rig.lens; if blur { c.wantsDepthOfField = true; c.focusDistance = CGFloat(simd_distance(g.rig.camera.simdWorldPosition, g.player.pos + V3(0,1.4,0))); c.fStop = 0.035; c.focalBlurSampleCount = 24 }; SCNTransaction.flush(); guard k % 4 == 0, let b = queue.makeCommandBuffer() else { continue }
                        r.render(atTime: now, viewport: CGRect(x: 0, y: 0, width: W, height: H), commandBuffer: b, passDescriptor: pass); b.commit(); b.waitUntilCompleted(); if k > 40 { ms.append((b.gpuEndTime - b.gpuStartTime)*1000) } }
                    ms.sort(); res.append(String(format: "%@ %.2f ms typical, %.2f ms slowest 5%%", blur ? "with blur" : "sharp", ms[ms.count/2], ms[ms.count*95/100])) }
                print("\(t.name) garage: \(res.joined(separator: "; "))") }
            return }
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; Post.attach(r); var now = 1.0
            g.autopilot = true; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); for _ in 0..<Int(7/dt) { g.update(dt); now += Double(dt) }
            var ms: [Double] = [], cpu: [Double] = []
            for k in 0..<900 { if k % 150 == 0 { for q in g.karts { q.boost = 2 } }; let t1 = CACurrentMediaTime(); g.update(dt); now += Double(dt); SCNTransaction.flush(); guard k % 5 == 0, let b = queue.makeCommandBuffer() else { continue }
                r.render(atTime: now, viewport: CGRect(x: 0, y: 0, width: W, height: H), commandBuffer: b, passDescriptor: pass); if k > 60 { cpu.append((CACurrentMediaTime() - t1)*1000) }; b.commit(); b.waitUntilCompleted(); if k > 60 { ms.append((b.gpuEndTime - b.gpuStartTime)*1000) } }
            ms.sort(); cpu.sort(); print("\(t.name): GPU \(String(format: "%.1f ms typical, %.1f ms slowest 5%%; CPU %.1f ms typical, %.1f ms slowest 5%%", ms[ms.count/2], ms[ms.count*95/100], cpu[cpu.count/2], cpu[cpu.count*95/100]))")
        }
    }
}
#endif
