import SceneKit

/// What a world hears about the race, so it can react to it.
struct Stage {
    var player = V3.zero, s: Float = 0, lead: Float = 0      // the player, and the furthest anyone has driven
    var racing = false, fresh = false                        // in a race at all; just starting, so nothing should fade in
    var progress: Float = 0, finalLap: Float = 0             // 0...1 through the race; 0...1 into its last lap
    var cheer: Float = 0, dt: Float = 0, calm = false        // a trick just landed; Reduce Motion
}

/// A little animal that notices you.
final class Resident {
    enum Habit { case wave, scatter, nap, sled([V3]), hop }
    let node: SCNNode, part: SCNNode?, other: SCNNode?, home: V3, yaw: Float, habit: Habit; var phase: Float, awake: Float = 0, lowered: Float?
    func phaseShift(_ p: Float) { phase = p }
    init(_ n: SCNNode, part p: SCNNode? = nil, other o: SCNNode? = nil, at h: V3, yaw y: Float, _ b: Habit, _ ph: Float) { node = n; part = p; other = o; home = h; yaw = y; habit = b; phase = ph; n.simdPosition = h; n.simdEulerAngles.y = y }
}

/// The moving showpieces and everything that changes while you race.
final class Life {
    var residents: [Resident] = [], risers: [(node: SCNNode, home: V3, lift: Float, phase: Float)] = [], meteors: [(node: SCNNode, from: V3, dir: V3, phase: Float)] = [], beam: SCNNode?
    var whale: (node: SCNNode, tail: SCNNode, s: Float, from: V3, across: V3, splash: [SCNParticleSystem], sprays: [SCNNode], ripple: SCNNode)?; var leap: Float = -1
    var splashed: V3?   // where the whale just landed, for the game to play a splash; it clears it
    var ripple: Float = -1   // seconds since the ripple where it landed began spreading, or -1
    static let ring = drawImage(128, 128) { c in c.setStrokeColor(CGColor(gray: 1, alpha: 1)); c.setLineWidth(14); c.strokeEllipse(in: CGRect(x: 10, y: 10, width: 108, height: 108)); c.setLineWidth(7); c.setStrokeColor(CGColor(gray: 1, alpha: 0.55)); c.strokeEllipse(in: CGRect(x: 32, y: 32, width: 64, height: 64)) }
    var mood: Float = 0.5, show: Float = 0
}

extension World {
    /// A flat, dry place beside the road, facing it. `f` is how far round the lap to look.
    func clearing(_ f: Float, _ side: Float, out: Float = 13, radius: Float = 6.5) -> (p: V3, yaw: Float, s: Float)? {
        let L = track.length
        for k in 0..<26 { let s = L*f + Float((k+1)/2)*5*(k % 2 == 0 ? 1 : -1), m = (s/L) - floor(s/L); var p = track.position(s, lateral: side*(track.half + out)); if track.isBridge(s) && theme.hasGround { continue }
            if [0.04, 0.33, 0.66, 0.965].contains(where: { abs($0 - m)*L < 11 + radius }) || abs(track.bend(s)) > 0.024 { continue } // stands and sharp corners
            if theme.hasGround { let (h, d) = track.terrain(p.x, p.z); if d < track.half + out - 2 || h < (theme.water ?? -99) + 1 { continue }; if [V3(3,0,0),V3(-3,0,0),V3(0,0,3),V3(0,0,-3)].contains(where: { abs(track.terrain(p.x+$0.x, p.z+$0.z).height - h) > 1.5 }) { continue }; p.y = h } else { p.y -= 0.6 }
            if track.terrain(p.x, p.z).distance < track.half + out - 3 || taken(p, radius) { continue }; reserved.append((p, radius)); let c = track.position(s); return (p, atan2(c.x - p.x, c.z - p.z), s) }
        return nil
    }
    func taken(_ p: V3, _ r: Float = 0) -> Bool { reserved.contains { let d = V2($0.0.x - p.x, $0.0.z - p.z); return simd_length_squared(d) < ($0.1 + r)*($0.1 + r) } }
    private func piece(_ scale: Float = 1, _ f: (inout Mesh) -> Void) -> SCNNode { var m = Mesh(); m.at(.zero, scale: scale, f); let n = SCNNode(geometry: m.geometry([leafMat])); n.renderingOrder = -20; return inked(n) }
    /// Places one animal at `local`, measured from a clearing: x across, z towards the road.
    private func settle(_ k: Critter, _ fur: Int, _ light: Int, scarf: Int? = nil, bow: Int? = nil, _ base: (p: V3, yaw: Float, s: Float), _ local: V3, turn: Float = 0, scale: Float = 1.25, _ habit: Resident.Habit = .wave, prop extra: ((inout Mesh) -> Void)? = nil) {
        let q = simd_quatf(angle: base.yaw, axis: V3(0,1,0)).act(local); var p = base.p + q; if theme.hasGround && local.y == 0 { p.y = height(p) }
        let n = piece(scale) { m in extra?(&m); m.critter(k, fur, light, scarf: scarf, bow: bow) }; var arm: SCNNode? = nil
        if k != .duck && k != .penguin { let a = piece(scale) { $0.wavingArm(fur) }; a.simdPosition = V3(0.42,0.92,0.08)*scale; n.addChildNode(a); arm = a }
        root.addChildNode(n); life.residents.append(Resident(n, part: arm, at: p, yaw: base.yaw + turn, habit, rng2.f(0,1)))
    }

