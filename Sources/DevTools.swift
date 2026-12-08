import AppKit
import SceneKit
import ScreenCaptureKit

/// Build and test helpers.
/// `--assets folder` draws portraits, world cards and the icon. `--selftest folder` plays every event without a window.
/// `--tour folder` walks through the real interface with a throwaway save, and photographs its own window.
enum DevTools {
    static func write(_ img: NSImage, _ path: String) {
        let b = NSBitmapImageRep(data: img.tiffRepresentation!)!, jpg = path.hasSuffix("jpg")
        try! b.representation(using: jpg ? .jpeg : .png, properties: jpg ? [.compressionFactor: 0.88] : [:])!.write(to: URL(fileURLWithPath: path))
    }
    private static func studio(_ n: SCNNode, eye: V3, look: V3, fov: CGFloat, size: Int) -> NSImage {
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil), s = SCNScene(), c = SCNNode(); s.background.contents = NSColor.clear; s.rootNode.addChildNode(n)
        s.lightingEnvironment.contents = Shaders(t: Theme.meadow, length: 1).environment(); s.lightingEnvironment.intensity = 1.5
        c.camera = SCNCamera(); c.camera!.fieldOfView = fov; c.camera!.zNear = 0.1; c.simdPosition = eye; c.simdLook(at: look, up: V3(0,1,0), localFront: V3(0,0,-1)); s.rootNode.addChildNode(c)
        let d = SCNNode(); d.light = SCNLight(); d.light!.type = .directional; d.light!.intensity = 900; d.simdEulerAngles = V3(-0.7,0.5,0); s.rootNode.addChildNode(d)
        r.scene = s; r.pointOfView = c; SCNTransaction.flush(); return r.snapshot(atTime: 0, with: CGSize(width: size, height: size), antialiasingMode: .multisampling4X)
    }
    static func assets(_ dir: String) {
        for r in Racer.all { let m = KartModel(r); m.animate(speed: 30, steer: 0, time: 0.4, dt: 0, boosting: false, cheer: 0); m.head.simdPosition = .zero; write(studio(m.head, eye: V3(1.2,0.35,6.2), look: V3(0,r.species == .bunny ? 0.5 : 0.2,0), fov: r.species == .bunny ? 32 : 25, size: 256), "\(dir)/racer-\(r.id).png") }
        let coin = Game.coinNode(); coin.simdEulerAngles.y = 0.45; write(studio(coin, eye: V3(0,0.2,4), look: .zero, fov: 25, size: 128), "\(dir)/coin.png")
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; g.player.model.root.isHidden = true; w.update(time: 20, camera: .zero)
            let s = w.track.length*[Float(0.93),0.49,0.76,0.4,0.18][t.id], c = g.rig.camera; c.simdPosition = w.track.position(s, lateral: -3, up: 9); c.simdLook(at: w.track.position(s + 45, up: 5), up: V3(0,1,0), localFront: V3(0,0,-1)); w.update(time: 20, camera: c.simdPosition); SCNTransaction.flush()
            write(r.snapshot(atTime: 1, with: CGSize(width: 640, height: 360), antialiasingMode: .multisampling4X), "\(dir)/world-\(t.id).jpg")
        }
        let k = KartModel(Racer.all[0]); k.animate(speed: 30, steer: 0.2, time: 0.4, dt: 0, boosting: false, cheer: 0)
        let shot = studio(k.root, eye: V3(3.6,3.4,8.2), look: V3(0.05,1.95,0), fov: 36, size: 1024)
        let icon = drawImage(1024, 1024) { c in
            c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)); c.clip()
            c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [rgb(0xFFB36B).cgColor, rgb(0xFF6F9C).cgColor, rgb(0x8C6BF0).cgColor] as CFArray, locations: [0,0.45,1])!, start: CGPoint(x: 200, y: 100), end: CGPoint(x: 824, y: 924), options: [])
            c.draw(shot.cgImage(forProposedRect: nil, context: nil, hints: nil)!, in: CGRect(x: 112, y: 100, width: 800, height: 800)) }
        write(NSImage(cgImage: icon, size: NSSize(width: 1024, height: 1024)), "\(dir)/icon.png")
    }

    static func selftest(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        var fails = 0, done: Outcome?, now = 0.0; let dt: Float = 1/60, r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        func check(_ ok: Bool, _ s: String) { print(ok ? "PASS" : "FAIL", s); if !ok { fails += 1 } }
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; g.onEvent = { if case .finished(let o, _) = $0 { done = o } }
            func run(_ s: Float, until: () -> Bool = { false }) { for _ in 0..<Int(s/dt) { if until() { return }; g.update(dt); now += Double(dt) } }
            func pump() { let t0 = Date(); while done == nil && Date().timeIntervalSince(t0) < 3 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) } }
            func shot(_ n: String) { for _ in 0..<24 { g.update(dt); now += Double(dt); SCNTransaction.flush(); r.update(atTime: now) }; write(r.snapshot(atTime: now, with: CGSize(width: 1280, height: 800), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(n).jpg") }
            if t.id == 0 { // driving by hand
                g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); run(3.9); g.press(.up); run(1) { g.phase == .racing }; check(g.tally.launches == 1, "rocket start"); run(2.2)
                var h = g.player.heading; g.press(.right); run(0.3); g.release(.right); check(wrapAngle(g.player.heading - h) < -0.1, "right turns right"); h = g.player.heading; g.press(.left); run(0.4); check(wrapAngle(g.player.heading - h) > 0.1, "left turns left")
                let t0 = g.player.tank; g.press(.drift); run(0.7); check(g.player.driftDir == 1 && g.player.tank > t0, "Shift drifts and fills the tank"); run(0.3); g.release(.drift); run(0.05); check(g.player.boost > 0.3, "letting go of a drift boosts"); g.release(.left); run(1)
                g.player.tank = 1; g.press(.boost); run(0.6); check(g.player.boost > 0 && g.player.tank < 0.9, "Space boosts and drains the tank"); g.release(.boost)
                for q in Gift.allCases { g.player.shield = 0; g.player.magnet = 0; g.player.tank = 0; g.open(q, g.player); check(q == .turbo ? g.player.tank == 1 : q == .shield ? g.player.shield > 0 : q == .magnet ? g.player.magnet > 0 : true, "gift \(q)") }
                let ramp = w.track.ramps[0]; g.releaseAll(); g.player.stun = 0; g.player.boost = 0; let tr = g.tally.tricks; g.player.s = ramp.s - 24; g.player.pos = w.track.position(ramp.s - 24, lateral: ramp.lat); g.player.heading = w.track.heading(ramp.s - 24); g.player.speed = 38; g.player.grounded = true; g.press(.up); run(3) { !g.player.grounded && g.player.air > 0.2 }; check(!g.player.grounded, "ramps launch you"); g.press(.drift); run(2) { g.player.grounded }; run(0.05); check(g.tally.tricks == tr + 1, "Shift in the air is a trick"); g.releaseAll()
                g.setPaused(true); let rt = g.raceTime; run(1); check(g.raceTime == rt, "pause stops the clock"); g.setPaused(false)
            }
            g.autopilot = true; var places: [Int] = [], times: [Float] = []
            for k in 0..<3 { g.casual = k == 2; done = nil; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); run(5) { g.phase == .racing }; var low: Float = 0
                if k == 0 { for (n, s) in [("a",Float(7)),("b",12),("c",13)] { run(s); shot(n) } }
                run(300) { low = min(low, g.player.pos.y - w.track.ground(g.player.s, g.player.lateral)); return g.phase == .finished }; pump(); check(done != nil && low > -0.5, "\(t.name): race \(k + 1) finishes, kart stays above the road"); if let d = done { places.append(d.place! + 1); times.append(d.time!); print("      ", k == 2 ? "casual" : "skilled", d.rows.map { "\(Racer.all[$0.racer].name) \(timeText($0.time ?? 0))" }.joined(separator: ", "), "coins", d.tally.coins) } }; g.casual = false
            done = nil; g.start(EventSpec(world: t.id, kind: .trial), on: w, ghost: []); run(300) { g.phase == .finished }; pump(); let trial = done?.time ?? 0
            done = nil; g.start(EventSpec(world: t.id, kind: .rush), on: w, ghost: []); run(90) { g.phase == .finished }; pump()
            print("    autopilot places \(places), times \(times.map { timeText($0) }), trial \(timeText(trial)), rush coins \(done?.tally.coins ?? -1), laps \(w.track.length) units")
        }
        var s = Save(); s.fillMissions(); var o = Outcome(spec: EventSpec(world: 0, kind: .race), place: 0, time: 80, tally: Tally(coins: 70), rows: []); s.apply(&o, ghost: [])
        check(o.stars == 3 && o.starBonus == 180 && s.coins == o.total && o.missions.count == 1, "a win pays stars, coins and missions"); check(s.open(EventSpec(world: 0, kind: .rush)) && !s.worldOpen(1), "events unlock in order")
        let back = try! JSONDecoder().decode(Save.self, from: JSONEncoder().encode(s)); check(back.coins == s.coins && back.stars == s.stars, "saves survive a round trip")
        print(fails == 0 ? "ALL PASS" : "\(fails) FAILED"); if fails > 0 { exit(1) }
    }

    static func tourSave() -> Save { var s = Save(); s.coins = 640; s.stars = ["0-0": 3, "0-1": 2, "1-0": 2, "2-0": 1, "0-2": 3]; s.racers = [0,1,2]; s.upgrades = [2,1,0]; s.fillMissions(); s.missions[0].progress = 40; s.bestTime["0-0"] = 78.4; return s }
    static func snap(_ d: AppDelegate, _ dir: String, _ n: String) async { do { let c = try await SCShareableContent.currentProcess; guard let w = c.windows.first(where: { $0.windowID == CGWindowID(d.window.windowNumber) }) else { print("no window"); return }
            let cfg = SCStreamConfiguration(); let size = d.window.frame.size; cfg.width = Int(size.width); cfg.height = Int(size.height); cfg.showsCursor = false; let i = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: w), configuration: cfg); write(NSImage(cgImage: i, size: .zero), "\(dir)/\(n).jpg") } catch { print("capture failed:", error) } }
    /// Sends real key and mouse events through the app's own event queue, then tries the smallest and largest windows.
    static func keys(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!, w = d.window!; var fails = 0
        var log = ""
        func check(_ ok: Bool, _ n: String) { log += "\(ok ? "PASS" : "FAIL") \(n)\(w.isKeyWindow ? "" : " (window not in front)")\n"; if !ok { fails += 1 } }
        for (n, t) in [(NSWindow.didBecomeKeyNotification, "gained"), (NSWindow.didResignKeyNotification, "lost")] { NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { e in log += "    \(t) keyboard: \(type(of: e.object!)), app active \(NSApp.isActive), in front: \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "none")\n" } }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func send(_ code: UInt16, _ down: Bool, _ chars: String = " ") { NSApp.postEvent(NSEvent.keyEvent(with: down ? .keyDown : .keyUp, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)!, atStart: false) }
        func shift(_ down: Bool) { NSApp.postEvent(NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: down ? .shift : [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 56)!, atStart: false) }
        func tap(_ c: UInt16) async { send(c, true); await wait(0.08); send(c, false); await wait(0.5) }
        func click(_ x: CGFloat, _ y: CGFloat) async { for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { NSApp.postEvent(NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: w.frame.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!, atStart: false); await wait(0.1) }; await wait(1.2) }
        Task { @MainActor in
            await wait(3); NSApp.activate(); w.makeKeyAndOrderFront(nil); await wait(0.5); check(w.isKeyWindow, "window takes the keyboard")
            await click(190, 510); check(m.screen == .garage, "clicking Garage opens it"); await click(59, 59); check(m.screen == .home, "clicking Back returns home")
            m.homeIndex = 0; await tap(36); await wait(1.2); check(m.screen == .worlds, "Return opens the worlds"); m.eventIndex = 0; await tap(36); await wait(7); check(m.game.phase == .racing, "Return starts the race")
            send(13, true, "w"); await wait(2.5); check(m.game.player.speed > 15, "W drives"); m.game.run { $0.player.tank = 1 }; await wait(0.1)
            send(49, true); await wait(0.5); check(m.game.player.boost > 0 && m.game.player.tank < 0.95, "Space boosts"); send(49, false); await wait(0.2)
            send(123, true); shift(true); await wait(0.5); check(m.game.player.driftDir != 0 || !m.game.player.grounded, "Shift drifts"); shift(false); send(123, false); await wait(0.2); check(m.game.player.driftDir == 0, "letting go of Shift ends the drift")
            send(13, false, "w"); await tap(53); check(m.game.paused, "Esc pauses"); await tap(53); check(!m.game.paused, "Esc resumes")
            log += fails == 0 ? "ALL PASS\n" : "\(fails) FAILED\n"; try? log.write(toFile: dir + "/keys.txt", atomically: true, encoding: .utf8); exit(fails == 0 ? 0 : 1)
        }
    }
    /// Captures the smallest, normal and largest layouts without taking the keyboard, with the longest possible results.
    static func sizes(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!, w = d.window!, full = NSScreen.main!.visibleFrame
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        Task { @MainActor in
            await wait(2.5)
            for (n, size) in [("small", NSSize(width: 1100, height: 760)), ("normal", NSSize(width: 1360, height: 850)), ("large", full.size)] {
                w.setFrame(NSRect(origin: full.origin, size: size), display: true); m.outcome = nil; m.go(.home); await wait(1.5); await snap(d, dir, n + "-1-home"); m.go(.garage); await wait(1.5); await snap(d, dir, n + "-2-garage")
                var o = Outcome(spec: EventSpec(world: 0, kind: .race), place: 0, time: 61.2, tally: Tally(coins: 88), rows: (0..<6).map { ($0, 61.2 + Float($0)*2.1) })
                o.stars = 3; o.newStars = 3; o.starBonus = 180; o.prize = 120; o.isBest = true; o.unlocked = Theme.all[4].name; o.missions = m.save.missions
                m.go(.results); m.outcome = o; await wait(4.5); await snap(d, dir, n + "-3-results")
            }
            exit(0)
        }
    }
    static func tour(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!
        func snap(_ n: String) async { await DevTools.snap(d, dir, n) }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func tap(_ k: Key) { _ = m.key(k, down: true); _ = m.key(k, down: false) }
        Task { @MainActor in
            await wait(3.5); await snap("01-home"); tap(.down); tap(.confirm); await wait(1.8); await snap("02-garage"); tap(.right); tap(.right); tap(.right); tap(.right); await wait(1.5); await snap("03-garage-fox")
            tap(.down); tap(.right); tap(.right); await wait(1); await snap("04-paint"); tap(.down); tap(.down); await wait(1); await snap("05-upgrades"); tap(.back); await wait(1); m.homeIndex = 0; tap(.confirm); await wait(1.8); await snap("06-worlds")
            for k in 1...4 { tap(.right); await wait(2.4); await snap("07-world-\(k)") }; for _ in 0..<4 { tap(.left) }; await wait(1.5); tap(.up); tap(.up); tap(.confirm); await wait(3.2); await snap("08-countdown")
            m.game.run { $0.autopilot = true }; await wait(2.2); await snap("09-go"); await wait(7); await snap("10-race"); await wait(6); await snap("11-race"); tap(.back); await wait(1); await snap("12-pause"); tap(.back)
            let f0 = m.game.frames, t0 = Date(); while m.outcome == nil && Date().timeIntervalSince(t0) < 150 { await wait(0.5) }; print("Frames a second:", Double(m.game.frames - f0)/Date().timeIntervalSince(t0)); await wait(0.6); await snap("13-results-early"); await wait(3); await snap("14-results"); exit(0)
        }
    }
}
