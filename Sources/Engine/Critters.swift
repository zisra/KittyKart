import SceneKit

enum Critter { case bunny, duck, cat, penguin, mouse, frog }

/// Small plush animals, shops and homely things. Everything faces +z and stands on y = 0.
extension Mesh {
    mutating func critter(_ k: Critter, _ fur: Int, _ light: Int, scarf: Int? = nil, bow: Int? = nil) {
        let f = lin(fur), l = lin(light), dark = lin(0x4A3852), blush = lin(0xFFAFBC), beak = lin(0xFFB27A)
        if k == .duck {
            blob([Blend.ellipsoid(V3(0,0.5,-0.08), V3(0.46,0.4,0.62)), Blend.ellipsoid(V3(0,0.72,-0.66), V3(0.16,0.2,0.24)), Blend.ellipsoid(V3(0,1.1,0.32), V3(0.36,0.35,0.35))]) { mix(f*0.9, f, smooth(0.15, 0.85, $0.y)) }; ball(V3(0,1.04,0.7), V3(0.17,0.07,0.17), beak, seg: 8)
            for x: Float in [-1,1] { ball(V3(x*0.4,0.56,-0.1), V3(0.12,0.26,0.42), l, seg: 8); ball(V3(x*0.15,1.18,0.63), V3(0.045,0.06,0.035), dark, seg: 6); ball(V3(x*0.24,1.06,0.6), V3(0.07,0.05,0.04), blush, seg: 6); ball(V3(x*0.18,0.06,0.1), V3(0.14,0.06,0.2), beak, seg: 6) }; return
        }
        // Body, head, feet and ears are one soft shape, like the racers. Belly, face and markings sit on top.
        var fur: [Blend.Piece] = [Blend.ellipsoid(V3(0,0.6,0), V3(0.5,0.6,0.46)), Blend.ellipsoid(V3(0,1.5,0.02), V3(0.64,0.55,0.57))]
        for x: Float in [-1,1] {
            let roll = { (a: Float) in simd_quatf(angle: a, axis: V3(0,0,1)) }
            if k != .penguin { fur.append(Blend.ellipsoid(V3(x*0.24,0.08,0.2), V3(0.19,0.11,0.26))) }
            switch k {
            case .bunny: fur.append(Blend.ellipsoid(V3(x*0.22,1.95,-0.02) + roll(-x*0.16).act(V3(0,0.36,0)), V3(0.14,0.5,0.1), rot: roll(-x*0.16)))
            case .cat: fur.append(Blend.cone(V3(x*0.38,1.9,0), top: 0.03, bottom: 0.2, height: 0.34, rot: roll(-x*0.35)))
            case .mouse: fur.append(Blend.ellipsoid(V3(x*0.5,1.98,-0.04), V3(0.3,0.3,0.1)))
            case .frog: fur.append(Blend.ellipsoid(V3(x*0.32,1.98,0.14), V3(0.22,0.22,0.22)))
            case .penguin: fur.append(Blend.ellipsoid(V3(x*0.5,0.72,0), V3(0.11,0.38,0.24)))
            case .duck: break
            }
        }
        blob(fur) { mix(f*0.92, f, smooth(0, 1.2, $0.y)) }; ball(V3(0,0.55,0.14), V3(0.36,0.46,0.38), l, seg: 12)
        for x: Float in [-1,1] {
            if k == .penguin { ball(V3(x*0.24,0.08,0.2), V3(0.19,0.11,0.26), beak, seg: 8) }; if k != .frog { ball(V3(x*0.23,1.5,0.54 - (k == .penguin ? -0.04 : 0)), V3(0.06,0.08,0.045), dark, seg: 8) }
            ball(V3(x*0.4,1.34,0.45), V3(0.1,0.07,0.05), blush, seg: 8)
            switch k {
            case .bunny: at(V3(x*0.22,1.95,-0.02), roll: -x*0.16) { $0.ball(V3(0,0.36,0.07), V3(0.08,0.36,0.06), blush, seg: 8) }
            case .cat: for y: Float in [1.31, 1.41] { rope([V3(x*0.48, y, 0.36), V3(x*0.72, y + 0.02, 0.22)], [0.015], dark, seg: 4) }
            case .mouse: ball(V3(x*0.5,1.98,0.04), V3(0.2,0.2,0.07), blush, seg: 10)
            case .frog: ball(V3(x*0.32,2.0,0.33), V3(0.07,0.09,0.05), dark, seg: 8)
            case .penguin: ball(V3(x*0.2,1.46,0.36), V3(0.27,0.32,0.25), l, seg: 10)
            case .duck: break
            } }
        if k == .penguin { ball(V3(0,1.36,0.64), V3(0.12,0.07,0.13), beak, seg: 8) } else if k != .frog { ball(V3(0,1.38,0.58), V3(0.055,0.04,0.04), lin(k == .cat ? 0xFFD43B : 0xF08C9C), seg: 6) }
        if k == .bunny || k == .cat { ball(V3(0,0.42,-0.48), k == .bunny ? 0.19 : 0.14, l, seg: 8) }
        if let scarf { spin([(0.34,0.98),(0.46,1.02),(0.46,1.14),(0.34,1.18)], lin(scarf), seg: 14, smoothRings: true); box(V3(0.22,0.84,0.46), V3(0.16,0.34,0.07), lin(scarf), round: 0.03) }
        if let bow { let bc = lin(bow); at(V3(0.32,1.9,0.2), roll: -0.35) { m in m.ball(.zero, 0.09, bc, seg: 6); for s: Float in [-1,1] { m.ball(V3(s*0.16,0,0), V3(0.16,0.12,0.08), bc, seg: 6) } } }
    }
    /// One raised arm, hinged at the shoulder.
    mutating func wavingArm(_ fur: Int) { rope([.zero, V3(0.1,0.26,0.02), V3(0.14,0.5,0.04)], [0.12,0.115,0.1], lin(fur), seg: 8); ball(V3(0.15,0.55,0.04), 0.125, lin(fur), seg: 8) }
    /// Curled up asleep. The head is a separate piece, so it can look up.
    mutating func sleepingCat(_ fur: Int, _ light: Int) {
        let f = lin(fur); ball(V3(0,0.34,0), V3(0.78,0.38,0.58), f*0.9, top: f, seg: 16); rope((0...8).map { let a = Float($0)/8*2.6 + 0.4; return V3(cos(a)*0.78, 0.16, sin(a)*0.62) }, [0.13,0.13,0.13,0.12,0.12,0.11,0.1,0.09,0.06], f, top: lin(light), seg: 8)
    }
    mutating func catHead(_ fur: Int, _ light: Int, awake: Bool) {
        let f = lin(fur), dark = lin(0x4A3852); ball(V3(0,0.2,0), V3(0.44,0.37,0.39), f, seg: 16); ball(V3(0,0.1,0.3), V3(0.18,0.12,0.12), lin(light), seg: 8); ball(V3(0,0.17,0.41), V3(0.045,0.035,0.03), lin(0xF08C9C), seg: 6)
        for x: Float in [-1,1] { at(V3(x*0.25,0.48,0), roll: -x*0.35) { $0.spin([(0.14,0),(0.09,0.14),(0.02,0.25)], f, seg: 8, smoothRings: true) }
            if awake { ball(V3(x*0.16,0.24,0.37), V3(0.045,0.06,0.03), dark, seg: 6) } else { rope((0...4).map { let t = Float($0)/4*2 - 1; return V3(x*0.16 + t*0.07, 0.22 - (1 - t*t)*0.03, 0.385) }, [0.014], dark, seg: 4) }
            ball(V3(x*0.28,0.12,0.31), V3(0.07,0.05,0.04), lin(0xFFAFBC), seg: 6) }
    }

