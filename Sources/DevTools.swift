#if os(macOS)
import GameController
import AVFoundation
import AppKit
import SceneKit
import SwiftUI
import ScreenCaptureKit

/// Build and test helpers.
/// `--assets folder` draws portraits, world cards and the icon. `--selftest folder` plays every event without a window.
/// `--tour folder` walks through the real interface with a throwaway save, and photographs its own window.
enum DevTools {
    static func write(_ img: NSImage, _ path: String) {
        let b = NSBitmapImageRep(data: img.tiffRepresentation!)!, jpg = path.hasSuffix("jpg")
        try! b.representation(using: jpg ? .jpeg : .png, properties: jpg ? [.compressionFactor: 0.88] : [:])!.write(to: URL(fileURLWithPath: path))
    }
    private static func studio(_ n: SCNNode, eye: V3, look: V3, fov: CGFloat, size: Int = 0, width: Int = 0, height: Int = 0, back: NSColor = .clear) -> NSImage {
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil), s = SCNScene(), c = SCNNode(); s.background.contents = back; s.rootNode.addChildNode(n)
        s.lightingEnvironment.contents = Shaders(t: Theme.meadow, length: 1).environment(); s.lightingEnvironment.intensity = 1.5
        c.camera = SCNCamera(); c.camera!.fieldOfView = fov; c.camera!.zNear = 0.1; c.simdPosition = eye; c.simdLook(at: look, up: V3(0,1,0), localFront: V3(0,0,-1)); s.rootNode.addChildNode(c)
        let d = SCNNode(); d.light = SCNLight(); d.light!.type = .directional; d.light!.intensity = 900; Toon.setSun(color: .white, intensity: 900); d.simdEulerAngles = V3(-0.7,0.5,0); s.rootNode.addChildNode(d)
        r.scene = s; r.pointOfView = c; Post.attach(r); SCNTransaction.flush(); return r.snapshot(atTime: 0, with: size > 0 ? CGSize(width: size, height: size) : CGSize(width: width, height: height), antialiasingMode: .multisampling4X)
    }
    /// Every racer's faces, in a row: calm, celebrating, sulking, surprised. `--cast folder`
    static func cast(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for r in Racer.all { for (k, (c, s, h)) in ([(0,0,false),(1,0,false),(0,1,false),(0,0,true)] as [(Float, Float, Bool)]).enumerated() { let m = KartModel(r); m.animate(speed: 0, steer: 0, time: 0.4, dt: 0, boosting: false, cheer: c, sulk: s, shock: h); write(studio(m.root, eye: V3(1.6,3.6,7.4), look: V3(0,2.3,0), fov: 34, size: 420), "\(dir)/\(r.id)-\(k).png") } }
    }
    /// Every kart from behind and from the front, parked and boosting. `--karts folder`
    static func karts(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for c in Chassis.all { for (k, (eye, boost)) in ([(V3(3.4,4,-8.2),false),(V3(4.6,3.2,7.6),false),(V3(0,4.4,-9),true)] as [(V3, Bool)]).enumerated() { let m = KartModel(Racer.all[[0,2,4,2,1,5,0,3][c.id]], paint: Paint.all[[2,0,3,3,5,1,6,2][c.id]], chassis: c); for _ in 0..<60 { m.animate(speed: boost ? 50 : 0, steer: 0.1, time: 0.4, dt: 1/60, boosting: boost, cheer: 0) }; write(studio(m.root, eye: eye, look: V3(0,1.6,0), fov: 34, size: 520, back: NSColor(white: 0.5, alpha: 1)), "\(dir)/\(c.id)-\(k).png") } }
    }
    /// Redraws the picture layers of the app icon. Only needed if the racer or kart changes. `--icon "Icon/KittyKart.icon/Assets"`
    static func icon(_ dir: String) {
        let k = KartModel(Racer.all[0]); for _ in 0..<40 { k.animate(speed: 30, steer: 0.25, time: 0.4, dt: 1/60, boosting: false, cheer: 0) }
        write(studio(k.root, eye: V3(4.1,3.1,8), look: V3(0.08,1.78,0), fov: 33.5, size: 1024), "\(dir)/racer.png")
        // A track that sweeps round behind the kart, and the chequered line across it
        func track(_ c: CGContext, _ w: CGFloat) { c.beginPath(); c.move(to: CGPoint(x: -120, y: 150)); c.addCurve(to: CGPoint(x: 905, y: 560), control1: CGPoint(x: 420, y: 90), control2: CGPoint(x: 1010, y: 190)); c.addCurve(to: CGPoint(x: 330, y: 1100), control1: CGPoint(x: 800, y: 930), control2: CGPoint(x: 330, y: 800)); c.setLineWidth(w); c.setLineCap(.butt) }
        write(NSImage(cgImage: drawImage(1024, 1024) { c in c.setStrokeColor(.white); track(c, 300); c.strokePath() }, size: NSSize(width: 1024, height: 1024)), "\(dir)/track.png")
        write(NSImage(cgImage: drawImage(1024, 1024) { c in c.setStrokeColor(.white); track(c, 22); c.setLineDash(phase: 30, lengths: [92, 66]); c.strokePath() }, size: NSSize(width: 1024, height: 1024)), "\(dir)/line.png")
    }
    /// The window you see on opening the download: the app on the left, Applications on the right, and a soft arrow between. 660 by 400 points, at 1x and 2x. `--dmg folder`
    static func dmg(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for k in [1, 2] { let W = 660, H = 400, s = CGFloat(k)
            let img = drawImage(W*k, H*k) { c in
                c.scaleBy(x: s, y: s); c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1) // points, with y down as in Finder
                func col(_ h: Int, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255)/255, green: CGFloat(h >> 8 & 255)/255, blue: CGFloat(h & 255)/255, alpha: a) }
                c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [col(0xFFEAF4), col(0xF1E8FF), col(0xE6EEFF)] as CFArray, locations: [0, 0.55, 1])!, start: .zero, end: CGPoint(x: 0, y: H), options: [])
                // A light sprinkle of the game's bows, hearts and stars, kept clear of the icons, their names and the arrow
                var rng = SeededRNG(11), placed: [CGPoint] = []
                while placed.count < 26 { let p = CGPoint(x: CGFloat.random(in: 18...642, using: &rng), y: CGFloat.random(in: 18...382, using: &rng))
                    let busy = [CGPoint(x: 165, y: 205), CGPoint(x: 495, y: 205)].contains { hypot($0.x - p.x, ($0.y - p.y)*1.1) < 118 } || (p.x > 220 && p.x < 440 && abs(p.y - 190) < 58) || (abs(p.x - 330) < 230 && p.y < 82)
                    guard !busy, !placed.contains(where: { hypot($0.x - p.x, $0.y - p.y) < 58 }) else { continue }; placed.append(p)
                    let size = CGFloat.random(in: 13...24, using: &rng), shape = placed.count % 3, tint = [0xFF9CC9, 0xC9A8FF, 0xFFC4DE, 0xA8C8FF][placed.count % 4]
                    c.saveGState(); c.translateBy(x: p.x, y: p.y); c.rotate(by: CGFloat.random(in: -0.5...0.5, using: &rng)); c.setFillColor(col(tint, 0.45))
                    if shape == 2 { c.addPath(starPath(.zero, size*0.55)) } else { c.addPath(Motif.scaled(shape == 0 ? Motif.bowIcon : Motif.heart, size)) }; c.fillPath(); c.restoreGState() }
                // The arrow: a soft dashed arc from the app to Applications, with a round head
                let from = CGPoint(x: 248, y: 196), to = CGPoint(x: 404, y: 196), top = CGPoint(x: 326, y: 150)
                let arc = CGMutablePath(); arc.move(to: from); arc.addQuadCurve(to: to, control: top)
                c.setLineCap(.round); c.setLineJoin(.round)
                c.setStrokeColor(col(0xFFFFFF, 0.9)); c.setLineWidth(13); c.addPath(arc); c.strokePath()
                c.setStrokeColor(col(0xFF6FAE)); c.setLineWidth(7); c.setLineDash(phase: 0, lengths: [0.1, 15]); c.addPath(arc); c.strokePath(); c.setLineDash(phase: 0, lengths: [])
                let dir = atan2(to.y - top.y, to.x - top.x), head = CGMutablePath(); for a in [dir + 2.5, dir - 2.5] { head.move(to: to); head.addLine(to: CGPoint(x: to.x + cos(a)*20, y: to.y + sin(a)*20)) }
                c.setStrokeColor(col(0xFFFFFF, 0.9)); c.setLineWidth(15); c.addPath(head); c.strokePath(); c.setStrokeColor(col(0xFF6FAE)); c.setLineWidth(8); c.addPath(head); c.strokePath()
                // What to do, in the game's rounded type
                let font = NSFont(descriptor: NSFont.systemFont(ofSize: 25, weight: .heavy).fontDescriptor.withDesign(.rounded)!, size: 25)!
                let line = NSAttributedString(string: "Drag Kitty Kart into Applications", attributes: [.font: font, .foregroundColor: NSColor(srgbRed: 0.36, green: 0.2, blue: 0.47, alpha: 1)])
                NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
                line.draw(at: NSPoint(x: 330 - line.size().width/2, y: 34)); NSGraphicsContext.restoreGraphicsState()
            }
            write(NSImage(cgImage: img, size: NSSize(width: W, height: H)), "\(dir)/background\(k == 2 ? "@2x" : "").png") }
    }
    /// The player's view early in the first lap and through the last one, a puddle, and a rival right at the camera. `--moments folder`
    static func moments(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); var now = 0.0
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[[0,4,2,5,3][t.id]], paint: Paint.all[[0,2,3,5,6][t.id]], trail: Trail.all[0], sound: nil), L = w.track.length; r.scene = g.scene; r.pointOfView = g.rig.camera; g.autopilot = true; g.setPlayer(g.player.racer, Paint.all[[0,2,3,5,6][t.id]], Trail.all[0], chassis: Chassis.all[[0,4,3,5,6][t.id]])
            func step(_ n: Int, draw: Bool = false) { for _ in 0..<n { g.update(1/60); now += 1/60; if draw { SCNTransaction.flush(); r.update(atTime: now) } } }
            func shot(_ n: String) { step(30, draw: true); write(r.snapshot(atTime: now, with: CGSize(width: 960, height: 600), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(n).jpg") }
            g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); step(240); while g.player.s < L*0.16 { step(1) }; shot("a-early"); g.skipToLastLap(); for (n, u) in [("b-last", Float(0.3)), ("c-last", 0.62), ("d-last", 0.86)] { var k = 0; while g.player.s < L*(2 + u) && k < 6000 { step(1); k += 1 }; shot(n) }
            if let p = w.track.puddles.first { g.start(EventSpec(world: t.id, kind: .trial), on: w, ghost: []); step(240); let k = g.player; k.s = p.s - 24; k.pos = w.track.position(k.s, lateral: p.lat); k.lateral = p.lat; k.heading = w.track.heading(k.s); k.speed = 34; g.autopilot = false; g.press(.up); step(22, draw: true); var n = 0; while k.wet <= 0 && n < 60 { step(1, draw: true); n += 1 }; step(7, draw: true); write(r.snapshot(atTime: now, with: CGSize(width: 960, height: 600), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-e-puddle.jpg"); g.release(.up); g.autopilot = true }
            g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); step(420); let k = g.karts.first { $0 !== g.player }!; for _ in 0..<24 { k.s = g.player.s - 4.2; k.lateral = g.player.lateral + 1; k.pos = w.track.position(k.s, lateral: k.lateral); k.heading = g.player.heading; k.speed = g.player.speed; step(1, draw: true) }; write(r.snapshot(atTime: now, with: CGSize(width: 960, height: 600), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-f-close.jpg")
        }
    }
    static func assets(_ dir: String) {
        for r in Racer.all { let tall = r.species == .melody || r.species == .kuromi; let m = KartModel(r); m.animate(speed: 30, steer: 0, time: 0.4, dt: 0, boosting: false, cheer: 0); m.head.simdPosition = .zero; write(studio(m.head, eye: V3(1.2,0.35,6.2), look: V3(0,tall ? 0.52 : 0.25,0), fov: tall ? 33 : 28, size: 256), "\(dir)/racer-\(r.id).png") }
        for l in Look.every { Toon.setLook(l); let x = l.id == 0 ? "" : "~\(l.id)" // karts, coins and worlds in every look
            for c in Chassis.all { let m = KartModel(Racer.all[0], paint: Paint.all[[2,0,4,3,5,1,6,2][c.id]], chassis: c); for _ in 0..<60 { m.animate(speed: 0, steer: 0, time: 0.4, dt: 1/60, boosting: false, cheer: 0) }; m.driver.isHidden = true; write(studio(m.root, eye: V3(6.4,4,7.2), look: V3(0,[0.75,1.3,1.2,0.9,0.8,1.7,0.75,1.2][c.id],0), fov: [30,30,28,30,33,34,30,31][c.id], size: 256), "\(dir)/kart-\(c.id)\(x).png") }
            let coin = Game.coinNode(); coin.simdEulerAngles.y = 0.45; write(studio(coin, eye: V3(0,0.2,4), look: .zero, fov: 25, size: 128), "\(dir)/coin\(x).png")
            let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
            for t in Theme.all {
                let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; g.player.model.root.isHidden = true; w.update(time: 20, camera: .zero)
                let s = w.track.length*[Float(0.93),0.49,0.76,0.4,0.18][t.id], c = g.rig.camera; c.simdPosition = w.track.position(s, lateral: -3, up: 9); c.simdLook(at: w.track.position(s + 45, up: 5), up: V3(0,1,0), localFront: V3(0,0,-1)); w.update(time: 20, camera: c.simdPosition); SCNTransaction.flush()
                write(r.snapshot(atTime: 1, with: CGSize(width: 640, height: 360), antialiasingMode: .multisampling4X), "\(dir)/world-\(t.id)\(x).jpg")
            }
        }
        Toon.setLook(Look.all[0])
    }

    /// The same scenes in every look, side by side, to keep the looks distinct: `--looks folder [world]`. A racer, karts, coins and scenery in every world,
    /// then one sheet a world with every look on it.
    static func looks(_ dir: String, only: Int? = nil) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); Post.attach(r); let W = 960, H = 600
        func paper(_ i: NSImage, _ l: Look) -> NSImage { guard l.paper > 0 else { return i }; let o = NSImage(size: i.size); o.lockFocus(); i.draw(at: .zero, from: .zero, operation: .copy, fraction: 1); NSColor(srgbRed: 0.96, green: 0.9, blue: 0.8, alpha: 0.1).setFill(); NSRect(origin: .zero, size: i.size).fill(using: .sourceOver)
            let g = Paper.grainImage; var y: CGFloat = 0; while y < i.size.height { var x: CGFloat = 0; while x < i.size.width { g.draw(at: NSPoint(x: x, y: y), from: .zero, operation: .sourceOver, fraction: CGFloat(l.paper)); x += g.size.width }; y += g.size.height }; o.unlockFocus(); return o }
        let worlds = Theme.all.filter { only == nil || only == $0.id }; var shots: [Int: [NSImage]] = [:]
        for l in Look.every { Toon.setLook(l)
            for t in worlds {
                let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[2], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; Post.refresh()
                let f: Float = [0.27, 0.62, 0.52, 0.03, 0.4][t.id]
                g.park(); g.update(1/60); let c = g.rig.camera; c.camera!.fieldOfView = 58
                let k = g.player; let s = w.track.length*f; k.s = s; k.pos = w.track.position(s, lateral: 1); k.heading = w.track.heading(s); g.update(1/60)
                c.simdPosition = w.track.position(s - 9, lateral: -2.5, up: 3.6); c.simdLook(at: w.track.position(s + 14, lateral: 1, up: 1.2), up: V3(0,1,0), localFront: V3(0,0,-1)); w.update(time: 20, camera: c.simdPosition); SCNTransaction.flush()
                let i = paper(r.snapshot(atTime: 1, with: CGSize(width: W, height: H), antialiasingMode: .multisampling4X), l); write(i, "\(dir)/\(l.id)-world\(t.id).jpg"); shots[t.id, default: []].append(i)
            }
            let m = KartModel(Racer.all[0], paint: Paint.all[2], chassis: Chassis.all[0]); for _ in 0..<60 { m.animate(speed: 0, steer: 0, time: 0.4, dt: 1/60, boosting: false, cheer: 0) }
            write(paper(studio(m.root, eye: V3(6.4,4,7.2), look: V3(0,1.2,0), fov: 34, size: 600, back: NSColor(srgbRed: 0.55, green: 0.62, blue: 0.75, alpha: 1)), l), "\(dir)/\(l.id)-kart.jpg")
        }
        for (t, list) in shots { let cols = 3, sw = W/2, sh = H/2, rows = (list.count + cols - 1)/cols // every look of one world, named, on one sheet
            let sheet = NSImage(size: NSSize(width: sw*cols, height: sh*rows)); sheet.lockFocus(); NSColor.black.setFill(); NSRect(origin: .zero, size: sheet.size).fill()
            for (k, i) in list.enumerated() { let x = (k % cols)*sw, y = (rows - 1 - k/cols)*sh; i.draw(in: NSRect(x: x, y: y, width: sw, height: sh))
                let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .bold), .foregroundColor: NSColor.white, .backgroundColor: NSColor(white: 0, alpha: 0.55)]
                NSAttributedString(string: " \(Look.every[k].name) ", attributes: a).draw(at: NSPoint(x: x + 8, y: y + 8)) }
            sheet.unlockFocus(); write(sheet, "\(dir)/sheet-world\(t).jpg") }
        Toon.setLook(Look.all[0])
    }

    /// The README's pictures, in the default look: a view of each world, the seven karts, and the logo. `--readme docs [world]`
    /// With a world number, it shoots that world from 20 places round the track instead, to choose a view from.
    @MainActor static func readme(_ dir: String, pick: Int?, at chosen: [Float] = [0.95, 0.5, 0.15, 0.35, 0.7]) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); Toon.setLook(Look.all[0])
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil), names = ["strawberry-meadow", "mochi-bay", "lantern-garden", "aurora-peak", "stardust-skyway"]
        for t in Theme.all.indices where pick == nil || pick == t {
            let w = World(Theme.all[t]), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera
            g.park(); g.update(1/60); g.player.model.root.isHidden = true; let c = g.rig.camera; c.camera!.fieldOfView = 60; c.camera!.wantsDepthOfField = false
            for f in pick == nil ? [chosen[t]] : Array(stride(from: Float(0), to: 1, by: 0.05)) {
                let s = w.track.length*f; c.simdPosition = w.track.position(s - 10, lateral: -1.5, up: 3.2); c.simdLook(at: w.track.position(s + 22, lateral: 0.5, up: 1.6), up: V3(0,1,0), localFront: V3(0,0,-1))
                w.update(time: 20, camera: c.simdPosition); SCNTransaction.flush(); let big = pick == nil
                write(r.snapshot(atTime: 1, with: big ? CGSize(width: 1280, height: 720) : CGSize(width: 480, height: 270), antialiasingMode: .multisampling4X), big ? "\(dir)/\(names[t]).jpg" : "\(dir)/\(t)-\(String(format: "%02d", Int(f*100))).jpg")
            }
        }
        guard pick == nil else { return }
        // The karts, empty, in two rows of four on a soft pink to lilac ground
        let all = SCNNode(), paints = [2, 0, 4, 3, 5, 1, 6, 2]
        for (i, c) in Chassis.all.enumerated() { let m = KartModel(Racer.all[0], paint: Paint.all[paints[i]], chassis: c); for _ in 0..<60 { m.animate(speed: 0, steer: 0, time: 0.4, dt: 1/60, boosting: false, cheer: 0) }; m.driver.isHidden = true
            let row = i < 4 ? 0 : 1, col = Float(i % 4) - 1.5; let h = SCNNode(); h.simdPosition = V3(col*8.2, 0, Float(row)*9 - 4.5); h.simdEulerAngles = V3(0, 0.6, 0); h.addChildNode(m.root); all.addChildNode(h) }
        let shot = studio(all, eye: V3(0, 17, 29), look: V3(0, 0.2, 0.6), fov: 33, width: 1280, height: 720)
        let px = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 720, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: px) // exactly 1280x720, not doubled for the screen
        NSGradient(starting: NSColor(srgbRed: 1, green: 0.88, blue: 0.93, alpha: 1), ending: NSColor(srgbRed: 0.86, green: 0.82, blue: 1, alpha: 1))!.draw(in: NSRect(x: 0, y: 0, width: 1280, height: 720), angle: -90)
        shot.draw(in: NSRect(x: 0, y: 0, width: 1280, height: 720)); NSGraphicsContext.restoreGraphicsState()
        try! px.representation(using: .jpeg, properties: [.compressionFactor: 0.88])!.write(to: URL(fileURLWithPath: "\(dir)/karts.jpg"))
        // The logo, in Hello Kitty's colours like the home screen
        let k = Racer.all[0], logo = ImageRenderer(content: Logo(tint: Color(hex: k.tint), tint2: Color(hex: k.tint2), width: 400)); logo.scale = 2
        if let i = logo.nsImage { write(i, "\(dir)/logo.png") }
    }

    /// Drawing-like loops on the 0 to 1 canvas, for the tests: what a hand might draw, and what must be refused.
    static func shape(_ kind: String) -> [SIMD2<Float>] {
        func ring(_ n: Int, _ f: (Float) -> SIMD2<Float>) -> [SIMD2<Float>] { (0..<n).map { f(Float($0)/Float(n)*2 * .pi) } }
        switch kind {
        case "circle": return ring(90) { SIMD2(0.5 + 0.38*cos($0), 0.5 + 0.38*sin($0)) } + (0..<5).map { k in let a = Float(k)/90*2 * .pi; return SIMD2(0.5 + 0.38*cos(a), 0.5 + 0.38*sin(a)) } // runs a little past the start, like a hand does
        case "figure8": return ring(120) { SIMD2(0.5 + 0.4*sin($0), 0.5 + 0.28*sin(2*$0)) }
        case "tiny": return ring(40) { SIMD2(0.5 + 0.05*cos($0), 0.5 + 0.05*sin($0)) }
        case "jagged": return (0..<90).map { k in let a = Float(k)/90*2 * .pi, r: Float = 0.36 + (k % 2 == 0 ? 0.025 : -0.025); return SIMD2(0.5 + r*cos(a), 0.5 + r*sin(a)) }
        case "bean": return ring(110) { a in let r = 0.32 + 0.08*cos(2*a) + 0.05*sin(3*a); return SIMD2(0.5 + r*cos(a), 0.5 + r*0.85*sin(a)) }
        case "squiggle": return ring(140) { a in let r = 0.33 + 0.06*sin(4*a) + 0.03*cos(a); return SIMD2(0.5 + r*cos(a)*1.1, 0.5 + r*0.8*sin(a)) }
        default: return []
        }
    }

    /// Down the straightest 360 m of a world's track, 9 s from 38 m/s with no Space boosting: how far a kart gets steering straight down it,
    /// and wiggling down it in drifts held as straight as it can steer them, letting go at the big burst. Also the bursts it earned,
    /// and the widest it strayed from the middle, so a run that only scraped the walls shows.
    /// `ways` are how wide the wiggle swings (radians each side) and which burst it lets go at; the best of them counts.
    static func snaking(_ world: Int, ways: [(swing: Float, upTo: Float)] = [(0.14, Drift.pink), (0.25, Drift.pink), (0.2, Drift.blue), (0.3, Drift.blue), (0.4, Drift.blue)]) -> (plain: Float, snake: Float, bursts: Int, wide: Float) {
        let w = World(Theme.all[world]), k = w.track, L = k.length; var at: Float = 0, least = Float.infinity
        for i in 0..<240 { let s0 = L*Float(i)/240, m = stride(from: 0, to: 360, by: 6).map { abs(k.bend(s0 + Float($0))) }.max()!; if m < least { least = m; at = s0 } }
        func go(_ snake: Bool, swing: Float = 0, upTo: Float = Drift.pink) -> (Float, Int, Float) {
            let g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.start(EventSpec(world: world, kind: .trial), on: w, ghost: [])
            for _ in 0..<Int(4.2*60) { g.update(1/60) } // through the countdown, standing still
            let p = g.player; p.s = at; p.lateral = 0; p.pos = k.position(at); p.heading = k.heading(at); p.speed = 38; p.grounded = true; p.boost = 0; p.tank = 0; p.driftDir = 0; p.driftTime = 0
            var last = p.s, gone: Float = 0, dir: Float = 1, bursts = 0, wide: Float = 0, held: Float = 0
            for _ in 0..<Int(9*60) {
                // A drift can't run quite straight, so a good wiggler angles away first and lets each drift arc back across: it aims a little
                // to the outside as a drift starts, sweeping to the inside by the time it lets go, and keeps to the middle of the road
                let e = wrapAngle(p.heading - k.heading(p.s)), side = p.driftDir != 0 ? p.driftDir : dir, sweep: Float = p.driftDir == 0 ? -1 : min(1, p.driftTime/upTo)*2 - 1
                let aim: Float = snake ? side*swing*sweep : 0, want = clamp(-2.2*(e - aim) + 0.12*p.lateral, -1.8, 1.8)
                if !snake { g.axes(steer: clamp(want/1.5, -1, 1), gas: 1) }
                else if p.driftDir == 0 { held -= 1/60; if p.grounded && held <= 0 && abs(e - aim) < 0.03 { g.axes(steer: dir*0.35, gas: 1); g.press(.drift) } else { g.release(.drift); g.axes(steer: clamp(want/1.5, -1, 1), gas: 1) } }
                else if !p.grounded { g.axes(steer: dir*0.35, gas: 1) }
                else { g.axes(steer: p.driftDir*Drift.steer(for: want*p.driftDir, road: k.bend(p.s)*p.speed*p.driftDir), gas: 1); if p.driftTime >= upTo + 0.02 || (p.driftTime < Drift.blue && p.chargeRate < 0.05 && p.s != last) { g.release(.drift); dir = -p.driftDir; held = 0.15 } }
                let was = p.boost, drifting = p.driftDir != 0 && p.driftTime > Drift.blue - 0.03; g.update(1/60); if p.boost > was + 0.5 { if drifting && p.driftDir == 0 { bursts += 1 } else { p.boost = was } } // only what drifting earns counts: a pad or a ramp on the way would pay whoever happened to cross it
                var d = p.s - last; if d < -L/2 { d += L }; if d > L/2 { d -= L }; gone += d; last = p.s; wide = max(wide, abs(p.lateral)) }
            return (gone, bursts, wide) }
        let a = go(false), b = ways.map { go(true, swing: $0.swing, upTo: $0.upTo) }.max { $0.0 < $1.0 }!; return (a.0, b.0, b.1, b.2)
    }

    /// Fits drawing-like loops to every world and checks them: `--tracks`. The ones that fit get whole worlds built round them,
    /// with scenery clear of the road, residents off it, and three laps raced on autopilot.
    static func tracks(_ per: Int) {
        let l = Maker.limits; print("limits: corner \(l.curve), slope \(l.slope), length \(l.length)")
        for t in Theme.all { print("  \(t.name): own track \(Maker.check(Track(t)).map(\.text).joined(separator: ", "))") }
        var fails = 0
        for (kind, want) in [("circle", true), ("jagged", true), ("bean", true), ("squiggle", true), ("figure8", false), ("tiny", false)] {
            for world in Theme.all.indices { let t0 = Date(), r = Fit.theme(shape(kind), world: world), took = Date().timeIntervalSince(t0)
                guard case .success(let t) = r else { if case .failure(let p) = r { print("  \(want ? "no  " : "ok  ") \(kind) in \(Theme.all[world].name): \(p.text) (\(String(format: "%.2f", took)) s)") }; continue }
                if !want { fails += 1; print("  FAIL \(kind) in \(Theme.all[world].name) should have been refused"); continue }
                let w = World(t), (blocked, _) = roadBlocked(w), housed = w.life.residents.allSatisfy { w.track.terrain($0.home.x, $0.home.z).distance > w.track.half + 2 }
                let g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.start(EventSpec(world: world, kind: .race), on: w, ghost: []); g.autopilot = true
                var n = 0; while g.phase != .finished && n < 60*240 { g.update(1/60); n += 1 }
                let slowest = g.karts.map { $0.s/w.track.length }.min()!, ok = blocked == 0 && housed && g.phase == .finished && slowest > 2.4
                if !ok { fails += 1 }
                print("  \(ok ? "ok  " : "FAIL") \(kind) in \(Theme.all[world].name): fitted in \(String(format: "%.2f", took)) s, \(Int(w.track.length)) m, \(w.track.ramps.count) jumps, \(w.track.pads.count) pads, \(blocked) in the road, residents \(housed ? "off" : "ON") the road, 3 laps in \(timeText(Float(n)/60)), last kart \(String(format: "%.2f", slowest)) laps")
            }
            if want && !Theme.all.indices.contains(where: { if case .success = Fit.theme(shape(kind), world: $0) { return true }; return false }) { fails += 1; print("  FAIL \(kind) fits no world") }
        }
        print(fails == 0 ? "ALL PASS" : "\(fails) FAILED")
    }

    /// Points of scenery standing in the road, at kart height, and one of them.
    static func roadBlocked(_ w: World) -> (Int, V3) {
        let k = w.track, t = w.theme; var deck: [SIMD2<Int32>: Float] = [:]; func cell(_ x: Float, _ z: Float) -> SIMD2<Int32> { SIMD2(Int32(floor(x)), Int32(floor(z))) }
            var q: Float = 0; while q < k.length { var l = 1 - k.half; while l <= k.half - 1 { let p = k.position(q, lateral: l); if t.hasGround || deck[cell(p.x, p.z)] == nil { deck[cell(p.x, p.z)] = p.y }; l += 0.5 }; q += 0.5 }
            var blocked = 0; let heights = Float(2.2)...6.2; var first = V3.zero
            w.root.enumerateHierarchy { n, stop in guard let g = n.geometry, g.materials.first === w.leafMat, n.parent === w.root, let src = g.sources(for: .vertex).first else { return }; let m = n.simdWorldTransform
                src.data.withUnsafeBytes { b in for i in stride(from: 0, to: src.vectorCount, by: 2) { let v = b.loadUnaligned(fromByteOffset: src.dataOffset + i*src.dataStride, as: V3.self), p = m*V4(v, 1); if let y = deck[cell(p.x, p.z)], heights.contains(p.y - y) { blocked += 1; first = V3(p.x, p.y - y, p.z) } } } }
        return (blocked, first)
    }

    static func selftest(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        var fails = 0, done: Outcome?, now = 0.0; let dt: Float = 1/60, r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        func check(_ ok: Bool, _ s: String) { print(ok ? "PASS" : "FAIL", s); if !ok { fails += 1 } }
        do { // tilt steering's sums, which the iPhone uses
            let deg = Double.pi/180
            check(Tilt.level(Tilt.angle(gx: -1, gy: 0)!) == .pi && Tilt.level(Tilt.angle(gx: 1, gy: 0.05)!) == 0, "tilt: level is straight, whichever way round the phone is held"); check(Tilt.angle(gx: 0.1, gy: 0.1) == nil && Tilt.angle(gx: -1, gy: 0) != nil, "tilt: a phone lying flat steers nothing")
            check(abs(Tilt.turn(179*deg, from: -179*deg) + 2*deg) < 1e-9, "tilt: the turn wraps round a half-turn")
            check(Tilt.steer(turn: 1.2*deg, sensitivity: 0.5, clockwise: 1) == 0, "tilt: a small dead zone")
            check(Tilt.steer(turn: 15*deg, sensitivity: 0.5, clockwise: 1) < 0 && Tilt.steer(turn: 15*deg, sensitivity: 0.5, clockwise: -1) > 0, "tilt: clockwise steers right, whichever way round it's held")
            check(Tilt.steer(turn: -24*deg, sensitivity: 0, clockwise: 1) > 0.999 && Tilt.steer(turn: 10*deg, sensitivity: 1, clockwise: 1) < -0.999, "tilt: full lock at 24° gentle, 10° sharp")
            check(Tilt.steer(turn: 10*deg, sensitivity: 1, clockwise: 1) < Tilt.steer(turn: 10*deg, sensitivity: 0, clockwise: 1), "tilt: sharper steers more for the same turn")
            let m = stride(from: 0.0, through: 40, by: 1).map { -Tilt.steer(turn: $0*deg, sensitivity: 0.5, clockwise: 1) }; check(zip(m, m.dropFirst()).allSatisfy { $0 <= $1 } && m[6] > 0.2 && m[17] > 0.999, "tilt: a small turn already steers, full lock by 17°, never stepping back")
        }
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; g.onEvent = { if case .finished(let o, _) = $0 { done = o } }
            func run(_ s: Float, until: () -> Bool = { false }) { for _ in 0..<Int(s/dt) { if until() { return }; g.update(dt); now += Double(dt) } }
            func pump() { let t0 = Date(); while done == nil && Date().timeIntervalSince(t0) < 3 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) } }
            func shot(_ n: String) { for _ in 0..<24 { g.update(dt); now += Double(dt); SCNTransaction.flush(); r.update(atTime: now) }; write(r.snapshot(atTime: now, with: CGSize(width: 1280, height: 800), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(n).jpg") }
            if t.id == 0 { // driving by hand
                do { // steering assist: hold full left down a straight, with it and without, and see how far off the road each gets
                    func wide(_ on: Bool) -> Float { g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); g.steerAssist = on; run(3.9); g.press(.up); run(1) { g.phase == .racing }; run(1.2); g.press(.left); var most: Float = 0; run(2.5) { most = max(most, abs(g.player.lateral)); return false }; g.releaseAll(); return most }
                    let off = wide(false), on = wide(true), edge = w.track.half; g.steerAssist = false
                    check(off > edge && on < off - 1.5, "steering assist keeps the kart nearer the road (\(String(format: "%.1f", off)) → \(String(format: "%.1f", on)) from the middle; the edge is \(String(format: "%.1f", edge)))")
                }
                g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); run(3.9); g.press(.up); run(1) { g.phase == .racing }; check(g.tally.launches == 1, "rocket start"); run(2.2)
                var h = g.player.heading; g.press(.right); run(0.3); g.release(.right); check(wrapAngle(g.player.heading - h) < -0.1, "right turns right"); h = g.player.heading; g.press(.left); run(0.4); check(wrapAngle(g.player.heading - h) > 0.1, "left turns left")
                let t0 = g.player.tank; var spun = false; g.press(.drift); run(0.7) { spun = spun || g.player.trick > 0; return false }; check(g.player.driftDir == 1 && g.player.tank > t0, "Shift drifts and fills the tank"); check(!spun, "the hop into a drift is not a trick spin"); run(2) { g.player.driftLevel > 1 }; g.release(.drift); run(0.5) { g.player.boost > 0.3 }; check(g.player.boost > 0.3, "letting go of a drift boosts"); g.release(.left); run(1)
                run(3) { g.player.boost <= 0 }; g.player.tank = 1; g.press(.boost); run(0.6); check(g.player.boost > 0 && g.player.tank < 0.9, "Space boosts and drains the tank"); g.release(.boost); run(0.3)
                do { g.player.stun = 0; g.player.shield = 9 /* a rival's yarn would end the boost */; g.player.tank = 1; g.player.boost = 1.2; g.press(.boost); var gap = false; run(0.9) { gap = gap || g.player.boost <= 0; return false }; check(g.player.tank > 0.99, "holding boost through a drift's burst keeps the tank for after it")
                    run(0.6) { gap = gap || g.player.boost <= 0; return false }; check(!gap && g.player.tank < 0.9, "and takes over as the burst ends, without a gap"); g.release(.boost) }
                for q in Gift.allCases { g.player.shield = 0; g.player.magnet = 0; g.player.tank = 0; g.open(q, g.player); check(q == .turbo ? g.player.tank == 1 : q == .shield ? g.player.shield > 0 : q == .magnet ? g.player.magnet > 0 : true, "gift \(q)") }
                let ramp = w.track.ramps[0]; g.releaseAll(); g.player.stun = 0; g.player.boost = 0; let tr = g.tally.tricks; g.player.s = ramp.s - 24; g.player.pos = w.track.position(ramp.s - 24, lateral: ramp.lat); g.player.heading = w.track.heading(ramp.s - 24); g.player.speed = 38; g.player.grounded = true; g.press(.up); run(3) { !g.player.grounded && g.player.air > 0.2 }; check(!g.player.grounded, "ramps launch you"); g.press(.drift); run(2) { g.player.grounded }; run(0.05); check(g.tally.tricks == tr + 1, "Shift in the air is a trick"); g.releaseAll()
                do { let k = w.track, L = k.length; var down: Float = 0, at: Float = 0 // the hop into a drift, down the steepest hill, earns no trick and no jump bonus
                    for i in 0..<Int(L/2) { let s = Float(i)*2, drop = k.position(s).y - k.position(s + 12).y; if drop > down && k.ramps.allSatisfy({ abs($0.s - s) > 30 }) { down = drop; at = s } }
                    for x in g.gifts { x.hidden = 99 } /* a turbo gift would fill the tank */; g.releaseAll(); let p = g.player; p.stun = 0; p.boost = 0; p.driftDir = 0; p.s = at - 3; p.pos = k.position(at - 3); p.lateral = 0; p.heading = k.heading(at - 3); p.speed = 34; p.grounded = true; p.vy = 0; p.tank = 0.3; let tr = g.tally.tricks
                    var air: Float = 0, hopped = false; g.press(.up); g.press(.left); g.press(.drift); run(0.9) { if g.player.hop { hopped = true; air = max(air, g.player.air) }; return false }; g.releaseAll()
                    check(hopped && air > 0.35 && g.tally.tricks == tr && g.player.tank < 0.3 + 0.9*0.29 + 0.01, "a drift hop down a hill earns nothing for landing (in the air \(String(format: "%.2f", air)) s, \(g.tally.tricks - tr) tricks, tank \(String(format: "%.2f", g.player.tank)))") }
                do { for x in g.gifts { x.hidden = 99 }; let p = g.player // boosting and drifting together: the tank only goes down; tapping Space costs what holding it does; steering into a drift charges it faster
                    func ready(_ tank: Float) { g.releaseAll(); run(0.1); p.stun = 0; p.boost = 0; p.afterBurn = 0; p.driftDir = 0; p.driftTime = 0; p.s = 40; p.pos = w.track.position(40); p.lateral = 0; p.heading = w.track.heading(40); p.speed = 30; p.grounded = true; p.vy = 0; p.tank = tank }
                    ready(0.6); g.press(.up); g.press(.left); g.press(.drift); g.press(.boost); var rose = false, last = p.tank; run(0.8) { rose = rose || p.tank > last + 0.03; last = p.tank; return false }
                    check(!rose && p.driftDir != 0 && p.tank < 0.35, "drifting while boosting doesn't fill the tank: it only goes down (\(String(format: "%.2f", p.tank)) left)")
                    var cost: [Float] = []; for tap in [false, true] { ready(1); g.press(.up); var boosted: Float = 0; for i in 0..<60 { if !tap || i % 4 < 2 { g.press(.boost) } else { g.release(.boost) }; run(dt); if p.boost > 0 { boosted += dt } }; g.releaseAll(); run(0.3); cost.append((1 - p.tank)/max(boosted, 0.01)) }
                    check(cost[1] > cost[0]*0.85, "tapping Space costs what holding it does (\(String(format: "%.2f", cost[0])) a second held, \(String(format: "%.2f", cost[1])) tapped)")
                    var charge: [Float] = []; for into in [true, false] { ready(0.3); g.press(.up); g.press(.left); g.press(.drift); run(0.12); if !into { g.release(.left); g.axes(steer: -0.4, gas: 0) }; run(0.5); charge.append(p.driftTime); g.axes(steer: 0, gas: 0) }
                    check(charge[0] > charge[1]*1.8, "steering into a drift charges it faster than steering out (\(String(format: "%.2f", charge[0])) against \(String(format: "%.2f", charge[1])))"); g.releaseAll() }
                do { let p = g.player, k = w.track // Shift and Space held together: the kart goes where the arrows say, and follows the road when they're let go
                    var at: Float = 40, least = Float.infinity; for i in 0..<120 { let s0 = k.length*Float(i)/120, m = stride(from: 0, to: 110, by: 5).map { abs(k.bend(s0 + Float($0))) }.max()!; if m < least { least = m; at = s0 } }
                    func ready(_ s: Float) { g.releaseAll(); run(0.1); for x in g.gifts { x.hidden = 99 }; p.stun = 0; p.shield = 9; p.boost = 0; p.afterBurn = 0; p.driftDir = 0; p.driftTime = 0; p.steer = 0; p.s = s; p.pos = k.position(s); p.lateral = 0; p.heading = k.heading(s); p.speed = 34; p.grounded = true; p.vy = 0; p.tank = 1; p.knock = .zero; g.press(.up); g.press(.drift); g.press(.boost) }
                    func off() -> Float { abs(wrapAngle(p.heading - k.heading(p.s))) }
                    ready(at); g.press(.left); run(0.1); g.release(.left); run(1.2); check(p.driftDir == 0 && off() < 0.35 && abs(p.lateral) < k.half, "Shift and Space held, an arrow tapped on a straight: the kart carries on down the road (\(String(format: "%.2f", off())) rad off it)")
                    for (a, b, d) in [(Key.left, Key.right, Float(1)), (.right, .left, -1)] { ready(at); g.press(a); run(0.45); let one = p.driftDir == d && p.boost > 0; g.release(a); g.press(b); let h = p.heading; run(0.2); let turns = (p.heading - h)*d < 0; run(0.5); check(one && turns && p.driftDir == -d && p.boost > 0, "Shift and Space held: \(a) then \(b) drifts one way, then the other, boosting throughout") }
                    var sharp: Float = 0, most: Float = 0; for i in 0..<Int(k.length/4) { let s = Float(i)*4, m = stride(from: 0, to: 40, by: 5).map { k.bend(s + Float($0)) }.min()!; if m > most && k.ramps.allSatisfy({ abs($0.s - s) > 60 }) { most = m; sharp = s } }
                    ready(sharp); g.press(.left); run(0.3); g.release(.left); run(0.6); check(p.driftDir == 1 && abs(p.lateral) < k.half, "in a bend, a drift holds its line with the arrow let go (\(String(format: "%.1f", p.lateral)) from the middle)"); g.releaseAll(); p.shield = 0 }
                for off: Float in [-0.3, 0.6] { var sink: Float = 0, jolt: Float = 0, lastRoll = g.player.roll; let edge = ramp.lat + Track.rampHalf + off // half on a ramp: no sinking into it, no shaking
                    g.player.stun = 0; g.player.s = ramp.s - 6; g.player.pos = w.track.position(ramp.s - 6, lateral: edge); g.player.heading = w.track.heading(ramp.s - 6); g.player.speed = 12; g.player.grounded = true; g.press(.up)
                    run(1.0) { let k = g.player, r = Track.right(w.track.tangent(k.s)); if k.grounded { for x: Float in [-1.1, 1.1] { let q = k.pos + r*x; let (qs, ql) = w.track.project(q, near: k.s); sink = max(sink, w.track.ground(qs, ql) - k.pos.y) } }; jolt = max(jolt, abs(k.roll - lastRoll)); lastRoll = k.roll; return false }
                    g.releaseAll(); check(sink < 0.35 && jolt < 0.06, "half on a ramp (\(off < 0 ? "middle on" : "middle off")), a kart rides on it smoothly (sinks \(String(format: "%.2f", sink)), roll step \(String(format: "%.3f", jolt)))") }
                g.setPaused(true); let rt = g.raceTime; run(1); check(g.raceTime == rt, "pause stops the clock"); g.setPaused(false)
            }
            if t.id == 0 { // confetti from a win doesn't follow you into the next race; on Expert nobody waits
                g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); run(5); let bare = g.player.model.root.childNodes.count; g.finishNow(place: 0); let thrown = g.player.model.root.childNodes.count > bare; pump(); done = nil
                g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); check(thrown && g.player.model.root.childNodes.count == bare, "a win's confetti is gone when the next race starts")
                var pace: [Float] = []; for r in FreeRace.Rivals.allCases where r != .off { var f = FreeRace(); f.rivals = r; g.start(EventSpec(world: 0, kind: .free, free: f), on: w, ghost: []); let v = g.karts.filter { $0 !== g.player }.map(\.skill); pace.append(v.reduce(0, +)/Float(v.count)) }
                check(pace.count == 4 && zip(pace, pace.dropFirst()).allSatisfy { $0 < $1 }, "Free race's rivals get better from Gentle to Expert (\(pace.map { String(format: "%.2f", $0) }.joined(separator: ", ")))") }
            g.autopilot = true; var places: [Int] = [], times: [Float] = []
            for k in 0..<3 { g.pilot = k == 2 ? .casual : .skilled; done = nil; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); run(5) { g.phase == .racing }; var low: Float = 0
                if k == 0 { for (n, s) in [("a",Float(7)),("b",12),("c",13)] { run(s); shot(n) } }
                run(300) { low = min(low, g.player.pos.y - w.track.ground(g.player.s, g.player.lateral)); return g.phase == .finished }; pump(); check(done != nil && low > -0.5, "\(t.name): race \(k + 1) finishes, kart stays above the road"); if let d = done { places.append(d.place! + 1); times.append(d.time!); print("      ", k == 2 ? "casual" : "skilled", d.rows.map { "\(Racer.all[$0.racer].name) \(timeText($0.time ?? 0))" }.joined(separator: ", "), "coins", d.tally.coins) } }; g.pilot = .skilled
            done = nil; g.start(EventSpec(world: t.id, kind: .trial), on: w, ghost: []); run(300) { g.phase == .finished }; pump(); let trial = done?.time ?? 0
            done = nil; g.start(EventSpec(world: t.id, kind: .rush), on: w, ghost: []); run(90) { g.phase == .finished }; pump()
            print("    autopilot places \(places), times \(times.map { timeText($0) }), trial \(timeText(trial)), rush coins \(done?.tally.coins ?? -1), laps \(w.track.length) units")
        }
        var s = Save(); s.fillMissions(); var o = Outcome(spec: EventSpec(world: 0, kind: .race), place: 0, time: 80, tally: Tally(coins: 70), rows: []); s.apply(&o, ghost: [])
        check(o.stars == 3 && o.starBonus == 180 && s.coins == o.total && o.missions.count == 1, "a win pays stars, coins and missions"); check(s.open(EventSpec(world: 0, kind: .rush)) && !s.worldOpen(1), "events unlock in order")
        let back = try! JSONDecoder().decode(Save.self, from: JSONEncoder().encode(s)); check(back.coins == s.coins && back.stars == s.stars, "saves survive a round trip")
        var old = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]; for k in ["muted", "kart", "karts"] { old[k] = nil }
        let kept = try? JSONDecoder().decode(Save.self, from: JSONSerialization.data(withJSONObject: old)); check(kept?.coins == s.coins && kept?.stars == s.stars && kept?.muted == nil, "saves from before mute and the new karts still load")
        let snd = Sound(offline: true), m = AppModel(save: tourSave(), sound: snd, persist: false); check(AppDelegate.keys[46] == .mute && snd.peak(2) > 0.02, "M is mute, and sound starts on")
        do { let mine = m.save.racer, other = Racer.all.first { !m.save.racers.contains($0.id) }!.id; // a locked racer: looking doesn't equip
            m.go(.garage); m.setTab(.racers); m.pick(other); let shown = m.tintRacer; m.go(.home)
            check(shown == other && m.tintRacer == mine, "the garage shows the colours of the racer you're looking at, and home goes back to yours") }
        do { // Free race: the original track with rivals, then drawn tracks: refused shapes, kept ones, a race on one, renaming, deleting, and the save
            func until(_ secs: Double, _ done: () -> Bool) { let t0 = Date(); while !done() && Date().timeIntervalSince(t0) < secs { RunLoop.main.run(until: Date().addingTimeInterval(0.03)) } }
            func race(_ laps: Int) -> Outcome? { var o: Outcome?; let old = m.game.onEvent; m.game.onEvent = { e in if case .finished(let x, _) = e { o = x }; old(e) }
                m.startFree(); until(15) { m.screen == .race }; m.game.update(1/60); m.game.autopilot = true; let t1 = Date()
                while o == nil && Date().timeIntervalSince(t1) < 40 { for _ in 0..<60 { m.game.update(1/60) }; RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
                until(3) { m.screen == .results }; m.game.onEvent = old; m.game.autopilot = false; return o }
            func draw(_ kind: String) { m.openDrawing(); for (i, p) in shape(kind).enumerated() { m.stroke(p, new: i == 0) }; m.finishDrawing(); until(20) { !m.drawBusy } }
            let before = (m.save.stars, m.save.coins, m.save.missions.map(\.progress)); m.curtain = false; m.go(.free); m.game.update(1/60)
            check(m.screen == .free && m.game.shot == .flyby && !m.free.draw, "Free race opens on the original track")
            m.free.laps = 1; m.free.rivals = .gentle; m.showFreePage(.race); let a = race(1)
            check(!m.game.world.theme.drawn && m.game.world.theme.id == m.worldIndex && m.game.karts.count == 6 && a?.laps.count == 1, "a race on the original track, with rivals, gives a lap time")
            check((m.save.stars, m.save.coins, m.save.missions.map(\.progress)) == before, "and stars, coins and missions are untouched")
            m.leaveRace(); until(3) { m.screen == .free && !m.curtain }; m.game.update(1/60); check(m.screen == .free, "leaving goes back to Free race")
            check(m.freePage == .race, "on the page it was started from")
            func tap(_ k: Key) { _ = m.key(k, down: true); _ = m.key(k, down: false) }
            tap(.back); let one = m.freePage; tap(.back); check(one == .track && m.freePage == .world && m.screen == .free, "back goes one page at a time"); tap(.back); check(m.screen == .home, "and from the first page, home")
            m.go(.free); let w0 = m.worldIndex; tap(.right); let moved = m.worldIndex; tap(.left); check(m.worldIndex == w0 && (moved != w0 || m.openWorlds.count == 1) && m.freePage == .world, "left and right move along the worlds")
            tap(.down); tap(.up); check(m.freePage == .world, "up and down never change the page"); tap(.confirm); check(m.freePage == .track && m.screen == .free, "Return goes on to the tracks, not into a race")
            tap(.right); check(m.freeDrawNew, "right of the original is a new drawing"); tap(.confirm); check(m.drawing, "Return on it opens the canvas"); tap(.back); check(!m.drawing && m.freePage == .track, "and Esc closes only the canvas")
            tap(.left); check(!m.free.draw, "left goes back to the original"); tap(.confirm); let l0 = m.free.laps; tap(.right); check(m.freePage == .race && m.free.laps == l0 + 1, "then the laps"); tap(.down); let r0 = m.free.rivals.rawValue; tap(.right); check(m.freeRow == .rivals && m.free.rivals.rawValue == r0 + 1, "and the rivals")
            for _ in 0..<9 { tap(.right) }; check(m.free.rivals == FreeRace.Rivals.allCases.last, "which stop at the end")
            let n0 = m.drawings.count
            draw("figure8"); check(m.drawProblem?.text.contains("crosses") == true && m.drawProblem?.at != nil && m.drawings.count == n0, "a figure 8 is refused, and the crossing is circled")
            draw("tiny"); check(m.drawProblem?.text.contains("bigger") == true && m.drawings.count == n0, "a tiny loop is refused")
            m.clearStrokes(); check(m.strokes.isEmpty && m.drawProblem == nil, "Clear empties the canvas")
            m.stroke(SIMD2(0.2, 0.2), new: true); m.stroke(SIMD2(0.3, 0.2), new: false); m.stroke(SIMD2(0.5, 0.5), new: true); m.undoStroke(); check(m.strokes.count == 1, "Undo takes back the last stroke")
            draw("circle"); check(!m.drawing && m.drawings.count == n0 + 1 && m.drawings.last?.name == "My track 1" && m.free.drawn == m.drawings.last?.id, "a circle becomes My track 1")
            draw("jagged"); check(!m.drawing && m.drawings.last?.name == "My track 2", "a shaky loop is smoothed into My track 2")
            let d = m.drawings.last!; until(20) { m.fit(d.id, m.worldIndex) != .checking }
            check(m.fit(d.id, m.worldIndex) == .fits, "it fits \(m.theme.name)")
            m.free.laps = 2; m.free.rivals = .off; let b = race(2)
            check(m.game.world.theme.drawn && m.game.karts.count == 1 && b?.laps.count == 2 && b!.laps.allSatisfy { $0 > 5 }, "a race on the drawing, alone, gives two lap times")
            check(m.drawings.last?.best(in: m.worldIndex) == b?.laps.min() && m.outcome?.isBest == true, "and keeps its best lap")
            m.leaveRace(); until(3) { m.screen == .free && !m.curtain }
            m.renameDrawing(d.id, "  Loopy  "); check(m.drawings.last?.name == "Loopy", "drawings can be renamed")
            let json = try! JSONEncoder().encode(m.save), back = try? JSONDecoder().decode(Save.self, from: json)
            check(back?.drawn == m.save.drawn && back?.drawn?.count == n0 + 2, "drawings come back from the save, with names and best laps")
            var old = try! JSONSerialization.jsonObject(with: json) as! [String: Any]; old["drawn"] = nil
            let older = try? JSONDecoder().decode(Save.self, from: JSONSerialization.data(withJSONObject: old)); check(older != nil && older?.drawn == nil, "a save from before drawing still loads")
            m.deleteDrawing(d.id); check(m.drawings.count == n0 + 1 && m.free.drawn == m.drawings.last?.id, "deleting a drawing picks another")
            m.save.drawn = nil; m.free = FreeRace(); m.go(.home) }
        do { // popups: the same one twice bounces instead of stacking; moving between events never shakes a card
            m.popups = []; m.handle(.popup("Trick landed", "sparkles")); m.handle(.popup("Trick landed", "sparkles")); m.handle(.popup("Blocked", "shield.fill"))
            check(m.popups.map(\.text) == ["Trick landed", "Blocked"] && m.popups[0].bumps == 1, "a popup that comes again bounces, and doesn't stack")
            RunLoop.main.run(until: Date().addingTimeInterval(1.9)); check(m.popups.isEmpty, "and they go away"); m.popups = []
            m.go(.worlds); let r = m.refused, sh = m.short; m.selectEvent(1); m.selectEvent(2); m.selectEvent(0); check(m.refused == r && m.short == sh, "moving between events shakes nothing"); m.go(.home) }
        do { let song = snd.song; m.go(.worlds); for i in [1, 2, 3, 4, 3, 2, 1, 0, 4, 0] { m.selectWorld(i) }; RunLoop.main.run(until: Date().addingTimeInterval(3)); check(song != nil && snd.song == song, "flipping through worlds leaves the music alone"); m.go(.home) }
        for q in [Screen.home, .worlds, .garage, .race, .results] { for p in q == .race ? [false, true] : [false] { m.screen = q; m.paused = p; let v = (m.save.music, m.save.effects)
            _ = m.key(.mute, down: true); _ = m.key(.mute, down: false); _ = snd.peak(0.4); let quiet = snd.peak(2); let was = m.muted; _ = m.key(.mute, down: true); _ = m.key(.mute, down: false); _ = snd.peak(0.4)
            check(was && quiet < 0.0001 && !m.muted && snd.peak(2) > 0.005 && v == (m.save.music, m.save.effects), "M mutes and unmutes: \(q)\(p ? ", paused" : "")") } }
        m.paused = false; m.setMuted(true); m.save.music = 0.4; m.volumesChanged(); check(!m.muted, "moving a volume slider unmutes")
        do { // Mochi Bay's whale leaps from sea to sea, on drawn tracks too, or stays away; never through the grass
            var leaps: [String] = []
            for kind in ["", "circle", "jagged", "bean", "squiggle"] { guard let t = kind.isEmpty ? Theme.all[1] : try? Fit.theme(shape(kind), world: 1).get() else { continue }; let w = World(t), sea = t.water!
                guard let wh = w.life.whale else { leaps.append("\(kind.isEmpty ? "own" : kind): none"); continue }
                let land = (0...100).filter { k in let u = Float(k)/100, p = wh.from + wh.across*u + V3(0, -8 + 33*(1 - pow(u*2 - 1, 2)), 0), h = w.height(p); return h > sea - 0.5 && p.y < h + 3 }.count
                let wet = [wh.sprays[0], wh.sprays[1]].allSatisfy { w.height($0.simdPosition) < sea - 1.5 }
                leaps.append("\(kind.isEmpty ? "own" : kind): \(String(format: "%.2f", wh.s/w.track.length)) round\(land > 0 ? ", \(land) points in the land" : "")\(wet ? "" : ", splashes on land")"); if kind.isEmpty { check(abs(wh.s/w.track.length - 0.535) < 0.01, "Mochi Bay's own whale still leaps at its bridge") } }
            check(leaps.allSatisfy { !$0.contains("land") } && leaps.count == 5, "Mochi Bay's whale never leaps through land, drawn tracks included (\(leaps.joined(separator: "; ")))") }
        for t in Theme.all { // the showpieces go over the road, never in it
            let w = World(t), k = w.track; let (blocked, first) = roadBlocked(w)
            check(blocked == 0, "\(t.name): nothing stands in the road\(blocked == 0 ? "" : " (\(blocked) points, one at \(first), \(w.nearest(first)/k.length) round)")"); check(w.life.residents.count > 9 && w.life.residents.allSatisfy { k.terrain($0.home.x, $0.home.z).distance > k.half + 2 }, "\(t.name): \(w.life.residents.count) residents, all off the road")
            if let wh = w.life.whale { // the whale splashes down once, as it meets the water, with a ripple where it lands
                var st = Stage(); st.racing = true; st.s = wh.s - 90; st.player = k.position(st.s); st.dt = 1/60; var lands: [(Float, Float)] = []
                for i in 0..<240 { w.update(time: Float(i)/60, camera: st.player, stage: st); if let p = w.life.splashed { lands.append((w.life.leap, wh.node.simdPosition.y)); w.life.splashed = nil; _ = p } }
                check(lands.count == 1 && abs(lands[0].1 - (t.water ?? 0)) < 1 && w.life.ripple > 0 && !wh.ripple.isHidden && wh.ripple.simdScale.x > 0.7 && wh.ripple.opacity < 0.55 && simd_distance(wh.ripple.simdPosition, wh.sprays[1].simdPosition) < 1, "\(t.name): the whale splashes down once, as it meets the water (\(lands.map { "at \(String(format: "%.2f", $0.0)) s, \(String(format: "%.1f", $0.1)) m" }.joined(separator: ", ")))") }
            do { let g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.park(); var low = Float.infinity // the menu camera never dips into the ground between shots
                var leap: Float = 0 // home to worlds is one long glide: no cut on the way
                for sh in [MenuShot.hero, .flyby, .hero, .garage, .flyby, .trail, .flyby, .reveal, .hero, .flyby, .hero] { g.shot = sh; var was = g.rig.camera.simdPosition; for i in 0..<240 { g.update(1/60); let c = g.rig.camera.simdPosition; low = min(low, c.y - k.hasGroundHeight(c)); if sh == .flyby && i > 0 { leap = max(leap, simd_distance(c, was)) }; was = c } }
                check(leap < 8, "\(t.name): from home to the worlds screen the camera glides all the way (biggest step \(String(format: "%.1f", leap)) m)")
                for f: Float in [0.2, 0.35, 0.5, 0.65, 0.8] { g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); g.autopilot = true; var n = 0; while g.player.s < k.length*f && n < 9000 { g.update(1/60); n += 1 } // back from a race: the kart jumps home
                    g.park(); for sh in [f < 0.5 ? MenuShot.hero : .flyby, .hero] { g.shot = sh; for _ in 0..<150 { g.update(1/60); let c = g.rig.camera.simdPosition; low = min(low, c.y - k.hasGroundHeight(c)) } } }; g.autopilot = false
                check(low > 0.6, "\(t.name): the menu camera stays above ground (lowest \(String(format: "%.1f", low)))")
                // After the finish, nobody piles into anybody: finished karts pull aside, the rest go by
                g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); g.autopilot = true; for _ in 0..<240 { g.update(1/60) }; g.skipToLastLap(); var n = 0; while g.phase != .finished && n < 12000 { g.update(1/60); n += 1 }
                var shoves = 0; for _ in 0..<600 { let was = g.karts.map(\.touched); g.update(1/60); shoves += zip(was, g.karts).filter { $0 < $1.touched && $1.finish != nil }.count}
                check(g.phase == .finished && shoves <= 2, "\(t.name): after the finish the karts don't pile up (\(shoves) shoves)"); g.autopilot = false; g.park() }
        }
        do { // the PIT: front into a back corner, faster, parallel and steering into it, fishtails them; anything else is just a bump
            let w = World(Theme.all[0]), k = w.track, L = k.length; var at: Float = 0, least = Float.infinity
            for i in 0..<240 { let s0 = L*Float(i)/240, m = stride(from: -40, to: 80, by: 6).map { abs(k.bend(s0 + Float($0))) }.max()!; if m < least { least = m; at = s0 } }
            let g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.start(EventSpec(world: 0, kind: .race), on: w, ghost: []); for _ in 0..<Int(4.2*60) { g.update(1/60) }
            let me = g.player, them = g.karts.first { $0 !== me }!
            func place(_ q: Kart, _ s: Float, _ lat: Float, _ v: Float) { q.s = s; q.lateral = lat; q.pos = k.position(s, lateral: lat); q.heading = k.heading(s); q.speed = v; q.grounded = true; q.vy = 0; q.air = 0; q.touched = 0; q.knock = .zero; q.stun = 0; q.shield = 0; q.boost = 0; q.driftDir = 0 }
            /// Puts `h` `back` m behind and `left` m to the left of `v` (negative is right), and runs one step. Returns whether `v` fishtails.
            func hit(_ h: Kart, on v: Kart, back: Float = 2.2, left: Float = 1.4, faster: Float = 6, steer: Float? = nil, fresh: Bool = true) -> Bool {
                for q in g.karts where q !== h && q !== v { place(q, at + 300 + Float(q.racer.id)*8, 0, 30) } // everyone else well out of the way
                if fresh { v.fish = 0; v.pitCalm = 0 }; let n = g.pits.count
                place(v, at, 0, 30); place(h, at - back, -left, 30 + faster); g.releaseAll(); let into = steer ?? (left > 0 ? -1 : 1); h.steer = into
                if h === me { g.press(into < 0 ? .right : .left) }; g.update(1/60); g.releaseAll(); return g.pits.count > n && v.fish > 0 }
            var landed = hit(me, on: them); let kept = them.speed, paid = me.speed
            check(landed && them.fishDir == 1 && kept < 30*0.9 && paid < 36*0.95, "a PIT on a rival's back left corner fishtails it, nose swinging left; both lose speed (they keep \(Int(kept)) of 30 m/s, you \(Int(paid)) of 36)")
            check(hit(me, on: them, left: -1.4) && them.fishDir == -1, "and on the back right corner, the other way")
            check(!hit(me, on: them, left: 0.2), "hitting square from behind is just a bump"); check(!hit(me, on: them, back: 0.3, left: 2.8), "and so is a side-swipe")
            check(!hit(me, on: them, steer: 0), "and so is brushing past without steering into them"); check(!hit(me, on: them, faster: 0.5), "or barely going faster"); check(hit(me, on: them, left: 0.7, faster: 2), "but catching up is enough, and so is a corner just off the middle")
            _ = hit(me, on: them); check(!hit(me, on: them, fresh: false), "a kart just fishtailed can't be again at once")
            them.fish = 0; them.pitCalm = 0; for q in g.karts where q !== me && q !== them { place(q, at + 300 + Float(q.racer.id)*8, 0, 30) }; place(them, at, 0, 30); them.shield = 3; place(me, at - 2.2, -1.4, 36); me.shield = 0; them.shield = 3; me.steer = -1; g.press(.right); let n0 = g.pits.count; g.update(1/60); g.releaseAll()
            check(g.pits.count == n0 && them.fish <= 0, "a shield blocks it")
            let other = g.karts.first { $0 !== me && $0 !== them }!; check(!hit(other, on: them), "rivals don't PIT each other")
            landed = hit(them, on: me); check(landed, "a rival can PIT you"); check(!hit(other, on: me), "but not again for a while, even another rival")
            func tailTime(_ against: Bool) -> Float { me.fish = Pit.time; me.fishDir = 1; place(me, at, 0, 30); for q in g.karts where q !== me { place(q, at + 300 + Float(q.racer.id)*8, 0, 30) }; g.releaseAll(); g.press(.up); if against { g.press(.right) }; var t: Float = 0; while me.fish > 0 && t < 2 { g.update(1/60); t += 1/60 }; g.releaseAll(); return t }
            let loose = tailTime(false), caught = tailTime(true); check(caught < loose*0.6, "steering against a fishtail catches it sooner (\(String(format: "%.2f", caught)) s against \(String(format: "%.2f", loose)) s)")
        }
        for i in Theme.all.indices { let r = snaking(i) // drifts pay in bends: wiggling down a straight in drifts, however it's done, gains nothing over driving it (1% is a tie)
            check(r.snake < r.plain*1.01, "\(Theme.all[i].name): wiggling down the straight in drifts gains nothing over driving it (\(Int(r.snake)) m against \(Int(r.plain)) m in 9 s, \(r.bursts) bursts)") }
        for c in Chassis.all { // wheels roll forwards at every speed: never so far in one frame that the tread looks frozen or backwards, and truly when slow
            let m = KartModel(Racer.all[0], paint: Paint.all[0], chassis: c); var worst: Float = 0, back = false, slow = true
            for fps: Float in [120, 60] { KartModel.frame = 1/fps; let n = max(1, Int((61/fps).rounded(.up)))
                for v: Float in [1, 3, 8, 15, 25, 38, 45, 52, 60] { for _ in 0..<3 { let was = m.spinners.map { $0.node.simdEulerAngles.x }; for _ in 0..<n { m.animate(speed: v, steer: 0, time: 0, dt: 1/fps/Float(n), boosting: false, cheer: 0) }
                    for (i, s) in m.spinners.enumerated() { let d = remainder(s.node.simdEulerAngles.x - was[i], 2 * .pi); worst = max(worst, d/s.pitch); if d <= 0 { back = true }; if v <= 3 && abs(d - v/fps/s.radius) > 1e-4 { slow = false } } } } }
            KartModel.frame = 1/60; check(!back && worst <= 0.41 && slow, "\(c.name): wheels roll forwards at every speed, at most \(Int((worst*100).rounded()))% of a knob or spoke a frame, and truly when slow") }
        for c in Chassis.all { // every kart can be painted, and its wheels touch the road
            let m = KartModel(Racer.all[4], paint: Paint.all[0], chassis: c); m.animate(speed: 0, steer: 0, time: 0, dt: 1/60, boosting: false, cheer: 0); let low = m.spinners.map { $0.node.simdWorldPosition.y - $0.radius }; check(m.spinners.count == 4 && m.steerers.count == 2 && low.allSatisfy { abs($0) < 0.12 }, "\(c.name): four wheels on the road"); let mat = m.bodyPaint[0]; m.setPaint(Paint.all[5]); var used = false; m.root.enumerateHierarchy { n, _ in if n.geometry?.materials.contains(where: { $0 === mat }) == true { used = true } }; check(used, "\(c.name) can be repainted") }
        for (w, p) in [(0, Pilot.skilled), (3, .average)] { let t = lapTimes(w, p, tries: p == .skilled ? 6 : 2) /* a drifting driver's laps vary by about 2 s run to run, so it takes more of them to see the karts are the same */, mid = t.reduce(0, +)/Float(t.count); check(t.allSatisfy { abs($0 - mid) < mid*0.03 }, "no kart is much faster in \(Theme.all[w].name): " + zip(Chassis.all, t).map { "\($0.name) \(String(format: "%.1f", $1))" }.joined(separator: ", ")) }
        do { let m = KartModel(Racer.all[0], paint: Paint.all[0]); m.setPaint(Paint.all[5]); var seen = false; m.root.enumerateHierarchy { n, _ in for q in n.geometry?.materials ?? [] { if let c = (q.diffuse.contents as? NSColor)?.usingColorSpace(.sRGB), let want = rgb(Paint.all[5].body).usingColorSpace(.sRGB), abs(c.redComponent - want.redComponent) + abs(c.blueComponent - want.blueComponent) < 0.02 { seen = true } } }; check(seen, "a kart can be repainted after its parts are merged") }
        interface(check)
        print(fails == 0 ? "ALL PASS" : "\(fails) FAILED"); if fails > 0 { exit(1) }
    }
    /// Settings, Sandbox, shortcuts and the window. Saves go to a temporary folder. `--uitest` runs just these.
    /// A stand-in for the Discord app: it answers like the real one, and keeps what it was told.
    final class FakeDiscord {
        let path: String; private var lis: Int32 = -1, con: Int32 = -1; private let lock = NSLock(); private var kept: [[String: Any]] = []; var accepts = true
        var got: [[String: Any]] { lock.withLock { kept } }
        init(_ folder: String) { path = folder + "/discord-ipc-3"; start() }
        func start() {
            unlink(path); lis = socket(AF_UNIX, SOCK_STREAM, 0); var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX); withUnsafeMutableBytes(of: &a.sun_path) { $0.copyBytes(from: Array(path.utf8)) }
            let ok = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(lis, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }; precondition(ok == 0 && listen(lis, 4) == 0); let l = lis
            Thread.detachNewThread { [self] in while true { let c = accept(l, nil, nil); guard c >= 0 else { return }; var one: Int32 = 1; setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &one, 4); con = c; serve(c) } }
        }
        func quit() { shutdown(con, SHUT_RDWR); shutdown(lis, SHUT_RDWR); Darwin.close(lis); unlink(path) }
        private func serve(_ c: Int32) {
            func take(_ n: Int) -> Data? { var d = Data(); while d.count < n { var b = [UInt8](repeating: 0, count: n - d.count); let k = recv(c, &b, b.count, 0); guard k > 0 else { return nil }; d.append(contentsOf: b[0..<k]) }; return d }
            func put(_ kind: UInt32, _ j: [String: Any]) { let d = DiscordSocket.frame(kind, try! JSONSerialization.data(withJSONObject: j)); for part in [d.prefix(5), d.dropFirst(5)] { _ = Array(part).withUnsafeBytes { Darwin.send(c, $0.baseAddress!, $0.count, 0) }; usleep(2000) } } // in two pieces, as a socket may
            defer { Darwin.close(c) }
            while let h = take(8) { let b = [UInt8](h), n = Int(b[4]) | Int(b[5]) << 8 | Int(b[6]) << 16; guard let d = take(n), var j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return }
                j["kind"] = Int(b[0]); lock.withLock { kept.append(j) }
                if b[0] == 0 { if accepts { put(1, ["cmd": "DISPATCH", "evt": "READY", "data": [:]]) } else { put(2, ["code": 4000, "message": "Invalid Client ID"]); return } }
                else if b[0] == 1 { put(3, ["ping": 1]); put(1, ["cmd": "SET_ACTIVITY", "nonce": j["nonce"]!, "data": [:]]) } }
        }
    }
    static func discord(_ check: (Bool, String) -> Void) {
        func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
        let dir = NSTemporaryDirectory() + "kd-\(getpid())"; try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(atPath: dir) }
        let now = Date(), m = AppModel(save: tourSave(), sound: nil, persist: false); m.curtain = false; func p() -> Presence { Presence(m, opened: now, now: now) }
        var seen: [Presence] = []; func note() { seen.append(p()) }
        note(); check(p().state?.hasSuffix(" of 45 stars") == true, "the menus show the stars earned"); for t in GarageTab.allCases { m.screen = .garage; m.tab = t; note() }; m.screen = .free; note(); m.drawing = true; note(); check(p().details == "Drawing a track", "drawing a track says so"); m.drawing = false; m.screen = .worlds; note()
        m.screen = .race; m.racing = EventSpec(world: 1, kind: .race); m.hud.time = 0; note(); check(p().state == "On the starting line" && p().since == nil, "no clock before the start")
        m.hud.time = 42; m.hud.place = 1; m.hud.field = 6; m.hud.lap = 2; m.hud.laps = 3; note(); check(p().details == "Grand Prix in Mochi Bay" && p().state == "2nd of 6, lap 2 of 3" && p().since == now.addingTimeInterval(-42) && p().largeText == "Mochi Bay", "a race shows the world, place, lap and time")
        let was = p(); m.hud.time = 43; check(Presence(m, opened: now, now: now.addingTimeInterval(1)) == was, "time passing alone sends nothing"); m.paused = true; note(); check(p().state == "Paused" && p().since == nil, "a pause stops the clock"); m.paused = false
        m.racing = EventSpec(world: 0, kind: .rush); m.hud.coins = 34; m.hud.timeLeft = 20; note(); check(p().state == "34 coins" && p().until == now.addingTimeInterval(20), "a coin rush counts down")
        m.racing = EventSpec(world: 0, kind: .trial); m.hud.field = 1; note(); check(p().state == "Lap 2 of 3", "a time trial has no place")
        m.save.drawn = [DrawnTrack(name: "My secret name", points: [])]; m.racing = EventSpec(world: 2, kind: .free, free: FreeRace(rivals: .fast, draw: true, drawn: m.save.drawn![0].id)); m.hud.field = 6; note(); check(p().smallText == "A hand-drawn track, fast rivals" && !"\(p().activity)".contains("secret"), "a drawing's name stays private")
        m.racing = EventSpec(world: 0, kind: .race); m.screen = .results; m.outcome = Outcome(spec: m.racing, place: 0, time: 92.4, tally: Tally(), rows: [], stars: 3); note(); check(p().state == "Won, 1:32.40, 3 stars", "the result, time and stars (\(p().state ?? ""))")
        m.outcome = nil; m.screen = .home; m.sandbox = true; note(); check(p().details.contains("Sandbox") && p().state == nil, "Sandbox is never passed off as progress"); m.sandbox = false
        let sizes = seen.map { try! JSONSerialization.data(withJSONObject: $0.activity).count }; check(sizes.max()! < 400 && seen.allSatisfy { $0.details.count <= 128 && ($0.state?.count ?? 2) >= 2 }, "every update is small: \(sizes.max()!) bytes at most")
        check([1, 2, 3, 4, 11, 12, 13, 21].map(Presence.ordinal) == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st"], "places read properly")

        let f = FakeDiscord(dir), d = Discord(m, id: "123", folders: [dir + "/none", dir + "/"], pace: (0.3, 0.8, 0.4), every: 0.05); defer { _ = d }
        func acts() -> [[String: Any]] { f.got.filter { $0["kind"] as? Int == 1 }.map { $0["args"] as! [String: Any] } }; func last(_ k: String) -> String? { (acts().last?["activity"] as? [String: Any])?[k] as? String }
        wait(0.6); check(f.got.isEmpty && m.discord == .off, "off by default: Discord isn't even contacted")
        m.setDiscord(true); wait(0.6); check(m.discord == .on && f.got.first?["client_id"] as? String == "123" && last("details") == "In the menus", "switched on, it connects and says what you're doing"); check(acts().first?["pid"] as? Int == Int(getpid()), "and which program it is")
        var n = acts().count; wait(1); check(acts().count == n, "nothing changed, nothing sent"); check(f.got.contains { $0["kind"] as? Int == 4 }, "it answers Discord's pings")
        m.screen = .race; m.hud.time = 10; for i in 0..<20 { m.hud.place = i % 6; wait(0.05) }; n = acts().count - n; check(n >= 1 && n <= 3, "a place that keeps changing is sent now and then (\(n) for 20 changes)")
        f.quit(); wait(1); check(m.discord == .looking, "Discord quitting is noticed"); let before = acts().count; f.start(); wait(1); check(m.discord == .on && acts().count > before, "and it comes back when Discord does")
        m.setDiscord(false); wait(0.5); check(acts().last?["activity"] is NSNull && m.discord == .off, "switched off, the profile is cleared")
        f.accepts = false; m.setDiscord(true); wait(0.5); let tries = f.got.count; wait(1); check(m.discord == .refused && f.got.count == tries, "a wrong application ID is reported, not retried"); f.quit()
    }
    /// The pictures for Discord: the logo on a square, and a badge for each event. Upload them to the application under their file names. `--discord docs/discord`
    @MainActor static func discordArt(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let r = Racer.all[0], art = ImageRenderer(content: Logo(tint: Color(hex: r.tint), tint2: Color(hex: r.tint2), width: 470).frame(width: 512, height: 512).background(LinearGradient(colors: [Color(hex: 0xFFD9E8), Color(hex: 0xC9B8FF)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        art.scale = 2; write(art.nsImage!, "\(dir)/logo.png")
        func col(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255)/255, green: CGFloat(h >> 8 & 255)/255, blue: CGFloat(h & 255)/255, alpha: 1) }
        for (n, tint) in zip(Presence.badges, [0xFF6F9C, 0xF2A93B, 0x37B8D8, 0xA98BFF]) {
            write(NSImage(cgImage: drawImage(1024, 1024) { c in
                c.setFillColor(col(tint)); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024)); c.setFillColor(.white); c.setStrokeColor(.white); c.setLineCap(.round); c.setLineJoin(.round); c.setLineWidth(64)
                func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect { CGRect(x: x - r, y: y - r, width: r*2, height: r*2) }
                switch n {
                case "race": for y in 0..<4 { for x in 0..<4 where (x + y) % 2 == 0 { c.fill(CGRect(x: 272 + x*120, y: 272 + y*120, width: 120, height: 120)) } }; c.setLineWidth(36); c.stroke(CGRect(x: 272, y: 272, width: 480, height: 480))
                case "rush": c.fillEllipse(in: disc(512, 512, 270)); c.setStrokeColor(col(tint)); c.setLineWidth(34); c.strokeEllipse(in: disc(512, 512, 205)); c.setLineWidth(70); c.move(to: CGPoint(x: 512, y: 420)); c.addLine(to: CGPoint(x: 512, y: 604)); c.strokePath()
                case "trial": c.strokeEllipse(in: disc(512, 480, 240)); c.move(to: CGPoint(x: 512, y: 480)); c.addLine(to: CGPoint(x: 600, y: 580)); c.move(to: CGPoint(x: 440, y: 810)); c.addLine(to: CGPoint(x: 584, y: 810)); c.strokePath()
                default: c.setLineWidth(110); c.addEllipse(in: CGRect(x: 262, y: 342, width: 500, height: 340)); c.strokePath(); c.setStrokeColor(col(tint)); c.setLineWidth(16); c.setLineDash(phase: 0, lengths: [40, 48]); c.addEllipse(in: CGRect(x: 262, y: 342, width: 500, height: 340)); c.strokePath() // a loop of road
                }
            }, size: NSSize(width: 1024, height: 1024)), "\(dir)/\(n).png")
        }
    }
    static func interface(_ check: (Bool, String) -> Void) {
        discord(check)
        func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
        func tap(_ m: AppModel, _ k: Key) { _ = m.key(k, down: true); _ = m.key(k, down: false) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("kk-\(UUID())"); try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); Save.testFolder = dir; defer { Save.testFolder = nil; try? FileManager.default.removeItem(at: dir) }
        do { // the rename: a Kitty Cart save comes across once, the same, and the old one is left alone. Uses a copy of the real save when there is one.
            let fm = FileManager.default, real = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("KittyCart/save.json")
            let old = dir.appendingPathComponent("KittyCart/save.json"), new = dir.appendingPathComponent("KittyKart/save.json"); try? fm.createDirectory(at: old.deletingLastPathComponent(), withIntermediateDirectories: true); try? fm.createDirectory(at: new.deletingLastPathComponent(), withIntermediateDirectories: true)
            var made = Save(); made.coins = 777; made.stars = ["0-0": 3]; let bytes = (try? Data(contentsOf: real)) ?? (try! JSONEncoder().encode(made)); try! bytes.write(to: old)
            let moved = Save.carryOver(from: old, to: new), again = Save.carryOver(from: old, to: new), a = try? JSONDecoder().decode(Save.self, from: Data(contentsOf: old)), b = try? JSONDecoder().decode(Save.self, from: Data(contentsOf: new))
            check(moved && !again && a != nil && (try? Data(contentsOf: new)) == bytes && (try? Data(contentsOf: old)) == bytes && b?.coins == a?.coins && b?.stars == a?.stars, "an old Kitty Cart save comes across once, unchanged (\(fm.fileExists(atPath: real.path) ? "a copy of the real save" : "a made-up save"))")
            try? fm.removeItem(at: old.deletingLastPathComponent()); try? fm.removeItem(at: new.deletingLastPathComponent()) }
        let s = tourSave(); s.write(); let disk = try! Data(contentsOf: Save.url), m = AppModel(save: s, sound: nil, persist: true); m.curtain = false
        check(s.nextEvent(in: 0) == 1 && s.nextEvent(in: 1) == 1 && s.nextEvent(in: 2) == 1, "the worlds screen points at stars still to earn")
        do { // the looks: five offered, a save keeps its look, and each one switches live, reaching every material and the screen
            check(Look.all.map(\.name) == ["Soft Plush", "Cel Anime", "Storybook", "Clay Toy", "Candy Pop"] && Look.every.enumerated().allSatisfy { $0.offset == $0.element.id }, "five looks offered, and every look where its number says")
            var old = Save(); old.look = 3; let back = try? JSONDecoder().decode(Save.self, from: JSONEncoder().encode(old))
            check(back.map { Look.saved($0.look).name } == "Clay Toy" && Look.saved(nil).name == "Soft Plush" && Look.saved(42).name == "Soft Plush" && Look.saved(8).name == "Soft Plush", "a save that chose Clay Toy opens in Clay Toy; no look, a look not offered or one from a newer game is Soft Plush")
            let probe = Toon.register(SCNMaterial(), .hard), screen = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); Post.attach(screen); let first = m.look.id; var bad: [String] = []
            for _ in Look.all { m.setLook(m.look.id + 1); let l = m.look
                if Toon.look != l || m.save.look != l.id || (probe.value(forKey: "kstyle") as? NSNumber)?.floatValue != l.style.rawValue || (screen.technique != nil) != (l.style.post != nil && Post.ready) { bad.append(l.name) } }
            m.save.look = s.look; try? disk.write(to: Save.url) // as it was, so the checks on the save file below still hold
            check(bad.isEmpty && m.look.id == first, "every look switches live, wraps round, and reaches the materials and the screen\(bad.isEmpty ? "" : " (not: \(bad.joined(separator: ", ")))")")
            check(Post.ready, "the looks' screen shaders compile")
            var blank: [String] = [] // every look's shaders compile: a lit ball shows, not nothing
            for l in Look.every { Toon.setLook(l); let ball = SCNNode(geometry: orb(1)); ball.geometry!.materials = [material(0xFF7DBA, .paint(0))]
                let i = studio(ball, eye: V3(0, 0, 4), look: .zero, fov: 40, size: 48), b = NSBitmapImageRep(data: i.tiffRepresentation!)!, c = b.colorAt(x: 24, y: 24)
                if (c?.alphaComponent ?? 0) < 0.5 || (c?.redComponent ?? 0) < 0.2 { blank.append(l.name) } }
            Toon.setLook(m.look); check(blank.isEmpty, "every look's shaders compile and draw\(blank.isEmpty ? "" : " (blank: \(blank.joined(separator: ", ")))")") }

        do { // a brand new player: the lesson runs, follows what they do, and can be skipped
            let n = AppModel(save: Save(), sound: nil, persist: false); n.curtain = false; n.startEvent(); for _ in 0..<100 where n.screen != .race { wait(0.1) }; check(n.lesson?.step == .drive && !n.hints, "the first race teaches"); let g = n.game
            func run(_ s: Float) { for _ in 0..<Int(s*60) { g.update(1/60) } }; run(4.2); g.press(.up); run(2.6); wait(0.1); check(n.lesson?.step == .drift, "driving leads to drifting")
            g.player.speed = 30; g.press(.left); run(0.1); g.press(.drift); run(0.9); wait(0.1); g.player.speed = 30; let mid = n.lesson?.step; run(0.6); g.release(.drift); g.release(.left); run(0.1); wait(0.1); check(mid == .letGo || mid == .drift, "holding the drift is noticed"); check(n.lesson?.step == .boost, "letting go leads to boosting (\(String(describing: n.lesson?.step)))")
            g.player.speed = 30; g.press(.boost); run(1.2); g.release(.boost); wait(0.1); check(n.lesson?.step == .trick, "boosting leads to tricks"); tap(n, .confirm); run(0.1); wait(0.1); check(n.lesson == nil && n.save.taught == true && n.screen == .race, "Return skips the rest and the race goes on")
            n.startEvent(); wait(1.2); check(n.lesson == nil, "and it doesn't come back")
            let o = AppModel(save: s, sound: nil, persist: false); o.curtain = false; o.startEvent(); for _ in 0..<100 where o.screen != .race { wait(0.1) }; check(o.lesson == nil, "someone who has already raced gets no lesson")
        }
        do { // buying and opening things
            var rich = s; rich.coins = 5000; let n = AppModel(save: rich, sound: nil, persist: false); n.curtain = false; n.go(.garage); n.setTab(.karts); n.pick(4); check(n.save.kart == nil && n.save.coins == 5000, "trying a kart on costs nothing"); n.confirmPick(); check(n.save.kart == 4 && n.save.kartsOwned == [0, 4] && n.save.coins == 5000 - Chassis.all[4].price && n.unlock == Unlock(kind: .kart, id: 4), "buying a kart is celebrated")
            tap(n, .confirm); check(n.unlock == nil && n.save.coins == 5000 - Chassis.all[4].price, "any key moves on, and buys nothing"); n.pick(5); n.go(.home); n.game.update(1/60); check(n.game.player.model.chassis.id == 4, "leaving goes back to the kart you own")
            var near = s; near.stars = ["0-0": 2]; let need = Theme.all[1].stars; near.stars["0-1"] = max(0, need - 3); let q = AppModel(save: near, sound: nil, persist: false); q.curtain = false; q.worldIndex = 0; q.eventIndex = 0; q.startEvent(); for _ in 0..<100 where q.screen != .race { wait(0.1) }; q.game.autopilot = true; for _ in 0..<400 { q.game.update(1/60) }; q.game.run { $0.finishNow(place: 0) }; q.game.update(1/60); wait(2.2)
            check(q.outcome?.unlocked == Theme.all[1].name, "a star opens the next world (\(near.totalStars) of \(need))"); q.playNext(); check(q.unlock == Unlock(kind: .world, id: 1) && q.screen == .results, "the new world is shown before moving on"); tap(q, .back); check(q.unlock == nil && q.screen == .results, "Later stays on the results"); q.visit(1); wait(1.2); check(q.screen == .worlds && q.worldIndex == 1, "Go there opens that world")
        }

        do { // a simulated controller, read exactly like a real one
            let n = AppModel(save: s, sound: nil, persist: false), p = Pad(n, live: false), c = GCController.withExtendedGamepad(), g = c.extendedGamepad!; n.curtain = false; var shakes = 0; let buzz = n.game.onRumble; n.game.onRumble = { shakes += 1; buzz($0, $1, $2) }
            func press(_ b: GCControllerButtonInput) { b.setValue(1); p.read(g, from: c); b.setValue(0); p.read(g, from: c) }; func stick(_ x: Float, _ y: Float) { g.leftThumbstick.setValueForXAxis(x, yAxis: y); p.read(g, from: c) }; func run(_ t: Float) { for _ in 0..<Int(t*60) { n.game.update(1/60) } }
            check(!n.padActive && n.padSymbol(.boost) == nil, "hints start with the keyboard"); stick(0, -1); stick(0, 0); check(n.homeIndex == 1 && n.padActive, "the stick moves through the menu"); check([Hint.Act.drive, .brake, .steer, .drift, .boost, .pause, .confirm, .back, .skip, .prev, .next].allSatisfy { a in n.padSymbol(a).map { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil } == true }, "every hint has a button picture")
            stick(0, -1); stick(0, 0); press(g.buttonA); check(n.screen == .garage, "A chooses"); press(g.rightShoulder); check(n.tab == .karts, "the shoulder buttons change tabs"); n.picks[1] = 0; stick(0, -1); stick(0, 0); let under = n.picks[1]; stick(1, 0); stick(0, 0); let beside = n.picks[1]; stick(0, 1); stick(0, 0); stick(0, 1); stick(0, 0); check(under == 4 && beside == 5 && n.picks[1] == 1 && n.tab == .karts, "the stick moves through the grid as it looks, and never changes the tab"); press(g.buttonB); check(n.screen == .home, "B goes back")
            n.go(.free); press(g.rightShoulder); let on = n.freePage; press(g.leftShoulder); check(on == .track && n.freePage == .world, "the shoulder buttons turn Free race's pages"); press(g.buttonA); press(g.buttonA); check(n.freePage == .race && n.screen == .free, "A goes on, page by page"); stick(0, -1); stick(0, 0); check(n.freeRow == .rivals, "the stick picks the row"); for _ in 0..<3 { press(g.buttonB) }; check(n.screen == .home, "B goes back page by page, then home"); n.homeIndex = 2
            stick(0, -1); wait(0.95); stick(0, 0); check(n.homeIndex != 2, "holding a direction keeps moving"); n.homeIndex = 3; press(g.buttonA); check(n.settings, "Settings opens"); let v = n.save.music; stick(0, -1); stick(0, 0); stick(-1, 0); stick(0, 0); check(abs(n.save.music - v + 0.1) < 0.01, "and its sliders move"); press(g.buttonB)
            n.worldIndex = 0; n.eventIndex = 0; n.go(.worlds); n.eventIndex = 0; press(g.buttonA); for _ in 0..<100 where n.screen != .race { wait(0.1) }; n.curtain = false; run(4.1); g.buttonA.setValue(1); p.read(g, from: c); run(3); let k = n.game.player; check(k.speed > 25, "A accelerates"); g.buttonA.setValue(0); g.buttonB.setValue(1); p.read(g, from: c); run(1); check(k.speed < 20 && k.driftDir == 0, "B brakes, and doesn't drift"); g.buttonB.setValue(0); g.buttonA.setValue(1); p.read(g, from: c); run(2)
            var h = k.heading; stick(-0.45, 0); run(0.25); let little = wrapAngle(k.heading - h); run(0.1); k.speed = 30; h = k.heading; stick(-1, 0); run(0.25); let lot = wrapAngle(k.heading - h); check(little > 0.01 && lot > little*1.6, "pushing the stick further turns more"); k.speed = 30
            g.rightTrigger.setValue(1); p.read(g, from: c); run(0.5); check(k.driftDir != 0 || !k.grounded, "the right trigger drifts"); press(g.buttonMenu); check(n.paused, "Menu pauses"); n.game.update(1/60); g.buttonA.setValue(0); p.read(g, from: c); g.buttonA.setValue(1); p.read(g, from: c); check(!n.paused && p.stillHeld == [.drift, .up], "A resumes, and a held drift and A carry on"); g.rightTrigger.setValue(0); p.read(g, from: c); run(0.3); check(k.driftDir == 0, "letting go ends it"); check(shakes > 0, "the controller rumbles")
            press(g.buttonMenu); g.buttonB.setValue(1); p.read(g, from: c); check(!n.paused && !p.stillHeld.contains(.down), "B closes the pause menu without braking"); g.buttonB.setValue(0); p.read(g, from: c)
            k.tank = 1; k.speed = 30; g.leftTrigger.setValue(1); p.read(g, from: c); run(0.3); check(k.burning, "the left trigger boosts, with A still held"); g.leftTrigger.setValue(0); p.read(g, from: c); run(0.1); check(!k.burning, "until it's released"); for (b, key) in [(g.rightShoulder, Key.drift), (g.leftShoulder, .boost)] { b.setValue(1); p.read(g, from: c); check(p.stillHeld.contains(key), "and the shoulder button above does the same"); b.setValue(0); p.read(g, from: c) }; run(0.1); func ahead() -> Float { simd_dot(n.game.rig.camera.simdWorldFront, k.forward) }; let front = ahead(); g.buttonX.setValue(1); p.read(g, from: c); run(0.05); let back = ahead(); g.buttonX.setValue(0); p.read(g, from: c); run(0.05); check(front > 0.8 && back < -0.8 && ahead() > 0.8, "X looks behind for as long as it's held")
            g.buttonA.setValue(0); p.read(g, from: c); n.setPadTriggers(true); check(n.padSymbols[.drive] != n.padSymbols[.confirm] && n.padSymbols[.boost] == n.padSymbols[.confirm], "with the triggers as pedals, the hints change too")
            let road = n.game.world.track; k.s = 5; k.lateral = 0; k.pos = road.position(5, lateral: 0); k.heading = road.heading(5); k.speed = 0; k.stun = 0; k.boost = 0; k.shield = 9; g.rightTrigger.setValue(1); p.read(g, from: c); run(3); let full = k.speed; g.rightTrigger.setValue(0.5); p.read(g, from: c); run(2); let half = k.speed; g.rightTrigger.setValue(0); g.leftTrigger.setValue(1); p.read(g, from: c); run(1); check(full > 25 && half > 8 && half < full - 5 && k.speed < half - 5, "the right trigger drives, half a pull is slower, and the left one brakes (\(Int(full)), \(Int(half)), \(Int(k.speed)))"); g.leftTrigger.setValue(0)
            k.tank = 1; k.speed = 30; g.buttonA.setValue(1); p.read(g, from: c); run(0.3); check(k.burning, "and A boosts"); g.buttonA.setValue(0); g.leftShoulder.setValue(1); p.read(g, from: c); check(p.stillHeld == [.drift], "and a shoulder button drifts"); g.leftShoulder.setValue(0); p.read(g, from: c)
            n.setPaused(true); n.setSettings(true); n.settingsIndex = SettingsRow.controls.rawValue; stick(0, -1); stick(0, 0); press(g.buttonA); check(n.settingsIndex == SettingsRow.pedals.rawValue && !n.padTriggers, "Settings switches back to A"); n.setSettings(false); n.setPaused(false)
            p.lose(c); check(n.paused && n.padName == nil && !n.padActive, "losing the controller pauses the race")
        }

        m.setSandbox(true); check(m.sandbox && Theme.all.allSatisfy { w in EventKind.events.allSatisfy { m.save.open(EventSpec(world: w.id, kind: $0)) } } && m.save.racers.count == Racer.all.count && m.save.paints.count == Paint.all.count, "Sandbox opens everything")
        m.go(.garage); m.setTab(.racers); m.pick(5); m.go(.home); check(m.save.racer == 5 && m.save.coins == s.coins, "Sandbox coins never run out")
        m.worldIndex = 4; m.eventIndex = 0; m.startEvent(); for _ in 0..<100 where !(m.screen == .race && m.game.world.theme.id == 4) { wait(0.2) }; m.game.autopilot = true; for _ in 0..<5 { m.game.update(1/60) }; wait(0.1)
        check(m.game.phase == .countdown && !m.toolsLive, "Sandbox's race tools are greyed out in the countdown"); m.sandboxRun { $0.skipToLastLap() }; m.game.update(1/60); check(m.game.player.s < m.game.world.track.length, "and do nothing then")
        for _ in 0..<600 { m.game.update(1/60) }; wait(0.1); check(m.screen == .race && m.game.phase == .racing && m.toolsLive, "any event starts in Sandbox, and the tools work after GO")
        m.setSandbox(false); check(m.sandbox, "Sandbox can't be turned off mid-race")
        m.setPaused(true); wait(0.1); let order = m.game.standings.map(\.racer.id) /* once paused: a frame still running could swap two karts side by side */; m.sandboxRun { $0.skipToLastLap() }; for _ in 0..<4 { m.game.update(1/60) }; wait(0.1); check(order == m.game.standings.map(\.racer.id) && Int(m.game.player.s/m.game.world.track.length) == 2, "skipping to the last lap keeps everyone's place\(order == m.game.standings.map(\.racer.id) ? "" : " (\(order) became \(m.game.standings.map { "\($0.racer.id):\(Int($0.s))" }), player lap \(Int(m.game.player.s/m.game.world.track.length)))")")
        check(!m.paused && m.hud.lap == m.hud.laps, "skipping from the pause screen resumes on the final lap (\(m.hud.lap) of \(m.hud.laps))")
        m.sandboxRun { $0.finishNow(place: 2) }; m.game.update(1/60); wait(0.3); _ = m.key(.back, down: true); _ = m.key(.back, down: false); m.setPaused(true); check(!m.paused, "Esc after the finish line doesn't pause"); wait(1.9); check(m.screen == .results && !m.paused && !m.settings, "and the results open with no pause menu over them"); check(m.outcome?.place == 2 && m.outcome?.stars == 1 && m.outcome?.rows.map(\.racer).firstIndex(of: 5) == 2, "Sandbox can finish in any place"); check(!m.toolsLive, "and the tools grey out once it's over")
        check((try? Data(contentsOf: Save.url)) == disk, "the save file is untouched while Sandbox is on, so a force quit loses nothing")
        m.leaveRace(); wait(1); m.setSandbox(false); check((try? Data(contentsOf: Save.url)) == disk && m.save.racer == s.racer && m.save.stars == s.stars && m.save.coins == s.coins && m.save.missions == s.missions && m.save.bestTime == s.bestTime && m.save.everythingOpen == nil, "leaving Sandbox brings real progress back exactly"); check(m.save.worldOpen(m.worldIndex), "and returns to a world that is open")
        m.setSandbox(true); m.save.music = 0.3; m.volumesChanged(); m.setMuted(true); check((try? Data(contentsOf: Save.url)) == disk, "settings changed in Sandbox aren't saved, so quitting drops them"); m.setSandbox(false); m.volumesChanged(); check(m.save.music == s.music && !m.muted && Save.load().music == s.music, "turning Sandbox off puts them back")
        do { var t = s; t.openEverything(); t.coins = 1; t.write(); check((try? Data(contentsOf: Save.url)) == disk, "Sandbox's copy can never be written to disk") }
        do { // the logo and menus
            let t = AppModel(save: s, sound: nil, persist: false); t.save.racer = 0; let pink = t.tint; check(pink == Color(hex: 0xFF6F9C), "the first racer has the original pink")
            t.selectWorld(1); check(t.worldIndex == 1 && t.tint == pink, "another map doesn't change the color"); check(Set(Racer.all.map { t.save.racer = $0.id; t.syncTint(); return t.tint.description }).count == Racer.all.count, "every racer has their own color")
        }
        m.go(.garage); m.setTab(.trails); m.game.update(1/60); check(Trail.all.indices.allSatisfy { m.pick($0); m.game.update(1/60); return m.game.player.model.trail.birthRate > 0 } && m.save.trail == s.trail, "the garage shows every trail moving, bought or not"); m.setTab(.paint); m.game.update(1/60); check(m.game.player.model.trail.birthRate == 0, "and stops on other tabs"); m.setTab(.trails); m.go(.home); m.game.update(1/60); check(m.game.player.model.trail.birthRate == 0 && m.game.player.model.trail.particleVelocity == 3, "and outside the garage"); m.setTab(.racers)
        do { // holding an arrow key
            m.go(.home); m.homeIndex = 0; for _ in 0..<5 { m.keyRepeat(.down) }; check(m.homeIndex == 1, "a held arrow moves at a steady pace"); wait(0.14); m.keyRepeat(.down); check(m.homeIndex == 2, "and keeps moving"); wait(0.14); m.keyRepeat(.confirm); check(!m.settings, "holding Return doesn't press twice")
            m.setSettings(true); m.settingsIndex = SettingsRow.sandbox.rawValue; m.keyRepeat(.right); check(!m.sandbox, "a held arrow never flips a switch"); m.settingsIndex = SettingsRow.music.rawValue; let v = m.save.music; m.keyRepeat(.left); check(m.save.music < v, "but it does move a slider"); m.save.music = v; m.volumesChanged(); m.setSettings(false); m.homeIndex = 0
        }
        do { // starting over, on its own copy
            let n = AppModel(save: s, sound: nil, persist: true); n.curtain = false; func ask() { n.setSettings(true); n.settingsIndex = SettingsRow.reset.rawValue; _ = n.key(.confirm, down: true) }
            n.askReset(); check(!n.askingReset, "Reset is only offered from Settings"); ask(); check(n.askingReset && n.resetIndex == 0, "Reset asks first, with Cancel highlighted"); _ = n.key(.confirm, down: true); check(!n.askingReset && n.settings && n.save.coins == s.coins, "Return cancels"); ask(); _ = n.key(.right, down: true); _ = n.key(.back, down: true); check(!n.askingReset && n.save.coins == s.coins && (try? Data(contentsOf: Save.url)) == disk, "so does Esc, and nothing is erased")
            n.setSettings(false); n.setSandbox(true); ask(); check(!n.askingReset, "Reset is off in Sandbox"); n.setSettings(false); n.setSandbox(false); n.save.music = 0.4; n.volumesChanged(); ask(); n.setSettings(false); check(!n.askingReset, "closing Settings closes the question")
            ask(); _ = n.key(.right, down: true); _ = n.key(.confirm, down: true); let d = Save.load(), f = Save()
            func fresh(_ q: Save) -> Bool { guard q.coins == 0, q.stars.isEmpty, q.bestTime.isEmpty, q.bestCoins.isEmpty, q.ghosts.isEmpty else { return false }; guard q.racers == f.racers, q.paints == f.paints, q.trails == f.trails, q.kartsOwned == f.kartsOwned else { return false }; return q.taught == nil && q.missions.count == 3 }
            check(fresh(n.save) && fresh(d), "Reset erases all progress, on disk too"); check(d.music == 0.4, "and keeps sound settings"); check(n.screen == .home && !n.settings && n.worldIndex == 0 && n.picks == [0,0,0,0], "and starts again from the home screen"); s.write() }

        check(!m.settingsRows.contains(.pedals), "without a controller, Settings leaves out its row")
        m.go(.home); m.setSettings(true); let loud = m.save.music; tap(m, .down); tap(m, .left); check(abs(m.save.music - loud + 0.1) < 0.001, "arrow keys work in Settings"); for _ in 0..<(SettingsRow.controls.rawValue - SettingsRow.music.rawValue) { tap(m, .down) }; tap(m, .confirm); check(m.controls, "Return opens the keyboard screen")
        let muted = m.muted; tap(m, .mute); tap(m, .boost); check(m.controls && m.muted == muted, "keys do nothing on the keyboard screen"); tap(m, .back); check(!m.controls && m.settings, "Esc goes back to Settings"); tap(m, .back); check(!m.settings, "and Esc again closes it")
        let all = (Shortcut.driving + Shortcut.menus + Shortcut.app), codes = Set(all.flatMap { $0.keys.flatMap(\.codes) } + [KeySpec.up, .down, .left, .right, .w, .a, .s, .d].flatMap(\.codes)); check(Set(AppDelegate.keys.keys).union([56, 60]).isSubset(of: codes), "the keyboard screen shows every key the game uses")
        let bar = MenuBar(AppDelegate()), named = Set(all.flatMap(\.covers)); let missing = bar.items.filter { !$0.keyEquivalent.isEmpty && !named.contains($0.title) }.map(\.title); check(missing.isEmpty, "and every menu shortcut \(missing)")

        m.worldIndex = 0; m.eventIndex = 0; m.startEvent(); wait(3); check(m.screen == .race, "a race starts"); let g = m.game; for _ in 0..<300 { g.update(1/60) }; let t0 = g.raceTime
        _ = m.key(.restart, down: true); wait(0.25); _ = m.key(.restart, down: false); wait(0.5); g.update(1/60); check(g.raceTime >= t0 && !m.curtain, "a tap on R doesn't restart")
        m.stillHeld = { [.up, .left] }; m.setPaused(true); g.update(1/60); m.setPaused(false); let v0 = g.player.speed; for _ in 0..<60 { g.update(1/60) }; check(g.player.speed > v0 + 5, "keys still held after a pause keep driving"); m.stillHeld = { [] }
        _ = m.key(.restart, down: true); wait(0.7); check(m.curtain, "holding R restarts"); _ = m.key(.restart, down: false); wait(1.5); g.update(1/60); check(g.phase == .countdown, "from the countdown")

        let a = NSRect(x: 0, y: 0, width: 1512, height: 900), b = NSRect(x: 1512, y: 0, width: 2560, height: 1400), least = NSSize(width: 1100, height: 760), on2 = NSRect(x: 2000, y: 200, width: 1400, height: 900)
        check(WindowMemory.fit(on2, [a, b], least: least) == on2, "the window returns to where it was"); check(WindowMemory.fit(on2, [a], least: least).map { a.contains($0) } == true, "and stays on screen when a display is gone"); check(WindowMemory.fit(nil, [a], least: least) == nil && a.contains(WindowMemory.fit(NSRect(x: -300, y: 700, width: 1300, height: 800), [a], least: least)!), "and is never partly off screen")
        m.calm = true; check(Motion.calm, "Reduce Motion reaches the menus"); m.calm = false
    }

    /// Photographs every world from the same spots, and times the GPU at full MacBook resolution with six karts racing.
    /// Run it before and after changing scenery. `--scenes folder [world]`
    static func scenes(_ dir: String, only: Int?, made: Theme? = nil) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let gpu = MTLCreateSystemDefaultDevice()!, queue = gpu.makeCommandQueue()!, r = SCNRenderer(device: gpu, options: nil), dt: Float = 1/60, W = 3024, H = 1964
        func texture(_ f: MTLPixelFormat, _ samples: Int) -> MTLTexture { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: W, height: H, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private; if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }; return gpu.makeTexture(descriptor: d)! }
        let pass = MTLRenderPassDescriptor(); pass.colorAttachments[0].texture = texture(.bgra8Unorm_srgb, 4); pass.colorAttachments[0].resolveTexture = texture(.bgra8Unorm_srgb, 1); pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = texture(.depth32Float, 4); pass.depthAttachment.loadAction = .clear; pass.depthAttachment.clearDepth = 1; pass.depthAttachment.storeAction = .dontCare
        // `look=N` draws in that look; `timeonly` skips the pictures and only times
        let arg = CommandLine.arguments, quick = arg.contains("timeonly"); if let n = arg.first(where: { $0.hasPrefix("look=") }).flatMap({ Int($0.dropFirst(5)) }) { Toon.setLook(Look.saved(n)) }
        for t in made.map({ [$0] }) ?? Theme.all where made != nil || only == nil || only == t.id {
            let t0 = Date(), w = World(t), built = Date().timeIntervalSince(t0), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); r.scene = g.scene; r.pointOfView = g.rig.camera; Post.attach(r); var now = 1.0
            g.park(); g.update(dt); g.player.model.root.isHidden = true; let c = g.rig.camera; c.camera!.fieldOfView = 62
            for (n, f, side, up, ahead, lift) in (quick ? [] : [("a", 0.03, -2, 4.2, 34, 4), ("b", 0.27, 2, 4.2, 34, 4), ("c", 0.52, -2, 4.2, 34, 4), ("d", 0.78, 2, 4.2, 34, 4), ("e", 0.9, 0, 16, 60, 24), ("f", 0.4, 0, 24, 70, 20)]) as [(String, Float, Float, Float, Float, Float)] {
                let s = w.track.length*f; c.simdPosition = w.track.position(s, lateral: side, up: up); c.simdLook(at: w.track.position(s + ahead, up: lift), up: V3(0,1,0), localFront: V3(0,0,-1)); w.update(time: 20, camera: c.simdPosition); SCNTransaction.flush()
                write(r.snapshot(atTime: now, with: CGSize(width: 1280, height: 800), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(n).jpg") }
            func shoot(_ name: String, _ p: V3, _ look: V3, _ st: Stage, at time: Float = 20) { c.simdPosition = p; c.simdLook(at: look, up: V3(0,1,0), localFront: V3(0,0,-1)); w.update(time: time, camera: p, stage: st); SCNTransaction.flush(); write(r.snapshot(atTime: now, with: CGSize(width: 1280, height: 800), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(name).jpg") }
            if !quick {
            let at: Float = [0.905, 0.535, 0.478, 0.452, 0.245][t.id]*w.track.length, gap: Float = [62, 74, 14, 34, 70][t.id]; var st = Stage(); st.racing = true; st.progress = 0.5; st.lead = 1e5; st.fresh = true // the showpiece, then closer, then from the air
            if t.id == 1 { st.s = at - 90; st.player = w.track.position(at - 90); st.dt = 0.01; w.update(time: 20, camera: st.player, stage: st); st.dt = 1.3; w.update(time: 21, camera: st.player, stage: st); st.dt = 0 }
            for (n, d, up) in [("s1", gap, 5), ("s2", gap*0.35, 5.5), ("s3", 90, 42)] as [(String, Float, Float)] { shoot(n, w.track.position(at - d, up: up), w.track.position(at + (n == "s3" ? 20 : 6), up: n == "s3" ? 4 : 8 + up*0.5), st) }
            st.dt = 0.5; st.fresh = false; for (k, q) in w.life.residents.enumerated().filter({ [0, 4, 7, 12].contains($0.offset) }) { st.player = w.track.position(w.nearest(q.home)); for _ in 0..<6 { w.update(time: 20, camera: st.player, stage: st) }; let d = simd_normalize(st.player - q.home); shoot("l\(k)", q.home + d*9 + V3(0,3.4,0), q.home + V3(0,1.2,0), st) }
            for (n, p, f) in [("t0", 0, 0), ("t1", 1, 1)] as [(String, Float, Float)] { st.progress = p; st.finalLap = f; st.dt = 1; st.lead = p*1e5 + 60; st.player = w.track.position(40); for _ in 0..<14 { w.update(time: 20, camera: st.player, stage: st) }; if t.dusk != nil { g.rig.evening(t, p) }; st.dt = 0; shoot(n, w.track.position(10, lateral: -2, up: 6), w.track.position(70, up: 10), st) }
            }
            g.player.model.root.isHidden = false
            g.autopilot = true; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []); for _ in 0..<Int(7/dt) { g.update(dt); now += Double(dt) }
            let timed = !CommandLine.arguments.contains("pictures") // add the word "pictures" to skip the timing, which keeps the GPU busy
            var ms: [Double] = [], cpu: [Double] = [], parts = 0; g.karts[0].model.root.enumerateHierarchy { n, _ in parts += n.geometry == nil ? 0 : 1 }
            for k in 0..<(timed ? 900 : 0) { if k % 150 == 0 { for q in g.karts { q.boost = 2 } }; let t1 = CACurrentMediaTime(); g.update(dt); now += Double(dt); SCNTransaction.flush(); guard k % 5 == 0, let b = queue.makeCommandBuffer() else { continue }
                r.render(atTime: now, viewport: CGRect(x: 0, y: 0, width: W, height: H), commandBuffer: b, passDescriptor: pass); if k > 60 { cpu.append((CACurrentMediaTime() - t1)*1000) }; b.commit(); b.waitUntilCompleted(); if k > 60 { ms.append((b.gpuEndTime - b.gpuStartTime)*1000) } }
            var left: [(String, Float)] = quick ? [] : [("r1", 0.2), ("r2", 0.45), ("r3", 0.7), ("r4", 0.95)]; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: []) // the player's own view, at the same points on the lap
            for _ in 0..<Int(90/dt) { g.update(dt); now += Double(dt); SCNTransaction.flush(); r.update(atTime: now); guard let n = left.first else { break }; let at = (g.player.s/w.track.length).truncatingRemainder(dividingBy: 1)
                if g.phase == .racing, at >= n.1, at < n.1 + 0.04 { left.removeFirst(); write(r.snapshot(atTime: now, with: CGSize(width: 1280, height: 800), antialiasingMode: .multisampling4X), "\(dir)/\(t.id)-\(n.0).jpg") } }
            guard timed else { continue }; ms.sort(); cpu.sort(); print("\(t.name): GPU \(String(format: "%.1f ms typical, %.1f ms slowest 5%%; CPU %.1f ms typical, %.1f ms slowest 5%%; %d parts a kart, built in %.1f s", ms[ms.count/2], ms[ms.count*95/100], cpu[cpu.count/2], cpu[cpu.count*95/100], parts, built))")
        }
    }

    /// Races every kind of driver in every world and prints how close it was.
    /// Seconds for a two-lap time trial, for every kart.
    static func lapTimes(_ world: Int, _ p: Pilot, tries: Int) -> [Float] {
        let w = World(Theme.all[world]), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.autopilot = true; g.pilot = p
        return Chassis.all.map { c in g.setPlayer(Racer.all[0], Paint.all[0], Trail.all[0], chassis: c); var sum: Float = 0
            for _ in 0..<tries { g.start(EventSpec(world: world, kind: .trial), on: w, ghost: []); var n = 0; while g.phase != .finished && n < 60*200 { g.update(1/60); if g.phase == .racing { n += 1 } }; sum += Float(n)/60 }; return sum/Float(tries) }
    }
    /// Writes every kind of sound to its own file and prints how loud it is. `--sounds folder`
    static func sounds(_ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let f = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
        func save(_ n: String, _ v: [SIMD2<Float>]) {
            let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(v.count))!; b.frameLength = b.frameCapacity; for (i, s) in v.enumerated() { b.floatChannelData![0][i] = s.x; b.floatChannelData![1][i] = s.y }
            try? AVAudioFile(forWriting: URL(fileURLWithPath: "\(dir)/\(n).wav"), settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16]).write(from: b)
            let rms = sqrt(v.reduce(0) { $0 + ($1.x*$1.x + $1.y*$1.y)/2 }/Float(v.count)), top = v.reduce(0) { max($0, abs($1.x), abs($1.y)) }; print(n.padding(toLength: 20, withPad: " ", startingAt: 0), String(format: "average %6.1f dB   peak %.2f%@", 20*log10(max(rms, 1e-6)), top, v.allSatisfy { $0.x.isFinite && $0.y.isFinite } ? "" : "   BROKEN")) }
        func make(music: Double, effects: Double, _ t: Theme = Theme.all[0], racing: Bool = false) -> Sound { let s = Sound(offline: true); s.volumes(music: music, effects: effects); s.music(t, racing: racing); return s }
        for t in Theme.all { let s = make(music: 0, effects: 0.9, t); _ = s.render(3); save("world-\(t.id)", s.render(14)); s.engine(Sound.Drive(), near: 1); _ = s.render(2); save("world-\(t.id)-near", s.render(8)); let m = make(music: 0.7, effects: 0, t, racing: true); save("music-\(t.id)", m.render(8)); m.hurry(); save("music-\(t.id)-finale", m.render(12)) }
        for c in Chassis.all { let s = make(music: 0, effects: 0.9, Theme.all[3]); var v: [SIMD2<Float>] = []; for k in 0..<160 { s.engine(Sound.Drive(speed: min(52, Float(k)*0.4), drift: 0, boost: k > 120, kart: c.id)); v += s.render(0.05) }; save("engine-\(c.id)", v) }
        do { let s = make(music: 0, effects: 0.9, Theme.all[3]); var v: [SIMD2<Float>] = []; for (d, rough, scrape) in [(1,false,0),(2,false,0),(3,false,0),(0,true,0),(0,false,1)] as [(Int, Bool, Float)] { for _ in 0..<20 { s.engine(Sound.Drive(speed: 34, drift: d, rough: rough, scrape: scrape)); v += s.render(0.05) } }; save("drift-grass-wall", v) }
        do { let s = make(music: 0, effects: 0.9, Theme.all[3]); var v: [SIMD2<Float>] = []; for r in Racer.all { for h in [true, false] { _ = s.render(1.6); s.voice(r, happy: h); v += s.render(0.8) } }; save("voices", v) }
        for (n, e) in [("boost", .boost), ("coin", nil), ("splash", .splash), ("bump", .bump), ("land", .land), ("unlock", .unlock), ("trick", .trick), ("win", .win)] as [(String, Sound.Effect?)] { let s = make(music: 0, effects: 0.9, Theme.all[3]); if let e { s.play(e) } else { s.coin(3) }; save("effect-" + n, s.render(n == "unlock" || n == "win" ? 3 : 1)) }
        let s = make(music: 0.7, effects: 0.9, Theme.all[0], racing: true); s.hurry(); let t0 = Date(); s.engine(Sound.Drive(speed: 45, drift: 3, boost: true)); for k in 0..<20 { s.coin(k + 1); if k % 5 == 0 { s.play(.boost); s.voice(Racer.all[k % 6], happy: true) }; _ = s.render(0.5) }; print(String(format: "busy ten seconds took %.2f s of one core", Date().timeIntervalSince(t0)))
    }
    /// Time trial results for each kind of player against the star targets. `--trials [runs]`
    static func trials(_ runs: Int) {
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.autopilot = true; print("\(t.name): targets \(EventSpec.trialTimes[t.id].map { Int($0) })")
            for (name, p) in [("beginner", Pilot.beginner), ("never boosts", .casual), ("average", .average), ("skilled", .skilled)] {
                var times: [Float] = []
                for _ in 0..<runs { g.pilot = p; g.start(EventSpec(world: t.id, kind: .trial), on: w, ghost: []); var n = 0; while g.phase != .finished && n < 60*300 { g.update(1/60); n += 1 }; times.append(g.player.finish ?? 300) }
                let a = times.reduce(0, +)/Float(max(1, times.count)), stars = EventSpec.trialTimes[t.id].filter { a <= $0 }.count
                print("  \(name.padding(toLength: 15, withPad: " ", startingAt: 0)) \(String(format: "%.1f s (%.1f to %.1f)", a, times.min() ?? 0, times.max() ?? 0)), \(stars) stars")
            }
        }
    }
    /// `--drift [runs]`: the skilled autopilot's Time Trial in each world, (a) drifting and then boosting on the straights, and
    /// (b) holding boost through its drifts as well. Drifting first should be at least as fast; prints both against the star times.
    static func drift(_ runs: Int) {
        var sums: [Float] = [0, 0]
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.autopilot = true; g.pilot = .skilled
            var line = "\(t.name.padding(toLength: 17, withPad: " ", startingAt: 0)) stars at \(EventSpec.trialTimes[t.id].map { Int($0) })"
            for (i, through) in [false, true].enumerated() { g.boostThrough = through; var times: [Float] = []; var drifts: [Float] = []
                for _ in 0..<runs { g.start(EventSpec(world: t.id, kind: .trial), on: w, ghost: []); var n = 0, d = 0; while g.phase != .finished && n < 60*300 { g.update(1/60); if g.player.driftDir != 0 { d += 1 }; n += 1 }; times.append(g.player.finish ?? 300); drifts.append(Float(d)/60) }
                let a = times.reduce(0, +)/Float(max(1, times.count)); sums[i] += a
                line += String(format: "   %@ %.2f s (%.2f-%.2f, drifting %.0f s)", through ? "(b) boost through" : "(a) drift, then boost", a, times.min() ?? 0, times.max() ?? 0, drifts.reduce(0, +)/Float(max(1, drifts.count))) }
            g.boostThrough = false; print(line)
        }
        print(String(format: "TOTAL (a) %.2f s   (b) %.2f s   (a) is %@ by %.2f s", sums[0], sums[1], sums[0] <= sums[1] ? "faster" : "SLOWER", abs(sums[1] - sums[0])))
    }
    static func balance(_ races: Int) {
        var done: Outcome?; let dt: Float = 1/60
        for t in Theme.all {
            let w = World(t), g = Game(world: w, racer: Racer.all[0], paint: Paint.all[0], trail: Trail.all[0], sound: nil); g.autopilot = true; g.onEvent = { if case .finished(let o, _) = $0 { done = o } }; print(t.name)
            for (name, p) in [("beginner", Pilot.beginner), ("never boosts", .casual), ("average", .average), ("skilled", .skilled)] {
                var places: [Int] = [], gaps: [Float] = [], leads = 0
                for _ in 0..<races { done = nil; g.pilot = p; g.start(EventSpec(world: t.id, kind: .race), on: w, ghost: [])
                    var n = 0, last = -1; while g.phase != .finished && n < 60*300 { g.update(dt); n += 1; if n % 30 == 0 && g.phase == .racing { let now = g.standings.firstIndex { $0 === g.player }!; if last >= 0 && now != last { leads += 1 }; last = now } }
                    let t0 = Date(); while done == nil && Date().timeIntervalSince(t0) < 3 { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
                    guard let o = done, let place = o.place, let mine = o.time else { print("  no result"); continue }; let others = o.rows.filter { $0.racer != 0 }.compactMap(\.time).sorted(); places.append(place + 1); gaps.append(others[0] - mine) }
                let avg = { (v: [Float]) in v.reduce(0, +)/Float(max(1, v.count)) }
                print("  \(name.padding(toLength: 15, withPad: " ", startingAt: 0)) places \(places)  average \(String(format: "%.1f", avg(places.map(Float.init))))  \(avg(gaps) > 0 ? "wins" : "behind the best rival") by \(String(format: "%.1f s (%.1f to %.1f)", abs(avg(gaps)), gaps.min() ?? 0, gaps.max() ?? 0)), \(leads/max(1, races)) place changes a race")
            }
        }
    }

    static func tourSave() -> Save { var s = Save(); s.coins = 640; s.stars = ["0-0": 3, "0-1": 2, "1-0": 2, "2-0": 1, "0-2": 3]; s.racers = [0,1,2]; s.fillMissions(); s.missions[0].progress = 40; s.bestTime["0-0"] = 78.4; return s }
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
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }; var log = ""; let pauseX: CGFloat = 400 // from the right edge
        Task { @MainActor in
            await wait(2.5)
            for (n, size) in [("small", NSSize(width: 1100, height: 760)), ("normal", NSSize(width: 1360, height: 850)), ("large", full.size)] {
                w.setFrame(NSRect(origin: full.origin, size: size), display: true); m.outcome = nil; m.go(.home); await wait(1.5); await snap(d, dir, n + "-1-home"); m.go(.garage); await wait(1.5); await snap(d, dir, n + "-2-garage"); m.setTab(.karts); m.pick(5); await wait(1.2); await snap(d, dir, n + "-2-karts"); m.save.coins = 5000; m.pick(6); m.confirmPick(); await wait(1.3); await snap(d, dir, n + "-10-new-kart"); m.dismissUnlock(); m.save.kart = nil; m.save.karts = nil; m.setTab(.trails); for k in Trail.all.indices { m.pick(k); await wait(k == 0 ? 2.6 : 1.5); await snap(d, dir, n + "-15-trail-\(k)") }; m.setTab(.racers)
                m.screen = .race; m.lesson = LessonCard(step: .drift, progress: 0.6); await wait(0.8); await snap(d, dir, n + "-11-lesson"); m.lesson = nil; m.screen = .home
                m.go(.home); _ = m.key(.mute, down: true); await wait(0.8); await snap(d, dir, n + "-4-muted"); m.setSettings(true); await wait(0.9); await snap(d, dir, n + "-5-settings"); m.askReset(); await wait(0.9); await snap(d, dir, n + "-14-reset"); m.cancelReset(); m.pressed = [123, 56]; m.setControls(true); await wait(0.9); await snap(d, dir, n + "-8-keyboard"); do { let c = GCController.withExtendedGamepad(), p = Pad(m, live: false); c.extendedGamepad!.buttonX.setValue(1); p.read(c.extendedGamepad!, from: c); await wait(0.6); await snap(d, dir, n + "-13-controller") }; m.setControls(false); m.setSettings(false); _ = m.key(.mute, down: true)
                m.screen = .race; func mouse(_ t: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) async { NSApp.postEvent(NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: w.frame.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: t == .mouseMoved ? 0 : 1, pressure: 1)!, atStart: false); await wait(0.1) }
                func check(_ ok: Bool, _ s: String) { log += "\(ok ? "PASS" : "FAIL") \(n): \(s)\n" }
                await mouse(.mouseMoved, 400, 400); await wait(3); await mouse(.mouseMoved, 402, 401); check(!m.pauseButton, "a nudge shows nothing"); await mouse(.mouseMoved, 440, 420); check(m.pauseButton, "moving the mouse shows the pause button"); await wait(0.6); await snap(d, dir, n + "-7-pause-button")
                await wait(1); await mouse(.mouseMoved, 480, 420); await wait(1.3); check(m.pauseButton, "it stays while the mouse is in use"); await wait(1.4); check(!m.pauseButton, "it fades once the mouse rests")
                await mouse(.mouseMoved, 520, 400); m.onPauseButton = true; await wait(2.8); check(m.pauseButton, "it stays under the pointer"); m.onPauseButton = false; await mouse(.mouseMoved, 560, 400); await wait(0.4)
                let x = w.frame.width - pauseX; await mouse(.leftMouseDown, x, 45); await mouse(.leftMouseUp, x, 45); await wait(0.5); check(m.paused, "clicking it pauses"); check(!m.pauseButton, "it is gone while paused"); m.paused = true; await wait(0.6); await snap(d, dir, n + "-6-pause"); m.padActive = false; m.padName = nil; m.sandbox = true; m.showRate = true; await wait(0.8); await snap(d, dir, n + "-9-sandbox"); m.sandbox = false; m.paused = false; await wait(1.5)
                var o = Outcome(spec: EventSpec(world: 0, kind: .race), place: 0, time: 61.2, tally: Tally(coins: 88), rows: (0..<6).map { ($0, 61.2 + Float($0)*2.1) })
                o.stars = 3; o.newStars = 3; o.starBonus = 180; o.prize = 120; o.isBest = true; o.unlocked = Theme.all[4].name; o.missions = m.save.missions
                m.go(.results); m.outcome = o; await wait(4.5); await snap(d, dir, n + "-3-results"); m.unlock = Unlock(kind: .world, id: 2); await wait(1.1); await snap(d, dir, n + "-12-new-world"); m.unlock = nil
            }
            try? log.write(toFile: dir + "/pause.txt", atomically: true, encoding: .utf8)
            exit(0)
        }
    }
    /// `--audit dir`: every screen's margins measured, with a screenshot of each (see `Measure.audit`). Quits with 1 if any is off.
    static func audit(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!
        Task { @MainActor in try? await Task.sleep(for: .seconds(3.5))
            let bad = await Measure.audit(m, wait: { try? await Task.sleep(for: .seconds($0)) }, snap: { await DevTools.snap(d, dir, $0) }, say: { print($0); fflush(stdout) })
            exit(bad == 0 ? 0 : 1) }
    }
    /// `--tank dir`: the boost tank's ring at each level, and while boosting in a drift.
    static func tank(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!
        Task { @MainActor in try? await Task.sleep(for: .seconds(3.5)); await TankTour.run(m, wait: { try? await Task.sleep(for: .seconds($0)) }, snap: { await DevTools.snap(d, dir, $0) }); exit(0) }
    }
    static func tour(_ d: AppDelegate, _ dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); let m = d.model!
        func snap(_ n: String) async { await DevTools.snap(d, dir, n) }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func tap(_ k: Key) { _ = m.key(k, down: true); _ = m.key(k, down: false) }
        Task { @MainActor in
            await wait(3.5); await snap("01-home"); tap(.down); tap(.down); tap(.confirm); await wait(1.8); await snap("02-garage"); tap(.right); tap(.right); tap(.right); tap(.right); await wait(1.5); await snap("03-garage-fox")
            tap(.down); tap(.right); tap(.right); await wait(1); await snap("04-paint"); tap(.down); tap(.down); await wait(1); await snap("05-trails"); tap(.back); await wait(1); m.homeIndex = 0; tap(.confirm); await wait(1.8); await snap("06-worlds")
            for k in 1...4 { tap(.right); await wait(2.4); await snap("07-world-\(k)") }; for _ in 0..<4 { tap(.left) }; await wait(1.5); tap(.up); tap(.up); tap(.confirm); await wait(3.2); await snap("08-countdown")
            m.game.run { $0.autopilot = true }; await wait(2.2); await snap("09-go"); await wait(7); await snap("10-race"); await wait(6); await snap("11-race"); tap(.back); await wait(1); await snap("12-pause"); tap(.back)
            let f0 = m.game.frames, t0 = Date(); while m.outcome == nil && Date().timeIntervalSince(t0) < 150 { await wait(0.5) }; print("Frames a second:", Double(m.game.frames - f0)/Date().timeIntervalSince(t0)); await wait(0.6); await snap("13-results-early"); await wait(3); await snap("14-results"); exit(0)
        }
    }
}
#endif