    /// Chosen before the trees, so nothing grows through it.
    func settleLife() {
        let t = theme, L = track.length, H = track.half
        switch t.id {
        case 0: windmillGate(0.905)
        case 1: callWhale(0.535)
        case 2: lanternFestival(0.478, 0.565)
        case 3: iceCave(0.452, 0.512)
        default: ringedPlanet(0.245)
        }
        // Market stalls, each with a shopkeeper
        let keeper: [(Critter, Int, Int, Int?)] = [(.cat,0xFFFDF8,0xFFFFFF,0xFF7DBA),(.cat,0xFFF1E0,0xFFFFFF,0xFF8CC4),(.frog,0xAEE0AA,0xF3FBDD,nil),(.penguin,0x8C9CD8,0xFFFFFF,nil),(.bunny,0xE6DCFF,0xFFFFFF,0xFF9DBB)]
        for (k, (f, side)) in ([(0.075,1),(0.35,-1),(0.6,1),(0.8,-1)] as [(Float, Float)]).enumerated() { guard let c = clearing(f, side, out: 13.5, radius: 5) else { continue }; var g = rng2; _ = rng2.next(); footing(c.p, 4.6); let a = k % 2 == 0 ? t.accent : t.id == 0 ? 0x7CC4E8 : t.accent2
            prop(c.p, yaw: c.yaw, scale: 1.5) { $0.stall(t.id, a, t.id == 2 ? 0xFFB07A : 0xFFB4EA, &g) }; let q = keeper[t.id]; settle(q.0, q.1, q.2, scarf: a, bow: q.3, c, V3(0.3,1,-0.35)) }
        switch t.id {
        case 0:
            for (f, side) in [(0.12,-1),(0.69,1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 12.5) else { continue }; prop(c.p + V3(0,0.06,0), yaw: c.yaw, scale: 1.35) { $0.picnic() }
                settle(.bunny, 0xFFF6EE, 0xFFFFFF, scarf: 0xFF9DB4, c, V3(-3.2,0,-0.6), turn: 1.2); settle(.bunny, 0xEBD2BA, 0xFFF8F0, scarf: 0x9FD4F0, c, V3(3.1,0,-0.9), turn: -1.2); settle(.bunny, 0xD9CCF3, 0xFFFFFF, c, V3(0.2,0,-3.4), scale: 0.95) }
            for (f, side) in [(0.2,1),(0.46,1),(0.95,-1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 10, radius: 4) else { continue }; settle(.duck, 0xFFFDF6, 0xF1EAE0, c, .zero, turn: 1.5, scale: 1.2, .scatter); for k in 1..<5 { settle(.duck, 0xFFF0B8, 0xFFE6A0, c, V3(-Float(k)*1.05 - 0.4,0,Float(k % 2)*0.5 - 0.2), turn: 1.5, scale: 0.62, .scatter) } }
        case 1:
            for (f, side) in [(0.1,1),(0.9,1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 13, radius: 6) else { continue }; let fur = f < 0.5 ? 0xFFF1E0 : 0xF3B98C // a cat asleep on the dock
                prop(c.p, yaw: c.yaw) { m in for k in 0..<9 { m.box(V3(Float(k)*0.78 - 3.1,0.62,0), V3(0.7,0.16,4.4), lin(0xC79A70)*(0.9 + 0.06*Float(k % 3)), round: 0.05) }; for x: Float in [-3.2,3.2] { for z: Float in [-2,2] { m.tube(0.2, 2.1, lin(0x9A6C50), at: V3(x,-0.6,z), seg: 8); m.spin([(0.24,1.25),(0.24,1.4),(0.2,1.4),(0.2,1.25)], lin(0xFFF3E2), seg: 8, at: V3(x,0,z)) } }; m.box(V3(-2.1,1.15,-0.9), V3(1.2,0.95,1.2), lin(0xD9AE80), round: 0.06); m.ball(V3(2.3,1,-1.2), V3(0.6,0.36,0.6), lin(0xF3E3CC), seg: 12) }
                let n = piece(1.5) { $0.sleepingCat(fur, 0xFFFFFF) }, a = piece(1.5) { $0.catHead(fur, 0xFFFFFF, awake: false) }, b = piece(1.5) { $0.catHead(fur, 0xFFFFFF, awake: true) }; for h in [a, b] { h.simdPosition = V3(0.72,0.18,0.5)*1.5; n.addChildNode(h) }; b.isHidden = true
                root.addChildNode(n); life.residents.append(Resident(n, part: a, other: b, at: c.p + V3(0,0.7,0) + simd_quatf(angle: c.yaw, axis: V3(0,1,0)).act(V3(0.4,0,0.9)), yaw: c.yaw, .nap, rng2.f(0,1))) }
            for (f, side) in [(0.16,1),(0.63,1),(0.7,-1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 11, radius: 5) else { continue }; settle(.duck, 0xFFFFFF, 0xCFD6E6, c, .zero, turn: 1.4, scale: 1.1, .scatter); settle(.duck, 0xFFFFFF, 0xCFD6E6, c, V3(-1.8,0,0.7), turn: 1.8, scale: 1, .scatter); settle(.duck, 0xFFFFFF, 0xCFD6E6, c, V3(1.7,0,-0.6), turn: 0.6, scale: 1.05, .scatter) }
            if let c = clearing(0.22, -1, out: 12.5) { prop(c.p, yaw: c.yaw, scale: 1.2) { $0.parasol(0xFF9AA8) }; settle(.mouse, 0xF6DCCB, 0xFFF8F0, scarf: 0x62D4CE, c, V3(1.9,0,1.2)); settle(.mouse, 0xE4D6E8, 0xFFFFFF, c, V3(-2.6,0,0.4), scale: 1.05) }
        case 2:
            for (f, side) in [(0.11,-1),(0.64,1),(0.87,1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 12.5) else { continue } // tea under a lantern
                prop(c.p, yaw: c.yaw, scale: 1.2) { m in m.tube(0.95, 0.12, lin(0x7C5672), at: V3(0,0.62,0), seg: 16); m.tube(0.14, 0.64, lin(0x5E4258), seg: 8); m.ball(V3(0,0.95,0), V3(0.26,0.21,0.26), lin(0xBFD8F2), seg: 12); m.smoke(V3(0,1.2,0), steam: true, 0.2); for k in 0..<3 { let a = Float(k)*2.09; m.spin([(0.07,0.75),(0.12,0.92)], lin(0xFFE3EE), seg: 8, at: V3(cos(a)*0.6,0,sin(a)*0.6)) } }
                settle(.mouse, 0xD8CCEA, 0xFFFFFF, scarf: 0xFF9AC0, c, V3(-2.1,0,-0.2), turn: 1.3); settle(.bunny, 0xFFF0F6, 0xFFFFFF, scarf: 0x8FC8F0, c, V3(2.1,0,-0.2), turn: -1.3) }
            pond(14)
        case 3:
            for (f, side) in [(0.14,-1),(0.58,1),(0.82,-1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 15, radius: 8) else { continue } // penguins sledding down a little hill
                let q = simd_quatf(angle: c.yaw, axis: V3(0,1,0)); prop(c.p + q.act(V3(-6.6,-0.5,-2)), yaw: c.yaw) { m in m.ball(.zero, V3(4.2,3.9,3.6), lin(0xAFC3E8), top: lin(0xDCE6F8), bump: 0.05, seg: 22) }
                let path = (0...14).map { k -> V3 in let u = Float(k)/14, x = -6.6 + u*13; var p = c.p + q.act(V3(x,0,-2 + sin(u*3)*0.8)); p.y = height(p); let hill = 1 - pow((x + 6.6)/4.2, 2); if hill > 0 { p.y = max(p.y, c.p.y - 0.5 + 3.9*sqrt(hill)) }; return p }
                for k in 0..<3 { settle(.penguin, [0x7F8FD0,0x9C8CD4,0x6FA6CC][k], 0xFFFFFF, scarf: [0xFF8FA8,0x8CF0C0,0xFFC0A0][k], c, V3(Float(k),0,0), scale: k == 2 ? 0.95 : 1.15, .sled(path)) { $0.sled([0xE8667E,0x5FB4E0,0xA98BEA][k]) }; life.residents.last!.phaseShift(Float(k)/3) }
                settle(.bunny, 0xFFFFFF, 0xFFFFFF, scarf: 0x48C6F0, c, V3(4.6,0,2.4)) }
            if let c = clearing(0.7, 1, out: 12.5) { prop(c.p, yaw: c.yaw, scale: 0.95) { $0.snowman() }; settle(.penguin, 0x7F8FD0, 0xFFFFFF, scarf: 0xFFD0A0, c, V3(2.4,0,0.6), turn: -0.9); settle(.mouse, 0xF1E4DA, 0xFFFFFF, scarf: 0xFF8FA8, c, V3(-2.5,0,0.3), turn: 0.9) }
        default:
            for (f, side) in [(0.12,1),(0.43,1),(0.68,-1),(0.93,-1)] as [(Float, Float)] { guard let c = clearing(f, side, out: 12) else { continue }; footing(c.p, 4.2); settle(.bunny, 0xEFE6FF, 0xFFFFFF, scarf: 0xFF9BDC, c, V3(-1.4,0,0.6)); settle(.mouse, 0xCFE4FF, 0xFFFFFF, scarf: 0x9CEBFF, c, V3(1.5,0,0.2)); if f > 0.5 { settle(.cat, 0xFFE4F4, 0xFFFFFF, bow: 0xFF7FA6, c, V3(0.1,0,-1.8), scale: 1) } }
        }
        // The world's own finale
        if t.id == 0 { for k in 0..<6 { if let c = clearing([0.03,0.15,0.4,0.55,0.74,0.87][k], k % 2 == 0 ? -1 : 1, out: 30, radius: 6) { let col = [(0xFF8FB0,0xFFF8EE),(0x7CC4E8,0xFFF8EE),(0xC0A4F4,0xFFE3EE)][k % 3], n = piece(1.7) { $0.balloon(col.0, col.1) }; root.addChildNode(n); life.risers.append((n, c.p + V3(0,5.2,0), 46, Float(k)*0.11)) } } }
        if t.id == 2 { for k in 0..<5 { let p = track.position(L*(0.46 + Float(k)*0.03), lateral: (k % 2 == 0 ? 1 : -1)*(H + 26)); var g = rng2; _ = rng2.next(); let n = piece { m in for _ in 0..<12 { let o = V3(g.f(-18,18), g.f(-7,7), g.f(-14,14)); m.glow = 4; m.spin([(0.5,0),(0.8,0.65),(0.75,1.5),(0.3,1.9)], lin(g.pick([0xFF9A86,0xFFB494,0xFF8FB8])), top: lin(0xFFD0B0), seg: 10, at: o, smoothRings: true); m.glow = 0 } }; n.castsShadow = false; root.addChildNode(n); life.risers.append((n, p - V3(0,14,0), 62, Float(k)*0.06)) } }
        if t.id == 4 { let img = drawImage(8, 128) { c in c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [NSColor.black.cgColor, rgb(0xC79CFF).cgColor, NSColor.white.cgColor] as CFArray, locations: [0, 0.8, 1])!, start: .zero, end: CGPoint(x: 0, y: 128), options: []) }
            for k in 0..<6 { let a = Float(k)*1.05, p = SCNPlane(width: 1.6, height: 62), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.blendMode = .add; m.isDoubleSided = true; m.writesToDepthBuffer = false; p.materials = [m]; let n = SCNNode(geometry: p); n.castsShadow = false; n.isHidden = true; root.addChildNode(n); life.meteors.append((n, V3(cos(a)*460, 230 + Float(k % 3)*45, sin(a)*460), simd_normalize(V3(-sin(a) - 0.3*cos(a), -0.42, cos(a) - 0.3*sin(a))), Float(k)*0.37)) } }
    }
    /// Without ground, roadside things stand on a little floating island.
    private func footing(_ p: V3, _ r: Float) { guard !theme.hasGround else { return }; prop(p) { m in m.ball(V3(0,-0.75,0), V3(r,0.78,r), lin(0xC9A8F0), top: lin(0xF3DDFF), seg: 20); m.ball(V3(0,-1.8,0), V3(r*0.72,1.6,r*0.72), lin(0x7A62C8), top: lin(0xB795EC), bump: 0.12, seg: 16) } }
    /// Frogs on lily pads along the river.
    private func pond(_ count: Int) {
        var n = 0; for _ in 0..<900 where n < count { let p = track.position(rng2.f(0.27,0.33)*track.length, lateral: rng2.f(-34,34)), q = V3(p.x, theme.water!, p.z), (h, d) = track.terrain(p.x, p.z); if h > theme.water! - 1 || d < track.half + 3 || taken(q, 1.4) { continue }; reserved.append((q, 1.4)); n += 1; let r = rng2.f(1,1.6), y = rng2.f(0,6), f = n % 3 == 0
            prop(q, yaw: y) { $0.lilyPad(r, flower: !f) }; if f { settle(.frog, 0x9FDCA0, 0xF3FBDD, (p: q, yaw: y, s: 0), V3(0,0.06,0), scale: 0.85, .hop) } }
    }
    /// Smoke from the chimney, washing or firewood at the side, and a mailbox by the door.
    func homely(_ p: V3, _ yaw: Float, _ scale: Float) {
        var g = rng2; _ = rng2.next(); let q = simd_quatf(angle: yaw, axis: V3(0,1,0)); func spot(_ o: V3) -> V3 { var w = p + q.act(o*scale); w.y = height(w); return w }
        prop(p, yaw: yaw, scale: scale) { $0.smoke(V3(1.8,7.3,-0.9), g.f(0,1)) }
        let a = spot(V3(7.4,0,-0.6)), b = spot(V3(2.1,0,4.8)); if track.terrain(a.x, a.z).distance > track.half + 9, abs(a.y - p.y) < 1.6, theme.water == nil || a.y > theme.water! + 1 { prop(a, yaw: yaw + 0.5, scale: 1.1) { theme.road == .snow ? $0.woodpile(&g) : $0.laundry(&g) } }
        if track.terrain(b.x, b.z).distance > track.half + 8, theme.water == nil || b.y > theme.water! + 0.8 { prop(b, yaw: yaw + 0.2, scale: 1.15) { $0.mailbox(g.pick([0xF08098,0x7CB8DC,0xA993DC])) } }
    }

    // MARK: Showpieces

    /// Strawberry Meadow: a giant windmill that straddles the road.
    private func windmillGate(_ f: Float) {
        let s = track.length*f, o = track.position(s), yaw = track.heading(s), W = track.half + 6.6, D: Float = 8, stone = lin(0xF3E4CF), warm = lin(0xFFF6E8), rose = lin(0xF08CA4), deck: Float = 18; reserved.append((o, 30)); var g = SeededRNG(311)
        prop(o, yaw: yaw) { m in
            for x: Float in [-1,1] { m.box(V3(x*(W + 4),6.5,0), V3(8,21,D*2), stone*0.92, round: 1.1, top: warm); m.box(V3(x*(W + 4),-0.2,0), V3(9.4,3,D*2 + 1.4), lin(0xC9B4B4), round: 0.5); for z: Float in [-1,1] { for y: Float in [6.4,11.4] { m.at(V3(x*(W + 4.2),y,z*D), yaw: z > 0 ? 0 : .pi, scale: 1.9) { $0.pane(false); $0.windowBox(&g) } }; for k in 0..<5 { m.ball(V3(x*(W + 4 + g.f(-3.6,3.6)),0.9 + g.f(0,0.6),z*(D + g.f(0.5,1.3))), V3(g.f(1,1.6),g.f(0.8,1.3),1), lin(0x4A9A50), top: lin(0xA8D867), bump: 0.12, seg: 9); m.ball(V3(x*(W + 0.8 + Float(k)*1.6),2.3,z*(D + 1.5)), 0.22, lin(k % 2 == 0 ? 0xFF9DBB : 0xFFFFFF), seg: 6) } } }
            let n = 22; func arc(_ k: Int) -> V3 { let a = Float(k)/Float(n) * .pi; return V3(cos(a)*W, 4.4 + sin(a)*9.6, 0) } // the arch itself
            for k in 0..<n { let a = arc(k), b = arc(k+1), mid = (a + b)/2, d = simd_normalize(V3(mid.x/W, (mid.y - 4.4)/9.6, 0)); m.leaf(a + V3(0,0,-D), b + V3(0,0,-D), b + V3(0,0,D), a + V3(0,0,D), stone*0.82, normal: -d)
                for z: Float in [-D, D] { let nn = V3(0,0,z > 0 ? 1 : -1); m.leaf(a + V3(0,0,z), b + V3(0,0,z), V3(b.x,deck - 0.9,z), V3(a.x,deck - 0.9,z), stone*0.95, normal: nn, tip: warm); m.leaf(a + V3(0,0,z*1.04), b + V3(0,0,z*1.04), b + d*1.7 + V3(0,0,z*1.04), a + d*1.7 + V3(0,0,z*1.04), k % 2 == 0 ? rose : warm, normal: nn); m.leaf(a + d*1.7 + V3(0,0,z*1.04), b + d*1.7 + V3(0,0,z*1.04), b + d*1.7 + V3(0,0,z*0.98), a + d*1.7 + V3(0,0,z*0.98), rose, normal: d) } }
            m.box(V3(0,deck,0), V3(W*2 + 17.5,1.8,D*2 + 2), lin(0xE3CDBB), round: 0.4, top: warm) // terrace with a fence and flower tubs
            for z: Float in [-1,1] { for k in 0..<16 { let x = (Float(k)/15*2 - 1)*(W + 8); m.box(V3(x,deck + 1.7,z*(D + 0.4)), V3(0.3,1.8,0.3), warm, round: 0.06) }; m.box(V3(0,deck + 2.5,z*(D + 0.4)), V3(W*2 + 16.4,0.28,0.4), warm, round: 0.1); for k in 0..<5 { let x = (Float(k)/4*2 - 1)*(W + 2); m.badgeTub(V3(x,deck - 0.3,z*(D + 1.35)), &g) } }
            m.at(V3(0,deck + 1,0), yaw: .pi, scale: 2.55) { $0.windmill() }
        }
        var b = Mesh(); b.at(.zero, scale: 2.55) { $0.windmillBlades() }; let front = simd_quatf(angle: yaw + .pi, axis: V3(0,1,0)); spinner(b, at: o + V3(0,deck + 1 + 9.18*2.55,0) + front.act(V3(0,0,2.3*2.55)), yaw: yaw + .pi, speed: 0.42)
    }
    /// Mochi Bay: a whale that leaps over the bridge as you arrive.
    private func callWhale(_ f: Float) {
        if let s = whaleSpot(f) { whale(at: s) }
        lighthouse()
    }
    /// Where the whale can leap across the road from sea to sea: over a bridge, both splashes in open water, and never through land.
    /// The original track's spot is the first one tried; a drawn track may have to look further, or go without a whale.
    private func whaleSpot(_ f: Float) -> Float? {
        guard let sea = theme.water else { return nil }; let L = track.length
        func fits(_ s: Float) -> Bool {
            guard track.isBridge(s) else { return false }; let r = Track.right(track.tangent(s)), c = track.position(s), o = V3(c.x,0,c.z) - r*36
            for x: Float in [-31,31] { if height(V3(c.x,0,c.z) + r*x) > sea - 1.5 { return false } } // both splashes land in water
            for k in 0...50 { let u = Float(k)/50, p = o + r*72*u, y = -8 + 33*(1 - pow(u*2 - 1, 2)), h = height(p); if h > sea - 0.5 && y < h + 3 { return false } } // and the arc clears any land
            return true }
        for k in 0...400 { for side: Float in k == 0 ? [1] : [1, -1] { let s = (L*f + side*Float(k)*L/800 + L).truncatingRemainder(dividingBy: L); if fits(s) { return s } } }
        return nil
    }
    private func whale(at s: Float) {
        let n = SCNNode(), body = piece(1.6) { $0.whale() }, tail = piece(1.6) { $0.whaleTail() }; tail.simdPosition = V3(0,0.1,-4.6)*1.6; n.addChildNode(body); n.addChildNode(tail); n.isHidden = true; root.addChildNode(n)
        let r = Track.right(track.tangent(s)), c = track.position(s); var sys: [SCNParticleSystem] = [], nodes: [SCNNode] = []
        for x: Float in [-1,1] { let p = SCNParticleSystem(); p.particleImage = KartDot.image; p.birthRate = 0; p.particleLifeSpan = 1.5; p.particleLifeSpanVariation = 0.5; p.particleSize = 0.34; p.particleSizeVariation = 0.26; p.particleVelocity = 15; p.particleVelocityVariation = 7; p.emittingDirection = SCNVector3(0,1,0); p.spreadingAngle = 34; p.acceleration = SCNVector3(0,-17,0); p.particleColor = rgb(0xFFF4F0); p.isLightingEnabled = false; p.blendMode = .alpha; p.emitterShape = SCNTorus(ringRadius: 3.6, pipeRadius: 0.5)
            if x > 0 { p.particleVelocity = 18; p.particleSize = 0.4; p.emitterShape = SCNTorus(ringRadius: 4.4, pipeRadius: 0.6) } // the landing is a belly-flop, a little bigger than the takeoff
            let fade = CAKeyframeAnimation(); fade.values = [0.95,0.8,0]; p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]; let e = SCNNode(); e.simdPosition = V3(c.x,theme.water! + 0.2,c.z) + r*x*31; e.addParticleSystem(p); root.addChildNode(e); sys.append(p); nodes.append(e) }
        let ring = SCNNode(geometry: SCNPlane(width: 12, height: 12)), rm = SCNMaterial(); rm.lightingModel = .constant; rm.diffuse.contents = Life.ring; rm.blendMode = .alpha; rm.writesToDepthBuffer = false; rm.isDoubleSided = true; ring.geometry!.materials = [rm]; ring.castsShadow = false; ring.renderingOrder = 11 // just after the sea (10), which would otherwise cover it
        ring.simdPosition = nodes[1].simdPosition + V3(0,0.5,0); ring.simdEulerAngles.x = -.pi/2; ring.opacity = 0; ring.isHidden = true; root.addChildNode(ring) // a soft ring spreading out where it lands
        life.whale = (n, tail, s, V3(c.x,0,c.z) - r*36, r*72, sys, nodes, ring)
    }
    private func lighthouse() {
        // The lighthouse beam comes on as the sun goes down
        let cone = SCNCone(topRadius: 0.8, bottomRadius: 15, height: 150), m = SCNMaterial(); m.lightingModel = .constant; m.blendMode = .add; m.writesToDepthBuffer = false; m.isDoubleSided = true; m.diffuse.contents = drawImage(4, 128) { c in c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [NSColor.black.cgColor, rgb(0x6A5238).cgColor] as CFArray, locations: nil)!, start: .zero, end: CGPoint(x: 0, y: 128), options: []) }; cone.materials = [m, SCNMaterial.clearCap, SCNMaterial.clearCap]
        let q = SCNNode(geometry: cone), hold = SCNNode(), l = V3(178,0,-48); q.simdEulerAngles.x = .pi/2; q.simdPosition = V3(0,0,-76); q.castsShadow = false; hold.addChildNode(q); hold.simdPosition = V3(l.x, max(height(l), 0.5) + 17.6*1.7, l.z); root.addChildNode(hold); life.beam = hold
    }
    /// Lantern Garden: a street of hanging lanterns.
    private func lanternFestival(_ f0: Float, _ f1: Float) {
        let L = track.length, H = track.half + 7.2; var s = L*f0, row = 0
        while s < L*f1 { let a = track.position(s, lateral: -H), b = track.position(s, lateral: H), d = b - a; reserved.append((a, 3)); reserved.append((b, 3))
            prop(a) { m in for o in [V3.zero, d] { m.spin([(0.34,-1.4),(0.24,0.4),(0.18,12.4)], lin(0xC8486A), seg: 10, at: o); m.ball(o + V3(0,12.5,0), 0.36, lin(0xFFC79A), seg: 10) }
                func y(_ u: Float) -> Float { 12 - 1.5*4*u*(1-u) }; m.rope((0...12).map { let u = Float($0)/12; return d*u + V3(0,y(u),0) }, [0.05], lin(0x6B3B5E), seg: 4); let n = row % 2 == 0 ? 5 : 4
                for k in 0..<n { let u = (Float(k) + (n == 5 ? 0.5 : 1))/Float(n == 5 ? 5 : 5), o = d*u + V3(0, y(u) - 1.15, 0), c = [0xF45A50,0xF27AA6,0xF58A58,0xA878F4][(k + row) % 4]; m.sway = 0.18; m.glow = 5000 + s; m.spin([(0.34,-0.85),(0.72,-0.5),(0.86,0),(0.72,0.5),(0.34,0.85)], lin(c)*0.75, top: mix(lin(c), lin(0xFFC8A0), 0.45), seg: 14, at: o, smoothRings: true); m.glow = 0; for e: Float in [-0.95,0.78] { m.tube(0.36, 0.17, lin(0x5E3654), at: o + V3(0,e,0), seg: 10) }; m.tube(0.05, 0.6, lin(0xFF9AB0), at: o - V3(0,1.5,0), seg: 5); m.sway = 0 } }
            row += 1; s += 11 }
        for (k, u) in [Float(0.12),0.42,0.75].enumerated() { let side: Float = k % 2 == 0 ? 1 : -1; guard let c = clearing(mix(f0, f1, u), side, out: 12.5, radius: 5) else { continue }; var g = rng2; _ = rng2.next(); prop(c.p, yaw: c.yaw, scale: 1.5) { $0.stall(2, [0xE2506A,0x7C6CE0,0xE87CA8][k], 0xFFB07A, &g) }; settle([.cat,.mouse,.bunny][k], 0xFFF0E6, 0xFFFFFF, scarf: 0xFF8FB0, bow: k == 0 ? 0xFF7DBA : nil, c, V3(0.3,1,-0.35)); settle(.frog, 0xAEE0AA, 0xF3FBDD, scarf: 0xFFB8A0, c, V3(4.6,0,1.4)); settle(.mouse, 0xE2D4F4, 0xFFFFFF, c, V3(-4.5,0,1.8), scale: 1.05) }
    }
    /// Aurora Peak: the road runs through a cave of glowing ice.
    private func iceCave(_ f0: Float, _ f1: Float) {
        let L = track.length, n = 22, seg = 16, W = track.half + 7.6, top: Float = 13, deep = lin(0x3C86D8), mid = lin(0x7CC4F4), pale = lin(0xD9F5FF), snow = lin(0xDCE6F8), shade = lin(0xAFC3E8); var g = SeededRNG(88); cave = (L*f0, L*f1)
        for k in 0...8 { reserved.append((track.position(L*mix(f0, f1, Float(k)/8)), W + 7)) }
        func at(_ u: Float, _ a: Float, _ grow: Float, _ jit: Float) -> V3 { let flare = 1 + 0.2*pow(abs(u*2 - 1), 7); return track.position(L*mix(f0, f1, u), lateral: cos(a)*(W*flare*jit + grow), up: a < 0 || a > .pi ? -4 : sin(a)*(top*flare*jit + grow)) }
        var inner: [[V3]] = [], outer: [[V3]] = []
        for i in 0...n { let u = Float(i)/Float(n); inner.append((0...seg).map { j in at(u, mix(-0.12, .pi + 0.12, Float(j)/Float(seg)), 0, 1 + g.f(-0.065,0.065)) }); outer.append((0...seg).map { j in let a = mix(-0.1, .pi + 0.1, Float(j)/Float(seg)); return at(u, a, 2.4 + 2.6*noise(u*7 + 3, a*2.2 + 8)*(1 - 0.5*pow(abs(u*2 - 1), 4)), 1) }) }
        var m = Mesh(); m.glow = 0.42
        for i in 0..<n { let c = track.position(L*mix(f0, f1, (Float(i) + 0.5)/Float(n)), up: 4); for j in 0..<seg { let p0 = inner[i][j], p1 = inner[i+1][j], p2 = inner[i+1][j+1], p3 = inner[i][j+1], q = (p0 + p1 + p2 + p3)/4; var nn = simd_normalize(simd_cross(p1 - p0, p3 - p0)); if simd_dot(nn, c - q) < 0 { nn = -nn }; let h = clamp((q.y - c.y + 5)/17 + g.f(-0.16,0.16), 0, 1); m.leaf(p0, p1, p2, p3, (h < 0.5 ? mix(deep, mid, h*2) : mix(mid, pale, h*2 - 1))*mix(1, 0.5, sin(Float(i)/Float(n) * .pi)), normal: nn) } } // deeper blue inside
        for _ in 0..<54 { let i = Int(g.f(0, Float(n))), j = Int(g.f(5, Float(seg) - 4)), p = inner[i][j], h = g.f(0.9,2.6), r = 0.16 + h*0.13; m.spin([(0,-h),(r*0.55,-h*0.45),(r,0.5)], pale, top: mid, seg: 6, at: p) }
        for e in [0, n] { for j in 0..<seg { let p = inner[e][j], q = inner[e][j+1], d = track.tangent(L*(e == 0 ? f0 : f1))*(e == 0 ? -1 : 1); m.glow = 0.16; m.leaf(p, q, outer[e][j+1], outer[e][j], pale, normal: d, tip: snow); if j > 2 && j < seg - 3 { for t in [Float(0.2),0.6] { let o = mix(p, q, t) + d*0.3, h = g.f(1,2.9)*(1 - 0.35*abs(Float(j)/Float(seg)*2 - 1)); m.glow = 0.4; m.spin([(0,-h),(0.2,-h*0.4),(0.38,0.6)], pale, top: snow, seg: 7, at: o) } } } }
        m.glow = 0; let b0 = m.p.count
        for i in 0...n { for j in 0...seg { let p = outer[i][j], a = outer[max(0,i-1)][j], b = outer[min(n,i+1)][j], c = outer[i][max(0,j-1)], d = outer[i][min(seg,j+1)]; var nn = simd_normalize(simd_cross(b - a, d - c)); if simd_dot(nn, p - track.position(L*mix(f0, f1, Float(i)/Float(n)))) < 0 { nn = -nn }; m.vertex(p, nn, mix(shade, snow, smooth(-0.1, 0.8, nn.y))) } }
        for i in 0..<n { for j in 0..<seg { let u = UInt32(b0 + i*(seg+1) + j), v = u + UInt32(seg+1); m.i += [u,u+1,v,u+1,v+1,v,u,v,u+1,u+1,v,v+1] } }
        for k in 0..<18 { let u = (Float(k) + 0.5)/18, side: Float = k % 2 == 0 ? 1 : -1, p = track.position(L*mix(f0, f1, u), lateral: side*(W - 1.4), up: -0.3), c = [(0x3FA8F0,0xC8F4FF),(0x8A7CF4,0xEBDCFF),(0x3CD0B8,0xD0FFF0)][k % 3]; let y = g.f(0,6), sc = g.f(0.75,1.5); m.at(p, yaw: y, scale: sc) { $0.crystal(c.0, c.1, &g, glow: 1.15) } }
        for e in [f0, f1] { for side: Float in [-1,1] { for k in 0..<3 { let p = track.position(L*e + (e == f0 ? -1 : 1)*Float(k)*3.4, lateral: side*(W + 3.4 + Float(k)*1.5), up: -0.8); m.ball(p, V3(5.2 - Float(k),4.4 - Float(k)*1.1,4.4 - Float(k)*0.6), shade, top: snow, bump: 0.09, seg: 16) } } }
        add(m, leafMat, shadow: false) // sunlight still reaches the karts, so they never get lost in the dark
    }
    /// Stardust Skyway: pass a planet so closely that its rings arch over the road.
    private func ringedPlanet(_ f: Float) {
        let s = track.length*f, road = track.position(s), t = track.tangent(s); var out = Track.right(t); if simd_dot(out, V3(road.x,0,road.z)) < 0 { out = -out }
        let R: Float = 33, c = road + out*55 - V3(0,4,0), n = piece { m in m.at(.zero, pitch: 0.3, roll: -0.2) { $0.planet(0xFFA9CF, 0xFFE2C4, r: R, rings: false) }; var g = SeededRNG(12); m.glow = 0.2; for _ in 0..<16 { let d = simd_normalize(V3(g.f(-1,1), g.f(-0.8,0.9), g.f(-1,1))), q = simd_quatf(from: V3(0,1,0), to: d), r = g.f(1.6,4.2); for k in 0..<18 { let a0 = Float(k)/18*6.2832, a1 = Float(k+1)/18*6.2832; func e(_ a: Float, _ r: Float, _ u: Float) -> V3 { let v = simd_normalize(d*R + q.act(V3(cos(a)*r,0,sin(a)*r))); return v*(R + u) }; m.tri(d*(R + 0.06), e(a0,r,0.08), e(a1,r,0.08), lin(0xEE8DBE), normal: d); m.leaf(e(a0,r,0.06), e(a1,r,0.06), e(a1,r*1.22,0.3), e(a0,r*1.22,0.3), lin(0xFFD3E6), normal: d) } } }
        n.castsShadow = false; n.simdPosition = c; root.addChildNode(n); reserved.append((c, R + 6))
        let ring = piece { m in m.glow = 0.5; var g = SeededRNG(7)
            for (r0, r1, col) in [(Float(1.36),Float(1.5),0xFFE6CC),(1.53,1.72,0xFFC0E4),(1.75,1.88,0xC7E4FF),(1.92,2.0,0xE4D0FF)] { for k in 0..<120 { let a0 = Float(k)/120*6.2832, a1 = Float(k+1)/120*6.2832; m.leaf(V3(cos(a0)*R*r0,sin(a0)*R*r0,0), V3(cos(a1)*R*r0,sin(a1)*R*r0,0), V3(cos(a1)*R*r1,sin(a1)*R*r1,0), V3(cos(a0)*R*r1,sin(a0)*R*r1,0), lin(col)*(0.9 + 0.1*sin(Float(k)*0.7)), normal: V3(0,0,1)) } }
            for k in 0..<90 { let a = Float(k)/90*6.2832 + g.f(-0.03,0.03), r = R*g.f(1.34,2.06), z = g.f(0.5,1.3); m.glow = 0.9; m.ball(V3(cos(a)*r,sin(a)*r,g.f(-1.2,1.2)), V3(z,z*0.8,z*0.7), lin(g.pick([0xFFF0DC,0xFFCBEA,0xCFEBFF])), bump: 0.2, seg: 7) } }
        ring.castsShadow = false; let h = SCNNode(); h.simdPosition = c; let up = simd_normalize(-out*cos(0.4) + V3(0,1,0)*sin(0.4)); h.simdOrientation = simd_quatf(from: V3(0,0,1), to: simd_normalize(simd_cross(t, up))); h.addChildNode(ring); root.addChildNode(h); turn(ring, 0.05)
    }

    // MARK: Every frame

    func live(_ time: Float, _ camera: V3, _ st: Stage) {
        let l = life, dt = st.dt
        l.mood = st.fresh ? st.progress : l.mood + ((st.racing ? st.progress : 0.5) - l.mood)*ease(0.9, dt); l.show = st.fresh ? 0 : l.show + ((st.racing ? st.finalLap : 0) - l.show)*ease(1.2, dt)
        for r in l.residents {
            let far = simd_distance_squared(r.home, camera) > 130*130; r.node.isHidden = far; if far { r.awake = 0; continue }
            let d = st.player - r.home, near = simd_length(V2(d.x, d.z)), glance = sin(time*0.4 + r.phase*6.2832) > 0.72, want: Float = st.racing ? (near < 46 ? 1 : 0) : glance ? 1 : 0, hop = st.calm ? 0 : abs(sin(time*6.4 + r.phase*9)), toward = r.yaw + wrapAngle(atan2(d.x, d.z) - r.yaw)*r.awake
            switch r.habit {
            case .wave, .hop:
                r.awake += (want - r.awake)*ease(5, dt); r.node.simdPosition.y = r.home.y + r.awake*hop*(r.part == nil ? 0.5 : 0.36); r.node.simdEulerAngles.y = toward
                r.part?.simdEulerAngles.z = mix(-2.5, -0.25 + sin(time*10 + r.phase*5)*0.42, r.awake) // hanging at rest, waving when you pass
            case .scatter: // waddles clear of the road, then drifts back
                let go: Float = st.racing && near < 34 ? 1 : 0; r.awake += clamp(go - r.awake, -dt*0.22, dt*1.5); let moving = go > r.awake + 0.01 || r.awake > go + 0.01, out = smooth(0, 1, r.awake), away = V3(sin(r.yaw - 1.5), 0, cos(r.yaw - 1.5)), side = V3(away.z, 0, -away.x)*(r.phase - 0.5)
                var p = r.home - (away + side)*out*(7 + r.phase*3); p.y = theme.hasGround ? mix(r.home.y, r.lowered ?? { let h = height(r.home - (away + side)*(7 + r.phase*3)); r.lowered = h; return h }(), out) : r.home.y
                r.node.simdPosition = p + V3(0, go > r.awake ? hop*0.55 : 0, 0); let run = atan2(-(away + side).x, -(away + side).z); r.node.simdEulerAngles = V3(0, go > 0 ? run : r.awake > 0.02 ? run + .pi : r.yaw, moving && !st.calm ? sin(time*17 + r.phase*8)*0.2 : 0)
            case .nap: // opens its eyes, then settles again
                r.awake += (want - r.awake)*ease(want > 0 ? 6 : 0.8, dt); let up = r.awake > 0.5; r.part?.isHidden = up; r.other?.isHidden = !up; r.node.simdScale = V3(1, 1 + sin(time*1.6)*0.025, 1); r.other?.simdPosition.y = 0.27 + r.awake*0.5; r.other?.simdEulerAngles.y = wrapAngle(atan2(d.x, d.z) - r.yaw)*0.6
            case .sled(let path): // down in three seconds, back up on foot
                let u = (time*0.085 + r.phase).truncatingRemainder(dividingBy: 1), down = u < 0.34, k = down ? pow(u/0.34, 1.5) : 1 - (u - 0.34)/0.66, f = k*Float(path.count - 1), i = min(path.count - 2, Int(f)), q = path[i+1] - path[i], lane = V3(sin(r.yaw), 0, cos(r.yaw))*(down ? r.phase*1.6 : -1.8)
                r.node.simdPosition = mix(path[i], path[i+1], f - Float(i)) + lane + V3(0, down ? 0 : hop*0.1, 0); r.node.simdEulerAngles = V3(down ? -atan2(q.y, simd_length(V2(q.x, q.z))) : 0, atan2(q.x, q.z) + (down ? 0 : .pi), down ? sin(time*9)*0.05 : sin(time*9 + r.phase*7)*0.12)
            }
        }
        for r in l.risers { let up = smooth(0, 1, l.show*1.5 - r.phase); r.node.simdPosition = r.home + V3(sin(time*0.3 + r.phase*40)*(0.3 + up*3), up*r.lift + sin(time*0.7 + r.phase*30)*0.25, cos(time*0.25 + r.phase*20)*up*3); r.node.isHidden = theme.id == 2 && up < 0.01 }
        for m in l.meteors { let period: Float = l.show > 0.1 ? 3.2 : 11, u = (time/period + m.phase).truncatingRemainder(dividingBy: 1)*period/0.9; m.node.isHidden = u > 1 || st.calm; if u <= 1 { let p = m.from + m.dir*u*330; m.node.simdPosition = p; let z = simd_normalize(camera - p), y = simd_normalize(m.dir - z*simd_dot(m.dir, z)); m.node.simdOrientation = simd_quatf(simd_float3x3(simd_cross(y, z), y, z)); m.node.opacity = CGFloat(sin(u * .pi)) } }
        if let b = l.beam { b.simdEulerAngles.y = time*0.5; b.opacity = CGFloat(smooth(0.5, 0.9, l.mood)); b.isHidden = b.opacity < 0.02 }
        if let w = l.whale {
            var gap = (w.s - (st.racing ? st.s : nearestToCamera(camera))).truncatingRemainder(dividingBy: track.length); if gap < 0 { gap += track.length }
            if l.leap < 0 && gap > 62 && gap < 112 { l.leap = 0 } else if l.leap >= 0 { l.leap += dt; if l.leap > 3.3 && !(gap > 55 && gap < 115) { l.leap = -1 } }
            let u = l.leap/3, flying = l.leap >= 0 && u <= 1; w.node.isHidden = !flying
            if flying { func at(_ u: Float) -> V3 { w.from + w.across*u + V3(0, -8 + 33*(1 - pow(u*2 - 1, 2)), 0) }; let p = at(u), d = simd_normalize(at(u + 0.02) - at(u - 0.02)); w.node.simdPosition = p; w.node.simdLook(at: p + d, up: V3(0,1,0), localFront: V3(0,0,1)); w.tail.simdEulerAngles.x = sin(time*4.4)*0.3 }
            // Splash where the arc actually meets the water: y = -8 + 33(1 - (2u - 1)²) crosses the water at u = (1 ∓ √(1 - (water + 8)/33))/2
            let r = max(0, 1 - ((theme.water ?? 0) + 8)/33).squareRoot(), up = (1 - r)/2, down = (1 + r)/2, before = (l.leap - dt)/3
            for (k, p) in w.splash.enumerated() { let c = k == 0 ? up : down, burst = flying && u > c - 0.015 && u < c + 0.05; p.birthRate = burst ? (k == 0 ? 800 : 1200) : flying && k == 0 && u >= c + 0.05 && u < c + 0.12 ? 220 : 0 }
            if flying && before < down && u >= down && !st.calm { l.splashed = w.sprays[1].simdPosition; l.ripple = 0 }
            // The ripple spreads and fades over 2 s, easing out, on the world's own clock, so it waits when the game is paused
            if l.ripple >= 0 { l.ripple += dt; let k = min(1, l.ripple/2), e = 1 - (1 - k)*(1 - k); w.ripple.isHidden = k >= 1; w.ripple.simdScale = V3(repeating: 0.6 + 1.8*e); w.ripple.opacity = CGFloat(0.6*(1 - e)); if k >= 1 { l.ripple = -1 } }
        }
    }
    private func nearestToCamera(_ c: V3) -> Float { nearest(c) }
}
enum KartDot { static let image = drawImage(64, 64) { c in c.drawRadialGradient(CGGradient(colorsSpace: nil, colors: [NSColor.white.cgColor, NSColor(white: 1, alpha: 0).cgColor] as CFArray, locations: nil)!, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 31, options: []) } }
extension SCNMaterial { static var clearCap: SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.transparency = 0; m.writesToDepthBuffer = false; return m } }
extension Mesh {
    mutating func pane(_ lit: Bool) { window(.zero, lit) }
    mutating func windowBox(_ g: inout SeededRNG) { box(V3(0,-0.72,0.2), V3(1.25,0.28,0.4), lin(0xB98A62), round: 0.05); for q in -1...1 { ball(V3(Float(q)*0.36,-0.45,0.24), 0.2, lin(g.pick([0xFF7FA6,0xFFC4D8,0xFFFFFF])), seg: 7) } }
    mutating func badgeTub(_ o: V3, _ g: inout SeededRNG) { box(o, V3(3,0.8,0.7), lin(0xD98CA0), round: 0.12); for k in 0..<7 { ball(o + V3(Float(k)*0.42 - 1.26, 0.5 + g.f(0,0.2), g.f(-0.1,0.2)), g.f(0.28,0.42), lin(k % 3 == 0 ? 0x5FA858 : g.pick([0xFF9DBB,0xFFFFFF,0xFFC4D8])), seg: 7) }; rope([o + V3(-1,0.1,0.3), o + V3(-1.05,-1,0.42), o + V3(-0.9,-1.9,0.4)], [0.2,0.16,0.06], lin(0x7CBE5A), seg: 6); rope([o + V3(0.8,0.1,0.3), o + V3(0.9,-0.8,0.42), o + V3(0.8,-1.4,0.4)], [0.2,0.15,0.06], lin(0x7CBE5A), seg: 6) }
}