    // MARK: Shops and homes

    /// A market stall. Each world sells something different.
    mutating func stall(_ world: Int, _ a: Int, _ b: Int, _ g: inout SeededRNG) {
        let wood = lin(world == 2 ? 0x6B4A62 : 0xB98A62), pale = lin(0xFFF6EA), night = world == 2 || world == 4
        box(V3(0,0.55,0.7), V3(3.5,1.1,0.9), wood*0.85, round: 0.08, top: wood); box(V3(0,1.14,0.72), V3(3.8,0.14,1.2), pale*0.95, round: 0.06)
        for k in 0..<7 { let x = Float(k)*0.5 - 1.5; box(V3(x,0.55,1.17), V3(0.44,0.9,0.05), k % 2 == 0 ? lin(a) : pale, round: 0.04) }
        for x: Float in [-1.75,1.75] { tube(0.07, 2.9, pale, at: V3(x,0,0.95), seg: 6); tube(0.07, 3.3, pale, at: V3(x,0,-0.8), seg: 6) }
        for k in 0..<8 { let x0 = Float(k)*0.52 - 2.08, c = k % 2 == 0 ? lin(a) : pale; glow = night ? 0.25 : 0; leaf(V3(x0,3.35,-1), V3(x0+0.52,3.35,-1), V3(x0+0.52,2.75,1.6), V3(x0,2.75,1.6), c, normal: simd_normalize(V3(0,1,0.2))); sway = 0.08; leaf(V3(x0,2.75,1.6), V3(x0+0.52,2.75,1.6), V3(x0+0.4,2.42,1.62), V3(x0+0.12,2.42,1.62), c, normal: V3(0,0.4,1)); sway = 0; glow = 0 }
        for k in 0..<6 { let x = Float(k)*0.6 - 1.5, o = V3(x,1.22,0.78)
            switch world {
            case 0: if k % 2 == 0 { box(o + V3(0.15,0.1,0), V3(0.9,0.24,0.7), lin(0xD9AE80), round: 0.04); for q in 0..<6 { ball(o + V3(Float(q % 3)*0.26 - 0.11,0.28,Float(q/3)*0.3 - 0.14), V3(0.13,0.15,0.13), lin(0xE83F5E), top: lin(0xFF7088), seg: 7) } } // strawberries
            case 1: spin([(0.02,0),(0.15,0.42)], lin(0xE8B27A), seg: 8, at: o); ball(o + V3(0,0.5,0), 0.18, lin([0xFFB4C8,0xBDEBDD,0xFFE6C8][k % 3]), seg: 9) // ice cream
            case 2: tube(0.24, 0.2, lin(0xD8B48C), at: o, seg: 12); ball(o + V3(0,0.23,0), V3(0.19,0.12,0.19), pale, seg: 8) // steamed buns
            case 3: tube(0.16, 0.3, lin([0xE8667E,0x5FB4E0,0xFFF6EA][k % 3]), at: o, seg: 10); ball(o + V3(0,0.32,0), V3(0.15,0.06,0.15), pale, seg: 8) // cocoa
            default: spin([(0.16,0),(0.2,0.12),(0.2,0.4),(0.13,0.46)], lin(0xD9EEFF), seg: 10, at: o, smoothRings: true); glow = 1.2; ball(o + V3(0,0.22,0), 0.14, lin([0xFFA6E4,0x9CEBFF,0xD9C2FF][k % 3]), seg: 7); glow = 0 // jars of light
            } }
        if world == 2 || world == 3 { smoke(V3(-1.45,1.55,0.8), steam: true, g.f(0,1)) }
        if night { for x: Float in [-1.5,-0.5,0.5,1.5] { glow = 3.5; ball(V3(x,2.28,1.55), V3(0.16,0.2,0.16), lin(b), seg: 8); glow = 0 } }
    }
    /// Puffs that rise, swell and fade away. The shader does the moving.
    mutating func smoke(_ o: V3, steam: Bool = false, _ phase: Float) {
        let old = (sway, glow, i.count), n = 6; glow = 0.12
        for k in 0..<n { sway = -((steam ? 15 : 5) + (phase + Float(k)/Float(n)).truncatingRemainder(dividingBy: 1)*0.98); ball(o, 0.02, lin(0xDDD6E6)*0.8, top: lin(0xFBF6F8)*0.92, seg: 9) }
        (sway, glow) = (old.0, old.1); fine += i[old.2...]; i.removeSubrange(old.2...)
    }
    mutating func laundry(_ g: inout SeededRNG) {
        for x: Float in [-2.6,2.6] { tube(0.08, 2.3, lin(0xFFF8EE), at: V3(x,-0.2,0), seg: 6); ball(V3(x,2.15,0), 0.12, lin(0xFFF8EE), seg: 6) }
        func y(_ x: Float) -> Float { 1.98 - 0.24*(1 - pow(x/2.6, 2)) }; rope((0...10).map { let x = Float($0)*0.52 - 2.6; return V3(x, y(x), 0) }, [0.022], lin(0xFFF8EE), seg: 4)
        for k in 0..<5 { let x = Float(k)*0.92 - 1.85, w = g.f(0.26,0.38), h = g.f(0.6,1.05), c = lin(g.pick([0xFFB4C8,0xBFE3F7,0xFFF6EA,0xD8C8F7,0xC4EBD4])), b0 = p.count
            leaf(V3(x-w,y(x),0), V3(x+w,y(x),0), V3(x+w,y(x)-h,0.03), V3(x-w,y(x)-h,0.03), c, normal: V3(0,0.45,0.9)); t[b0+2].x = 0.55; t[b0+3].x = 0.55 } // only the hem moves
    }
    mutating func mailbox(_ c: Int) {
        tube(0.07, 1, lin(0x9A6C50), at: V3(0,-0.15,0), seg: 6); box(V3(0,1.02,0), V3(0.46,0.3,0.7), lin(c)*0.9, round: 0.08); ball(V3(0,1.15,0), V3(0.23,0.2,0.35), lin(c), seg: 10); box(V3(0.27,1.3,-0.1), V3(0.04,0.34,0.05), lin(0xFFF8EE), round: 0.01); box(V3(0.27,1.42,0), V3(0.04,0.13,0.22), lin(0xFF6F8F), round: 0.01)
    }
    mutating func woodpile(_ g: inout SeededRNG) {
        for row in 0..<3 { for k in 0..<(4 - row) { let x = Float(k)*0.42 + Float(row)*0.21 - 0.63, y = 0.2 + Float(row)*0.36; at(V3(x,y,-0.6), pitch: .pi/2) { $0.tube(0.2, 1.2, lin(0x9A6C50)*g.f(0.85,1.1), seg: 8) }; ball(V3(x,y,0.6), V3(0.17,0.17,0.03), lin(0xE8C49A), seg: 8) } }; ball(V3(0,1.2,0), V3(0.6,0.16,0.68), lin(0xFAFCFF), seg: 10)
    }
    mutating func picnic() {
        for a in 0..<6 { for b in 0..<6 { let x = Float(a)*0.62 - 1.86, z = Float(b)*0.62 - 1.86; leaf(V3(x,0.07,z), V3(x+0.62,0.07,z), V3(x+0.62,0.07,z+0.62), V3(x,0.07,z+0.62), (a+b) % 2 == 0 ? lin(0xFF9DB4) : lin(0xFFF8F0), normal: V3(0,1,0)) } }
        spin([(0.36,0.08),(0.46,0.5),(0.5,0.52)], lin(0xC99260), top: lin(0xE2B684), seg: 12, at: V3(-0.95,0,-0.75)); rope((0...8).map { let a = Float($0)/8 * .pi; return V3(-0.95 + cos(a)*0.44, 0.5 + sin(a)*0.44, -0.75) }, [0.045], lin(0xC99260), seg: 5)
        tube(0.5, 0.06, lin(0xFFFFFF), at: V3(0.35,0.08,0.2), seg: 14); tube(0.4, 0.28, lin(0xFFD3C0), at: V3(0.35,0.14,0.2), seg: 14); spin([(0.42,0.4),(0.42,0.5),(0.3,0.54),(0,0.55)], lin(0xFFFBF6), seg: 14, at: V3(0.35,0,0.2)); for k in 0..<5 { let a = Float(k)*1.257; ball(V3(0.35 + cos(a)*0.27,0.6,0.2 + sin(a)*0.27), V3(0.08,0.1,0.08), lin(0xF0506E), seg: 6) }
        for (x, z) in [(Float(1.1),Float(-0.8)),(-0.7,1),(1.2,1.1)] { spin([(0.09,0.08),(0.14,0.3)], lin(0xBFE3F7), seg: 8, at: V3(x,0,z)) }
    }
    mutating func sled(_ c: Int) { for x: Float in [-1,1] { rope([V3(x*0.42,0.1,-0.9), V3(x*0.42,0.08,0.8), V3(x*0.42,0.26,1.15), V3(x*0.42,0.5,1.2)], [0.06], lin(0xB98A62), seg: 6) }; box(V3(0,0.3,0), V3(1.06,0.12,1.9), lin(c), round: 0.05); for z: Float in [-0.6,0.5] { box(V3(0,0.2,z), V3(0.9,0.12,0.12), lin(0xB98A62), round: 0.03) } }
    mutating func lilyPad(_ r: Float, flower: Bool) {
        let c = lin(0x4FB08A); for k in 0..<13 { let a0 = Float(k)/14*6.2832 + 0.25, a1 = Float(k+1)/14*6.2832 + 0.25; tri(V3(0,0.05,0), V3(cos(a0)*r,0.07,sin(a0)*r), V3(cos(a1)*r,0.07,sin(a1)*r), c, normal: V3(0,1,0)) }
        if flower { for k in 0..<8 { let a = Float(k)*0.785; ball(V3(cos(a)*0.24 - r*0.4,0.22,sin(a)*0.24), V3(0.15,0.2,0.15), lin(0xFFB8DC), top: lin(0xFFF0F8), seg: 6) }; glow = 1; ball(V3(-r*0.4,0.28,0), 0.11, lin(0xFFD2A8), seg: 6); glow = 0 }
    }
    /// The whale of Mochi Bay, nose towards +z. The tail is a separate piece.
    mutating func whale() {
        let top = lin(0xA9C8F6), low = lin(0xFFF6F0), dark = lin(0x3E3A62); ball(.zero, V3(3.3,2.9,5.6), lin(0x93B0EC), top: top, seg: 32); ball(V3(0,-0.85,0.55), V3(2.95,2.25,5), low, seg: 28)
        for k in -3...3 { let x = Float(k)*0.6; rope((0...8).map { let z = Float($0)/8*5.4 - 0.4, q = V3(x/2.95, 0, (z - 0.55)/5), y = -0.85 - 2.25*sqrt(max(0, 1 - q.x*q.x - q.z*q.z)); return V3(x, y - 0.01, z) }, [0.045], lin(0xEBD5D2), seg: 4) }
        for x: Float in [-1,1] {
            ball(V3(x*2.62,0.35,3.1), V3(0.17,0.3,0.27), dark, seg: 12); ball(V3(x*2.72,0.46,3.22), V3(0.07,0.09,0.08), lin(0xFFFFFF), seg: 6); ball(V3(x*2.74,-0.42,2.7), V3(0.16,0.26,0.42), lin(0xFFA3B4), seg: 10)
            at(V3(x*2.7,-1.3,0.6), yaw: x*0.5, roll: -x*0.65) { $0.ball(V3(x*1.3,0,-0.4), V3(1.7,0.24,0.85), lin(0x93B0EC), top: top, seg: 14) } }
        rope((0...10).map { let a = Float($0)/5 - 1; return V3(a*1.5, -0.55 - (1 - a*a)*0.32, 5.25 - a*a*0.75) }, [0.07], dark, seg: 6)
    }
    mutating func whaleTail() {
        let top = lin(0xA9C8F6), c = lin(0x93B0EC); rope([V3(0,0,1.4), V3(0,0.05,-0.4), V3(0,0.35,-2.2), V3(0,0.85,-3.8)], [2,1.45,0.8,0.42], c, top: top, seg: 14)
        for x: Float in [-1,1] { at(V3(0,0.95,-4), yaw: x*0.55, roll: x*0.18) { $0.ball(V3(x*1.35,0.1,-0.35), V3(1.6,0.22,0.8), c, top: top, seg: 14) } }
    }
}
