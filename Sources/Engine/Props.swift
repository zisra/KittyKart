import simd

/// Every prop is modelled in code around its own origin, standing on y = 0.
extension Mesh {
    mutating func roundTree(_ low: Int, _ high: Int, _ g: inout SeededRNG, bark: Int = 0x8A5E46, lush: Int = 300) {
        if lush == 0 { farTree(low, high, bark: bark, &g); return }
        let b = lin(bark), lean = V3(g.f(-0.5,0.5), 0, g.f(-0.5,0.5)), l = lin(low), h = lin(high)
        sway = 0; rope([V3(0,-0.6,0), V3(0.05,1.2,0), lean*0.5 + V3(0,2.6,0), lean + V3(0,4.2,0)], [0.62,0.38,0.3,0.2], b * 0.8, top: b)
        rope([lean*0.4 + V3(0,2.2,0), lean + V3(1.1,3.6,0.4)], [0.2,0.1], b); rope([lean*0.4 + V3(0,2.5,0), lean + V3(-1.0,3.9,-0.5)], [0.18,0.1], b)
        sway = 0.55
        foliage(lean + V3(0,5.4,0), V3(2.2,1.9,2.2), l, h, count: lush, size: 0.29, &g)
        foliage(lean + V3(1.5,4.3,0.5), V3(1.5,1.25,1.5), l, h, count: lush/2, size: 0.27, &g)
        foliage(lean + V3(-1.45,4.5,-0.6), V3(1.55,1.3,1.5), l, h, count: lush/2, size: 0.27, &g)
        sway = 0
    }
    /// A tree seen from far off: the same shape and colours in a few soft puffs.
    mutating func farTree(_ low: Int, _ high: Int, bark: Int = 0x8A5E46, _ g: inout SeededRNG) {
        let l = lin(low), h = lin(high), b = lin(bark); spin([(0.55,-0.8),(0.25,3.6)], b*0.8, top: b, seg: 6); sway = 0.55
        ball(V3(0,5.3,0), V3(2.25,2,2.25), l, top: h, bump: 0.14, seg: 10)
        for k in 0..<4 { let a = Float(k)*1.5708 + g.f(-0.5,0.5); ball(V3(cos(a)*1.5, g.f(4.1,5.5), sin(a)*1.5), g.f(1.05,1.45), l, top: h, bump: 0.08, seg: 7) }; sway = 0
    }
    /// Plump tiers with a scalloped hem, and snow lying on top of each.
    mutating func pine(_ low: Int, _ high: Int, snow: Bool, fine: Bool = true, _ g: inout SeededRNG) {
        tube(0.32, 2, lin(0x8A6250), at: V3(0,-0.5,0), seg: 8); sway = 0.2
        for k in 0..<4 { pineTier(y: 1.15 + Float(k)*1.5, r: 2.3 - Float(k)*0.47, h: 2.5 - Float(k)*0.2, lin(low), lin(high), snow: snow, seg: fine ? 28 : 14, turn: g.f(0,6)) }
        sway = 0
    }
    mutating func farPine(_ low: Int, _ high: Int, _ g: inout SeededRNG) {
        for k in 0..<2 { pineTier(y: 0.7 + Float(k)*2, r: 2.1 - Float(k)*0.6, h: 3.2, lin(low), lin(high), snow: true, seg: 10, turn: g.f(0,6)) }
    }
    private mutating func pineTier(y: Float, r: Float, h: Float, _ l: V3, _ hi: V3, snow: Bool, seg: Int, turn: Float) {
        let prof: [(Float, Float)] = [(0.04,1),(0.2,0.84),(0.46,0.5),(0.76,0.2),(1,0),(0.9,-0.07),(0.35,0.1)], white = lin(0xF8FBFF), base = p.count, waves: Float = seg > 12 ? 7 : 5
        for (j, (pr, py)) in prof.enumerated() { for b in 0...seg {
            let a = Float(b % seg)/Float(seg)*2 * .pi + turn, hem = sin(a*waves), q = r*pr*(1 + 0.1*hem*pr), under = j > 4, d = V3(sin(a), 0, cos(a))
            let leafy = mix(hi, l, smooth(0.45, 1, pr)), frost = snow && !under ? smooth(0.12, -0.12, pr - 0.72 - 0.12*hem) : 0
            vertex(V3(0, y + py*h - 0.14*h*(hem < 0 ? -hem*0.5 : 0)*pr, 0) + d*q, under ? V3(0,-1,0) + d*0.3 : d + V3(0, 0.75, 0), under ? l*0.55 : mix(leafy, white, frost*0.94))
        } }
        for a in 0..<(prof.count-1) { for b in 0..<seg { let x = UInt32(base + a*(seg+1) + b), z = x + UInt32(seg+1); i += [x, z, x+1, x+1, z, z+1] } }
    }
    mutating func palm(_ g: inout SeededRNG) {
        let lean = V3(g.f(1.2,2.6), 0, 0), bark = lin(0xA97C55); var pts: [V3] = [], rad: [Float] = []
        for k in 0...7 { let t = Float(k)/7; pts.append(lean*(t*t) + V3(0, t*7.6 - 0.4, 0)); rad.append(0.42 - 0.2*t + (k % 2 == 0 ? 0.03 : 0)) }
        sway = 0.15; rope(pts, rad, bark*0.7, top: bark); let c = pts.last!; sway = 0.8
        for k in 0..<10 {
            let a = Float(k)/10*2 * .pi + g.f(-0.15,0.15), d = V3(cos(a),0,sin(a)), side = V3(-d.z,0,d.x), len = g.f(3.1,4.1), up = g.f(0.5,1.5); var prev = c, pw: Float = 0.12
            for j in 1...9 { let t = Float(j)/9, q = c + d*len*t + V3(0, up*sin(t*2.2)*1.1 - t*t*2.5, 0), w = 0.72*sin(min(t*1.05,1) * .pi*0.93 + 0.1)
                let col = mix(lin(0x46A06A), lin(0xC6E694), t), nn = simd_normalize(V3(0,1,0) + d*0.35)
                for s: Float in [-1,1] { leaf(prev, prev + side*s*pw - V3(0,pw*0.4,0), q + side*s*w - V3(0,w*0.4,0), q, col, normal: simd_normalize(nn + side*s*0.5)) }
                prev = q; pw = w }
        }
        sway = 0.15; for k in 0..<3 { let a = Float(k)*2.1; ball(c + V3(cos(a)*0.35,-0.35,sin(a)*0.35), 0.3, lin(0x8B5A3A), seg: 7) }; sway = 0
    }
    mutating func farPalm(_ g: inout SeededRNG) {
        let lean = V3(g.f(0.8,2), 0, 0), top = lean + V3(0,6.6,0); rope([V3(0,-1,0), lean*0.3 + V3(0,3,0), top], [0.4,0.3,0.22], lin(0xA97C62), seg: 4)
        for k in 0..<7 { let a = Float(k)*0.9 + g.f(-0.15,0.15), d = V3(cos(a),0,sin(a)), s = V3(-d.z,0,d.x)*0.75, mid = top + d*1.8 + V3(0,0.55,0); leaf(top, top, mid + s, mid - s, lin(0x46A06A), normal: V3(0,1,0) + d*0.4, tip: lin(0x86CC7E)); leaf(mid - s, mid + s, top + d*3.5 - V3(0,1.1,0), top + d*3.5 - V3(0,1.1,0), lin(0x86CC7E), normal: V3(0,0.8,0) + d*0.6, tip: lin(0xC6E694)) }
    }
    mutating func rock(_ col: Int, _ g: inout SeededRNG, snow: Bool = false) {
        let c = lin(col), k = g.f(0.6,1.3); ball(V3(g.f(0,40),0,0) * 0 + V3(0,0.35,0), V3(1.5*k,1.05,1.2), c*0.65, top: snow ? lin(0xF8FBFF) : c*1.1, bump: 0.34, seg: 9)
        ball(V3(1.2*k,0.15,0.5), V3(0.7,0.55,0.75), c*0.7, top: snow ? lin(0xF8FBFF) : c*1.1, bump: 0.3, seg: 7)
    }
    mutating func bush(_ low: Int, _ high: Int, berry: Int?, _ g: inout SeededRNG) {
        sway = 0.25; foliage(V3(0,0.75,0), V3(1.35,1,1.25), lin(low), lin(high), count: 130, size: 0.2, &g)
        if let berry { for _ in 0..<9 { let a = g.f(0,6.28), y = g.f(0.4,1.5), q = sqrt(max(0.1, 1 - pow(y-0.75,2))); ball(V3(cos(a)*1.4*q, y, sin(a)*1.3*q), 0.16, lin(berry)*0.8, top: lin(berry), seg: 6) } }
        sway = 0
    }
    mutating func toadstool(_ cap: Int) {
        spin([(0.45,-0.3),(0.34,0.6),(0.3,1.4)], lin(0xF3E3CC), top: lin(0xFFF8EC), seg: 10, smoothRings: true)
        spin([(0.3,1.15),(1.5,1.2),(1.62,1.42),(1.35,1.95),(0.8,2.35),(0,2.5)], lin(cap)*0.75, top: lin(cap), seg: 16, smoothRings: true)
        for a in 0..<6 { let t = Float(a)*1.047; ball(V3(cos(t)*1.12, 2.08, sin(t)*1.12), V3(0.22,0.14,0.22), lin(0xFFFDF5), seg: 6) }; ball(V3(0.1,2.48,0), V3(0.28,0.12,0.28), lin(0xFFFDF5), seg: 6)
    }
    mutating func flowers(_ cols: [Int], _ g: inout SeededRNG, glowing: Float = 0) {
        for _ in 0..<9 {
            let o = V3(g.f(-1.6,1.6),0,g.f(-1.6,1.6)), h = g.f(0.5,1.05), c = lin(g.pick(cols)), top = o + V3(0,h,0), s = g.f(0.11,0.18), off = g.f(0,6)
            sway = 0.2; leaf(o - V3(0.03,0,0), o + V3(0.03,0,0), top + V3(0.03,0,0), top - V3(0.03,0,0), lin(0x4E9A46), normal: V3(0,1,0)); glow = glowing
            for k in 0..<5 { let a = off + Float(k)*1.2566, d = V3(cos(a),0.35,sin(a)), e = V3(-sin(a),0,cos(a)); leaf(top, top + (d*0.75 + e*0.5)*s*1.5, top + d*s*2.2, top + (d*0.75 - e*0.5)*s*1.5, c*0.85, normal: simd_normalize(V3(0,1,0) + d*0.4), tip: c) }
            ball(top + V3(0,0.05,0), s*0.55, lin(0xFFD25E), seg: 5); glow = 0
        }; sway = 0
    }
    mutating func window(_ o: V3, _ lit: Bool, yaw: Float = 0) {
        at(o, yaw: yaw) { m in m.box(.zero, V3(0.95,1.05,0.12), lin(0xFFFAF0), round: 0.05); m.glow = lit ? 2.2 : 0.15; m.box(V3(0,0,0.05), V3(0.72,0.82,0.08), lin(lit ? 0xFFC770 : 0x9FD6EE), round: 0.03); m.glow = 0
            m.box(V3(0,0,0.1), V3(0.07,0.82,0.05), lin(0xFFFAF0), round: 0.01); m.box(V3(0,0,0.1), V3(0.72,0.07,0.05), lin(0xFFFAF0), round: 0.01) }
    }
    mutating func cottage(_ wall: Int, _ roof: Int, lit: Bool, snow: Bool = false, _ g: inout SeededRNG) {
        let w = lin(wall), r = lin(roof), wood = lin(0x8C5E45)
        box(V3(0,-0.2,0), V3(6.4,1.2,5.4), lin(0xB5A69C), round: 0.2); box(V3(0,2,0), V3(5.8,3.8,4.8), w*0.88, round: 0.25, top: w)
        for s: Float in [-1,1] { // two tiled roof slopes
            for k in 0..<6 { let t = Float(k)/6; at(V3(0, 6.35 - t*2.75, s*(0.25 + t*2.95)), pitch: s*0.75) { m in m.box(.zero, V3(6.9,0.22,0.78), r*(0.82 + 0.1*Float(k % 2)), round: 0.1, top: r) } }
            if snow { at(V3(0,5.25,s*1.75), pitch: s*0.75) { m in m.box(.zero, V3(7,0.42,4), lin(0xF8FBFF), round: 0.2) } }
            at(V3(s*2.75,3.8,0)) { m in for q: Float in [-1,1] { m.tri(V3(0,0,-2.3*q*s), V3(0,0,2.3*q*s), V3(0,2.45,0), w, normal: V3(s*q,0,0)) } }
            window(V3(s*1.75,2.2,2.42), lit); window(V3(s*1.4,2.2,-2.42), lit, yaw: .pi); window(V3(s*2.92,2.3,0), lit, yaw: s * .pi/2)
            box(V3(s*1.75,1.5,2.65), V3(1.2,0.28,0.4), wood); for q in -1...1 { ball(V3(s*1.75 + Float(q)*0.35,1.78,2.68), 0.2, lin(g.pick([0xFF7FA6,0xFFD25E,0xFFFFFF,0xB98CFF])), seg: 6) }
        }
        box(V3(0,1.35,2.44), V3(1.35,2.5,0.2), wood*0.7, round: 0.1); box(V3(0,1.3,2.52), V3(1.1,2.3,0.16), r*0.9, round: 0.08); ball(V3(0.36,1.3,2.64), 0.08, lin(0xFFD25E), seg: 6)
        box(V3(1.8,6,-0.9), V3(0.8,2.2,0.8), lin(0xC08A76), round: 0.1); if snow { box(V3(1.8,7.2,-0.9), V3(1,0.3,1), lin(0xF8FBFF), round: 0.14) }
    }
    mutating func windmill() {
        spin([(2.7,-1),(2.5,1),(1.75,8.4)], lin(0xF0DFC6), top: lin(0xFFF7E8), seg: 18); spin([(2.05,8.3),(2.1,8.7),(1.3,10),(0,10.9)], lin(0xC94F63)*0.8, top: lin(0xF07A84), seg: 18)
        box(V3(0,1.1,2.35), V3(1.4,2.5,0.4), lin(0x7C5340), round: 0.15); for y: Float in [4,6.4] { window(V3(0,y,2.32 - y*0.06), false) }
        for k in 0..<12 { let a = Float(k)/12*2 * .pi; box(V3(cos(a)*3.2,2.9,sin(a)*3.2), V3(0.12,0.9,0.12), lin(0x9A6C50), round: 0.03) }; spin([(2.2,2.35),(3.4,2.35),(3.4,2.55),(2.2,2.55)], lin(0xA87A5C), seg: 18)
    }
    mutating func windmillBlades() {
        for k in 0..<4 { at(.zero, roll: Float(k) * .pi/2) { m in
            m.box(V3(0,3.2,0), V3(0.2,6.4,0.16), lin(0x8C5E45), round: 0.04); m.leaf(V3(0.1,1.1,0.06), V3(1.5,1.1,0.22), V3(1.5,6.2,0.22), V3(0.1,6.2,0.06), lin(0xFFF6E6), normal: V3(0.1,0.2,1), tip: lin(0xFFC9D6))
            for j in 0..<5 { m.box(V3(0.8,1.5 + Float(j)*1.1,0.16), V3(1.5,0.08,0.08), lin(0x9A6C50), round: 0.02) } } }
        ball(.zero, 0.45, lin(0x7C5340), seg: 10)
    }
    mutating func balloon(_ a: Int, _ b: Int) {
        let n = 16
        let prof: [(Float, Float)] = [(0.9,0),(1.6,1),(3.2,3.2),(4.1,5.6),(3.9,7.6),(2.6,9.4),(1.1,10.2),(0,10.35)]
        for k in 0..<n { let c = lin(k % 2 == 0 ? a : b), a0 = Float(k)/Float(n)*2 * .pi, a1 = Float(k+1)/Float(n)*2 * .pi
            for j in 0..<(prof.count-1) { let (r0,y0) = prof[j], (r1,y1) = prof[j+1]
                let b0 = UInt32(p.count); let sl = simd_normalize(V2(y1-y0, r0-r1))
                for (ang, r, y) in [(a0,r0,y0),(a1,r0,y0),(a1,r1,y1),(a0,r1,y1)] { vertex(V3(sin(ang)*r, y, cos(ang)*r), V3(sin(ang)*sl.x, sl.y, cos(ang)*sl.x), c) }
                i += [b0,b0+1,b0+2,b0,b0+2,b0+3] } }
        for k in 0..<4 { let q = Float(k) * .pi/2 + 0.78; rope([V3(cos(q)*0.85,0,sin(q)*0.85), V3(cos(q)*0.7,-2,sin(q)*0.7)], [0.04], lin(0x7C5340), seg: 4) }
        box(V3(0,-2.5,0), V3(1.5,1.1,1.5), lin(0xA9744F), round: 0.2, top: lin(0xD39B6A))
    }
    mutating func lighthouse() {
        let w = lin(0xFFF8EE), r = lin(0xE8556A)
        spin([(4.6,-2),(4.2,1),(3.4,1.2)], lin(0x9A8C8A), seg: 20)
        for k in 0..<5 { let y = 1.2 + Float(k)*3, a = 2.9 - Float(k)*0.26; spin([(a,y),(a-0.26,y+3)], k % 2 == 0 ? w : r, seg: 22) }
        spin([(1.6,16.2),(2.5,16.2),(2.5,16.6),(1.4,16.6)], lin(0x6A5560), seg: 20); glow = 6; tube(1.1, 2, lin(0xFFE6A8), at: V3(0,16.6,0), seg: 14); glow = 0
        for k in 0..<6 { let q = Float(k)*1.047; box(V3(cos(q)*1.25,17.6,sin(q)*1.25), V3(0.12,2,0.12), lin(0x6A5560), round: 0.03) }; spin([(1.7,18.6),(1.1,19.6),(0,20.6)], r, seg: 18)
    }
    mutating func sailboat(_ sail: Int) {
        sway = -0.35; let hull = lin(0xFFF8EE)
        for (k, sc) in [Float(0.35),0.8,1,1,0.85,0.5].enumerated() where k < 5 { let nx = [Float(0.35),0.8,1,1,0.85,0.5][k+1], z = Float(k)*1.3 - 3.2
            for s: Float in [-1,1] { let a = V3(s*sc*1.2,0.9,z), b = V3(s*nx*1.2,0.9,z+1.3), c2 = V3(s*nx*0.5,-0.6,z+1.3), d = V3(s*sc*0.5,-0.6,z); leaf(a,b,c2,d, hull, normal: simd_normalize(V3(s,-0.3,0)), tip: lin(sail)) }
            leaf(V3(-sc*1.2,0.85,z), V3(sc*1.2,0.85,z), V3(nx*1.2,0.85,z+1.3), V3(-nx*1.2,0.85,z+1.3), lin(0xB98A62), normal: V3(0,1,0)) }
        tube(0.1, 7, lin(0x8C5E45), at: V3(0,0.8,0.3), seg: 6); let n1 = simd_normalize(V3(1,0.2,0))
        leaf(V3(0.1,1.7,0.1), V3(0.75,1.7,-3), V3(0.3,4.6,-1.4), V3(0.1,7.4,0.2), lin(sail), normal: n1, tip: lin(0xFFF8EE)); leaf(V3(0.1,1.7,0.6), V3(0.45,1.9,2.6), V3(0.3,4.2,1.4), V3(0.1,6.8,0.5), lin(0xFFF8EE), normal: n1); sway = 0
    }
    mutating func parasol(_ a: Int) {
        at(.zero, roll: 0.16) { m in m.tube(0.08, 3.4, lin(0xFFF8EE), seg: 6)
            for k in 0..<10 { let q0 = Float(k)/10*6.2832, q1 = Float(k+1)/10*6.2832, c = lin(k % 2 == 0 ? a : 0xFFF8EE), d = V3(sin((q0+q1)/2),1.2,cos((q0+q1)/2)); m.tri(V3(sin(q0)*2.1,2.7,cos(q0)*2.1), V3(sin(q1)*2.1,2.7,cos(q1)*2.1), V3(0,3.6,0), c, normal: simd_normalize(d)); m.tri(V3(sin(q1)*2.1,2.7,cos(q1)*2.1), V3(sin(q0)*2.1,2.7,cos(q0)*2.1), V3(0,3.5,0), c*0.5, normal: V3(0,-1,0)) } }
        box(V3(1.9,0.1,0.3), V3(1.3,0.1,2.6), lin(a), round: 0.05); ball(V3(-1.5,0.4,1), 0.42, lin(0xFFFFFF), top: lin(a), seg: 10)
    }
    /// `after` is how far the race must get before it lights up.
    mutating func lantern(_ col: Int, after s: Float) {
        box(V3(0,0.15,0), V3(0.9,0.5,0.9), lin(0x5B5478), round: 0.1); tube(0.13, 3.5, lin(0x4A3A5E), seg: 8); box(V3(0,3.5,0), V3(1.7,0.14,0.14), lin(0x4A3A5E), round: 0.04)
        for e: Float in [-1,1] { let o = V3(e*0.72,2.65,0); sway = 0.1; glow = 100 + s; spin([(0.2,-0.48),(0.4,-0.3),(0.48,0),(0.4,0.3),(0.2,0.48)], lin(col)*0.8, top: lin(0xFFC878), seg: 12, at: o, smoothRings: true); glow = 0; for y: Float in [-0.55,0.45] { tube(0.23, 0.1, lin(0x4A3A5E), at: o + V3(0,y,0), seg: 8) }; tube(0.02, 0.4, lin(0x4A3A5E), at: o + V3(0,0.5,0), seg: 4); sway = 0 }
    }
    mutating func pagoda(_ roof: Int, tiers: Int = 3) {
        box(V3(0,0,0), V3(9,1.2,9), lin(0x7D769C), round: 0.2)
        for k in 0..<tiers { let y = 0.6 + Float(k)*3.9, s = 1 - Float(k)*0.2, w = 5.4*s, r = lin(roof)
            glow = 1.5; box(V3(0,y+1.4,0), V3(w,2.8,w), lin(0xFFB864), round: 0.05); glow = 0
            for a in 0..<4 { at(V3(0,y+1.4,0), yaw: Float(a) * .pi/2) { m in for j in -2...2 { m.box(V3(Float(j)*w/4.2,0,w/2), V3(0.18,2.8,0.18), lin(0x6B3B4E), round: 0.03) }; for h: Float in [-0.9,0.5] { m.box(V3(0,h,w/2), V3(w,0.12,0.12), lin(0x6B3B4E), round: 0.03) } } }
            let R = w*0.98 // curved, upswept eaves
            for a in 0..<4 { at(V3(0,y+2.7,0), yaw: Float(a) * .pi/2) { m in let n = 8; for j in 0..<n { func e(_ q: Int, _ t: Float) -> V3 { let u = Float(q)/Float(n)*2 - 1; let rr = mix(R, w*0.36, t); return V3(u*rr, pow(t,1.5)*1.75 + (1-t)*pow(abs(u),3)*0.75, rr) }
                for l in 0..<3 { let t0 = Float(l)/3, t1 = Float(l+1)/3; m.leaf(e(j,t0), e(j+1,t0), e(j+1,t1), e(j,t1), r*(0.7 + 0.14*Float(l)), normal: simd_normalize(V3(0,1.1,0.7)), tip: r*(0.8 + 0.14*Float(l))) } } } } }
        let h = 0.6 + Float(tiers)*3.9; spin([(0.5,h+0.2),(0.2,h+0.8),(0.35,h+1.2),(0,h+2.6)], lin(0xFFD25E), seg: 10)
    }
    mutating func gate(_ col: Int) {
        let c = lin(col); for s: Float in [-1,1] { spin([(0.75,-0.5),(0.75,0.6),(0.5,0.7),(0.42,8)], c*0.75, top: c, seg: 12, at: V3(s*5,0,0)) }
        box(V3(0,6.3,0), V3(12,0.55,0.5), c*0.9, round: 0.1); for k in -6...6 { let x = Float(k), y = 8.3 + pow(abs(x)/6,2.4)*0.9; box(V3(x*1.05,y,0), V3(1.15,0.6,1), c, round: 0.1); box(V3(x*1.05,y+0.4,0), V3(1.2,0.28,1.4), lin(0x3A2F5C), round: 0.08) }
    }
    mutating func crystal(_ a: Int, _ b: Int, _ g: inout SeededRNG, glow gl: Float = 0.7) {
        glow = gl; for k in 0..<6 { let h = k == 0 ? g.f(4.5,6.5) : g.f(1.4,3.4), r = h*0.15, an = Float(k)*1.26
            at(k == 0 ? V3(0,-0.4,0) : V3(cos(an)*0.9,-0.4,sin(an)*0.9), yaw: -an + .pi/2, pitch: k == 0 ? 0.06 : g.f(0.25,0.6)) { m in m.spin([(r*0.8,0),(r,h*0.72),(0,h)], lin(a), top: lin(b), seg: 6) } }; glow = 0
    }
    /// An arch of cut ice over the road: flat facets, deep blue at the feet and pale at the crown, capped with snow.
    mutating func snowman() {
        let w = lin(0xF8FBFF), s = lin(0xC3D6F0); ball(V3(0,0.9,0), 1.2, s, top: w, seg: 14); ball(V3(0,2.45,0), 0.85, s, top: w, seg: 14); ball(V3(0,3.65,0), 0.62, s, top: w, seg: 14)
        for x: Float in [-0.2,0.2] { ball(V3(x,3.78,0.55), 0.08, lin(0x2B2440), seg: 6) }; at(V3(0,3.6,0.55), pitch: .pi/2) { m in m.spin([(0.12,0),(0,0.75)], lin(0xFF8B3D), seg: 8) }
        spin([(0.55,2.95),(0.82,3.05),(0.82,3.25),(0.5,3.3)], lin(0xE8556A), seg: 14, smoothRings: true); spin([(0.68,4.1),(0.6,4.3),(0.3,4.9),(0,5.1)], lin(0x3DA8E8), seg: 12); ball(V3(0,5.15,0), 0.2, w, seg: 8)
        for x: Float in [-1,1] { rope([V3(x*0.7,2.6,0), V3(x*1.5,3.1,0.1), V3(x*1.9,3.6,0.1)], [0.07,0.05,0.03], lin(0x6E4B3C), seg: 5) }
    }
    mutating func planet(_ a: Int, _ b: Int, r: Float, rings: Bool) {
        glow = 0.22; let seg = 40, base = p.count, rows = 26, x = lin(a), y = lin(b)
        for q in 0...rows { for k in 0...seg { let th = Float(q)/Float(rows) * .pi, ph = Float(k % seg)/Float(seg)*6.2832, d = V3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph)); let w = 0.5 + 0.5*sin(d.y*9 + fbm(d.x*2+5, d.z*2+d.y*3)*4); vertex(d*r, d, mix(x, y, w)) } }
        for q in 0..<rows { for k in 0..<seg { let u = UInt32(base + q*(seg+1) + k), v = u + UInt32(seg+1); i += [u,v,u+1,u+1,v,v+1] } }
        if rings { for k in 0..<64 { let a0 = Float(k)/64*6.2832, a1 = Float(k+1)/64*6.2832; for (r0, r1, c) in [(Float(1.35),Float(1.6),lin(0xFFE3B8)),(1.66,2.0,lin(0xFFB4E4)),(2.05,2.2,lin(0xB9D9FF))] { leaf(V3(cos(a0)*r*r0,0,sin(a0)*r*r0), V3(cos(a1)*r*r0,0,sin(a1)*r*r0), V3(cos(a1)*r*r1,0,sin(a1)*r*r1), V3(cos(a0)*r*r1,0,sin(a0)*r*r1), c, normal: V3(0,1,0)) } } }; glow = 0
    }
    /// A floating garden on an upside-down swirl of soft-serve rock.
    mutating func island(_ g: inout SeededRNG, r: Float, home: Bool = false) {
        let hi = lin(0xE3C4F6), lo = lin(0x9C86E0); glow = 0.12
        for (y, w, h) in [(-0.22,0.93,0.34),(-0.56,0.72,0.36),(-0.9,0.48,0.32),(-1.18,0.26,0.28),(-1.4,0.11,0.2)] as [(Float,Float,Float)] { ball(V3(0.05*sin(y*9),y,0.05*cos(y*9))*r, V3(w,h,w)*r, mix(lo, lin(0xF2A8DC), -y*0.35), top: hi, bump: 0.05, seg: 18) }
        ball(V3(0,-0.02*r,0), V3(r,r*0.17,r), lin(0x74CDB8), top: lin(0xB4F0D2), bump: 0.06, seg: 22)
        for k in 0..<9 { let a = Float(k)*0.698 + g.f(-0.2,0.2); ball(V3(cos(a)*0.93,-0.07 - g.f(0,0.07),sin(a)*0.93)*r, V3(0.17,g.f(0.1,0.2),0.17)*r, lin(0x74CDB8), top: lin(0xA6E8CA), seg: 8) } // icing over the edge
        for _ in 0..<(home ? 2 : 4) { let a = g.f(0.6,5.2), q = g.f(0.3,0.68)*r, w = g.pick([(0xE27AB8,0xFFCBEA),(0x9478EA,0xDACBFF),(0x5CB8D4,0xBCF2FF)]); at(V3(cos(a)*q, r*0.12, sin(a)*q), yaw: a, scale: r*0.12) { m in m.roundTree(w.0, w.1, &g, bark: 0x7A5EA4, lush: 120); m.glow = 0.12 } }
        glow = 0; if home { at(V3(0,r*0.13,0), yaw: g.f(0,6), scale: r*0.1) { $0.cottage(0xFFF1FA, g.pick([0xFF9BD0,0x9C8CF0,0x7CC8EC]), lit: true, &g) } }
        else { at(V3(r*0.2,r*0.12,-r*0.3), scale: r*0.12) { m in m.crystal(0x7CE8FF, 0xFF9BE4, &g, glow: 0.9) } }
    }
    /// A round little spectator. `phase` offsets its hop.
    mutating func fan(_ fur: Int, ears: Int, shirt: Int, phase: Float) {
        let f = lin(fur); sway = 10 + phase; ball(V3(0,0.6,0), V3(0.46,0.6,0.42), lin(shirt)*0.8, top: lin(shirt), seg: 8); ball(V3(0,1.42,0), V3(0.56,0.5,0.5), f*0.9, top: f, seg: 10)
        for x: Float in [-1,1] { switch ears { case 0: ball(V3(x*0.36,1.86,0), V3(0.17,0.17,0.1), f, seg: 6); case 1: at(V3(x*0.32,1.74,0), roll: -x*0.3) { m in m.spin([(0.2,0),(0,0.42)], f, seg: 6) }; default: ball(V3(x*0.2,2.15,0), V3(0.12,0.42,0.09), f, seg: 6) }
            ball(V3(x*0.2,1.48,0.46), V3(0.07,0.1,0.04), lin(0x2B2036), seg: 5); ball(V3(x*0.52,1.0,0.12), V3(0.14,0.3,0.14), f, seg: 6) }
        ball(V3(0,1.3,0.46), V3(0.16,0.11,0.1), lin(0xFFF3E2), seg: 6); sway = 0
    }
    mutating func stand(_ col: Int, _ g: inout SeededRNG) {
        let c = lin(col); for k in 0..<4 { let y = Float(k)*0.95; box(V3(0,y*0.5+0.2,-Float(k)*1.6), V3(17,y+0.9,1.6), lin(0xFFF3E2)*0.9, round: 0.08, top: k % 2 == 0 ? c : lin(0xFFF3E2))
            for j in 0..<11 where g.f(0,1) < 0.86 { at(V3(Float(j)*1.48 - 7.4 + g.f(-0.2,0.2), y+0.65, -Float(k)*1.6), scale: g.f(0.85,1.05)) { m in m.fan(g.pick([0xFFD0A8,0xFFF6EA,0xE0C0A4,0xD9CCF7,0xECE8F2,0xB9E4B4,0xFFD9CC]), ears: Int(g.f(0,2.99)), shirt: g.pick([0xFFA3C0,0x94DCF5,0xFFDA9C,0xD0B6FF,0xA2DFB5]), phase: g.f(0,1)) } } }
        for x: Float in [-8.6,0,8.6] { tube(0.16, 7.4, lin(0xFFF8EE), at: V3(x,0,-6), seg: 8) }
        for k in 0..<9 { sway = 0.12; let x0 = Float(k)*2 - 9, q = k % 2 == 0 ? c : lin(0xFFF8EE); leaf(V3(x0,7.5,-6.4), V3(x0+2,7.5,-6.4), V3(x0+2,6.4,1.2), V3(x0,6.4,1.2), q, normal: simd_normalize(V3(0,1,0.15))); leaf(V3(x0,6.4,1.2), V3(x0+2,6.4,1.2), V3(x0+1.5,5.7,1.25), V3(x0+0.5,5.7,1.25), q, normal: V3(0,0.4,1)); sway = 0 }
    }
    mutating func bunting(_ a: V3, _ b: V3, sag: Float, _ cols: [Int], glowing: Float = 0) {
        func q(_ t: Float) -> V3 { mix(a, b, t) - V3(0, sag*4*t*(1-t), 0) }
        rope((0...14).map { q(Float($0)/14) }, [0.035], lin(0xFFF8EE), seg: 4); let n = Int(simd_distance(a, b) / 1.15), d = simd_normalize(b - a), nn = simd_normalize(simd_cross(d, V3(0,1,0)) + V3(0,0.4,0))
        for k in 0..<n { let o = q((Float(k)+0.5)/Float(n)), c = lin(cols[k % cols.count]); glow = glowing; sway = 0.3; if glowing > 0 { ball(o - V3(0,0.3,0), V3(0.2,0.27,0.2), c, seg: 8) } else { leaf(o - d*0.38, o + d*0.38, o - V3(0,0.85,0), o - V3(0,0.85,0), c, normal: nn) } }; sway = 0; glow = 0
    }
    mutating func chevron(_ col: Int, left: Bool) {
        for x: Float in [-1.6,1.6] { tube(0.1, 2.6, lin(0xFFF8EE), at: V3(x,-0.6,0), seg: 6) }; box(V3(0,2.2,0), V3(4.4,1.6,0.2), lin(0xFFF8EE), round: 0.1); glow = 0.5
        for k in -1...1 { for s: Float in [-1,1] { at(V3(Float(k)*1.3 + (left ? -0.15 : 0.15), 2.2 + s*0.28, 0.13), roll: (left ? 1 : -1)*s*0.75) { m in m.box(.zero, V3(0.9,0.24,0.06), lin(col), round: 0.03) } } }; glow = 0
    }
}
