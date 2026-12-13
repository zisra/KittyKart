#if os(iOS)
import UIKit
import SceneKit
import AVFoundation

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
            m.go(.free); await wait(1.5); await snap("free"); m.openDrawing(); await wait(0.8)
            for k in 0...64 { let t = Float(k)/64*2*Float.pi; m.stroke(SIMD2(0.5 + 0.36*cos(t) + 0.06*cos(3*t), 0.5 + 0.3*sin(t)), new: k == 0); if k % 8 == 0 { await wait(0.02) } }
            await snap("drawing"); m.finishDrawing(); await wait(3); await snap("free-drawn"); m.go(.home); await wait(1)
            for w in Theme.all.indices where only == nil || only == w {
                m.go(.worlds); m.selectWorld(w); m.selectEvent(0); await wait(1.2); m.startEvent(); await wait(1.6)
                m.game.run { $0.autopilot = true }; await wait(1.4); await snap("race\(w)-start")
                while m.hud.lap < 2 && m.screen == .race { await wait(0.5) }
                await wait(4); await snap("race\(w)-lap2")
                if w == 0 { m.touch.down = [.drift]; await snap("race\(w)-pressed"); m.touch.down = [] }
                m.setPaused(true); await wait(0.8); await snap("race\(w)-paused"); m.setPaused(false)
                while m.screen == .race { await wait(0.5) }
                await wait(3.5); await snap("race\(w)-results"); say("RESULT world \(w): \(m.outcome.map { "place \(($0.place ?? -1) + 1), time \($0.time.map { timeText($0) } ?? "-")" } ?? "none")")
                m.game.run { $0.autopilot = false }; m.leaveRace(); await wait(2)
            }
            say("TOUR DONE")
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
            let s = phone ? min(1, size.height/480) : min(1, size.height/760, size.width/1100)
            check(14*s >= 11, "\(n): the smallest text is at least 11 points (\(String(format: "%.1f", 14*s)))")
            check(56*s >= 44 || !phone, "\(n): small buttons are at least 44 points on a phone")
        }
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
