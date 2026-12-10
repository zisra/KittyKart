import SceneKit

/// A kart to put a racer in. Every kart drives exactly the same: the choice is only about looks.
struct Chassis: Identifiable {
    let id: Int, name: String, blurb: String, price: Int
    static let all = [
        Chassis(id: 0, name: "Standard", blurb: "The classic go-kart, bright and simple.", price: 0),
        Chassis(id: 1, name: "Teacup", blurb: "A china teacup on its saucer, spoon and all.", price: 400),
        Chassis(id: 2, name: "Macaron", blurb: "A macaron on wheels, with a ruffle of cream.", price: 600),
        Chassis(id: 3, name: "Cloud Nine", blurb: "Soft puffs of cloud, trailing a little rainbow.", price: 900),
        Chassis(id: 4, name: "Apex", blurb: "A sleek racer with a tall rear wing.", price: 900),
        Chassis(id: 5, name: "Dune", blurb: "A dune buggy with a roll cage and big tyres.", price: 600),
        Chassis(id: 6, name: "Midnight", blurb: "A low sports car with a glow underneath.", price: 1200),
        Chassis(id: 7, name: "Seafoam", blurb: "A little sailboat on wheels. Its sail fills as you speed up.", price: 800),
    ]
    /// What each racer drives as a rival.
    static let favorite = [0, 5, 3, 1, 4, 6]
}

/// A curve through the points, for bent tubes.
func smooth(_ p: [V3], _ steps: Int = 6) -> [V3] {
    var out: [V3] = []; for k in 0..<(p.count-1) { let a = p[max(0,k-1)], b = p[k], c = p[k+1], d = p[min(p.count-1,k+2)]; for j in 0..<steps { let t = Float(j)/Float(steps), u = b*2 + (c - a)*t, v = (a*2 - b*5 + c*4 - d)*t*t, w = (b*3 - a - c*3 + d)*t*t*t; out.append((u + v + w)*0.5) } }
    return out + [p.last!]
}

extension Mesh {
    /// A curved panel between two lines of points, for mudguards and windscreens.
    mutating func panel(_ a: [V3], _ b: [V3], thick: Float) {
        // A negative thickness grows the other way: turn the normals round too, so the slab is never inside out (outlines need that)
        let w = V3(1,1,1), n = a.count, h = abs(thick), nn = a.indices.map { k -> V3 in simd_normalize(simd_cross(a[min(n-1,k+1)] - a[max(0,k-1)], b[k] - a[k]))*(thick < 0 ? -1 : 1) }
        func face(_ q: [(V3, V3)]) { let s = UInt32(p.count), flip = simd_dot(simd_cross(q[1].0 - q[0].0, q[2].0 - q[0].0), q[0].1) < 0; for v in q { vertex(v.0, v.1, w) }; i += flip ? [s,s+2,s+1,s,s+3,s+2] : [s,s+1,s+2,s,s+2,s+3] }
        for k in 0..<(n-1) { let x = nn[k], y = nn[k+1], u = x*h, v = y*h, side = simd_normalize(b[k] - a[k])
            face([(a[k],x),(a[k+1],y),(b[k+1],y),(b[k],x)]); face([(a[k] - u,-x),(a[k+1] - v,-y),(b[k+1] - v,-y),(b[k] - u,-x)]); face([(a[k],-side),(a[k+1],-side),(a[k+1] - v,-side),(a[k] - u,-side)]); face([(b[k],side),(b[k+1],side),(b[k+1] - v,side),(b[k] - u,side)]) }
        for (k, o) in [(0, 1), (n-1, n-2)] { let d = simd_normalize(a[k] - a[o]), u = nn[k]*h; face([(a[k],d),(b[k],d),(b[k] - u,d),(a[k] - u,d)]) }
    }
    typealias Slice = (z: Float, w: Float, lo: Float, hi: Float, e: Float)
    /// A smooth body stretched over slices from back to front: half width, bottom, top, and how square the corners are (2 is round).
    mutating func hull(_ s: [Slice], at o: V3 = .zero, seg: Int = 36, steps: Int = 7) {
        func cr(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ t: Float) -> Float { 0.5*(2*b + (c - a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t*t*t) }
        var fine: [Slice] = []; for k in 0..<(s.count-1) { let a = s[max(0,k-1)], b = s[k], c = s[k+1], d = s[min(s.count-1,k+2)]; for j in 0..<steps { let t = Float(j)/Float(steps); fine.append((cr(a.z,b.z,c.z,d.z,t), max(0.01, cr(a.w,b.w,c.w,d.w,t)), cr(a.lo,b.lo,c.lo,d.lo,t), cr(a.hi,b.hi,c.hi,d.hi,t), cr(a.e,b.e,c.e,d.e,t))) } }; fine.append(s.last!)
        func point(_ q: Slice, _ a: Float) -> V3 { let c = cos(a), n = sin(a), f = 2/q.e, h = (q.hi - q.lo)/2; return o + V3((c < 0 ? -1 : 1)*pow(abs(c), f)*q.w, q.lo + h + (n < 0 ? -1 : 1)*pow(abs(n), f)*h, q.z) }
        let ring = fine.map { q in (0..<seg).map { point(q, Float($0)/Float(seg)*2 * .pi) } }, base = UInt32(p.count), W = UInt32(seg + 1), white = V3(1,1,1)
        for (k, r) in ring.enumerated() { for b in 0...seg { let j = b % seg, u = r[(j+1) % seg] - r[(j+seg-1) % seg], v = ring[min(ring.count-1,k+1)][j] - ring[max(0,k-1)][j]; var nn = simd_cross(u, v); if simd_length_squared(nn) < 1e-10 { nn = V3(0,1,0) }; let c = V3(o.x, o.y + (fine[k].lo + fine[k].hi)/2, r[j].z); if simd_dot(nn, r[j] - c) < 0 { nn = -nn }; vertex(r[j], nn, white) } }
        for a in 0..<UInt32(ring.count-1) { for b in 0..<UInt32(seg) { let x = base + a*W + b, y = x + W; i += [x,x+1,y,x+1,y+1,y] } }
        for (k, d) in [(0, Float(-1)), (ring.count-1, 1)] { let q = fine[k], c0 = UInt32(p.count); vertex(o + V3(0,(q.lo+q.hi)/2,q.z), V3(0,0,d), white); for b in 0...seg { vertex(ring[k][b % seg], V3(0,0,d), white) }; for b in 0..<UInt32(seg) { i += d < 0 ? [c0,c0+2+b,c0+1+b] : [c0,c0+1+b,c0+2+b] } }
    }
}

extension KartModel {
    static let rainbow = drawImage(96, 8) { c in for (j, h) in [0xFF8FA6,0xFFC08A,0xFFE79A,0x9FE3B4,0x93C8F7,0xC3A8F7].enumerated() { c.setFillColor(rgb(h).cgColor); c.fill(CGRect(x: j*16, y: 0, width: 16, height: 8)) } }
    /// Where the racer's tail goes, so it never hides the back of the kart: position and size.
    static let tailRoom: [(V3, V3)] = [(V3(0,1.2,-1.45),V3(1,1,1)),(V3(-0.1,1.35,-0.75),V3(0.72,0.72,0.5)),(V3(0,1.4,-0.95),V3(0.7,0.95,0.2)),(V3(0,1.75,-1.35),V3(0.6,0.6,0.6)),(V3(0,1.1,-1.35),V3(0.85,0.85,0.85)),(V3(0,1.3,-0.95),V3(0.66,0.66,0.66)),(V3(0,1.2,-1.45),V3(0.9,0.9,0.9)),(V3(0,1.25,-1.4),V3(0.85,0.85,0.85))]
    enum Tire { case road, slick, knobbly, sweet, low }

    func buildKart(_ r: Racer, _ p: Paint, _ c: Chassis) {
        let paint = material(p.body, .paint(p.metal)), accent = material(p.accent, .paint(0)), dark = material(0x3A3350, .plain), chrome = material(0xE8E6F2, .chrome), trim = material(r.trim, .plain), lamp = material(0xFFF6D8, .glow(1.6)), tail = material(0xFF4A5E, .glow(1.2))
        bodyPaint = [paint]; accentPaint = [accent]
        func hull(_ m: SCNMaterial, _ s: [Mesh.Slice], x: Float = 0, y: Float = 0, on n: SCNNode? = nil) { var q = Mesh(); q.hull(s, at: V3(x,y,0)); put(n ?? body, q.geometry([m]), m, .zero) }
        func shape(_ m: SCNMaterial, on n: SCNNode? = nil, at o: V3 = .zero, _ f: (inout Mesh) -> Void) { var q = Mesh(); f(&q); put(n ?? body, q.geometry([m]), m, o) }
        func mover(_ o: V3, _ f: (SCNNode) -> Void) -> SCNNode { let n = SCNNode(); n.simdPosition = o; body.addChildNode(n); f(n); return n }
        func seat(_ back: SCNMaterial, y: Float = 1.25, tall: CGFloat = 1.25) { put(body, block(1.35, tall, 0.34, 0.17), back, V3(0,y,-1.12), rot: V3(-0.16,0,0)); put(body, block(1.05, tall - 0.3, 0.36, 0.17), trim, V3(0,y + 0.03,-1.08), rot: V3(-0.16,0,0)) }
        func lights(_ x: Float, _ y: Float, _ z: Float, _ r: CGFloat) { for s: Float in [-1,1] { put(body, orb(r), lamp, V3(s*x,y,z), scale: V3(1,1,0.6)); put(body, hoop(r, r*0.22), chrome, V3(s*x,y,z + 0.02), rot: V3(.pi/2,0,0)) } }
        func exhaust(_ x: Float, _ y: Float, _ z: Float, _ r: CGFloat = 0.17, tilt: Float = 0.25, length: CGFloat = 0.7) {
            let d = V3(0, sin(tilt), -cos(tilt)), L = Float(length); put(body, rod(r, length), chrome, V3(x,y,z) - d*L/2, rot: V3(.pi/2 + tilt,0,0)); put(body, rod(r*0.82, 0.03), dark, V3(x,y,z), rot: V3(.pi/2 + tilt,0,0))
            let f = SCNNode(); f.simdPosition = V3(x,y,z) + d*0.02; f.simdEulerAngles.x = tilt; body.addChildNode(f); let k = Float(r)/0.17
            for (q, col, len) in [(Float(0.2),0xFF6A2A,Float(1.2)),(0.14,0xFFB04A,0.85),(0.07,0xFFF6D0,0.5)] { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = rgb(col); m.blendMode = .add; m.transparency = 0.75; m.writesToDepthBuffer = false; put(f, orb(1, 24), m, V3(0,0,-len*0.5), scale: V3(q*k,q*k,len*0.62)).castsShadow = false }; flames.append(f)
        }
        func wheels(_ list: [(Float, Float, Float)], _ kind: Tire, width: Float = 1) {
            for (x, z, w) in list { for side: Float in [-1, 1] { let st = SCNNode(), sp = SCNNode(), W = CGFloat(w); st.simdPosition = V3(side*x,w,z); (kind == .knobbly ? root : body).addChildNode(st); st.addChildNode(sp); let turn = V3(0,0,Float.pi/2), rubber = material(0x2E2940, .rubber)
                switch kind {
                case .sweet: for s: Float in [-1,1] { put(sp, orb(W), paint, V3(s*0.13,0,0), scale: V3(0.24,1,1)) }; put(sp, rod(W*0.93, 0.24), accent, .zero, rot: turn); put(sp, orb(W*0.3), chrome, V3(side*0.27,0,0), scale: V3(0.5,1,1))
                case .knobbly: put(sp, hoop(W*0.68, W*0.33), rubber, .zero, scale: V3(1,1.5,1), rot: turn); for a in 0..<14 { let t = Float(a)/14*2 * .pi; for s: Float in [-1,1] { put(sp, block(0.26,0.13,0.18,0.03), rubber, V3(s*0.2,cos(t + s*0.11)*w*0.98,sin(t + s*0.11)*w*0.98), rot: V3(t + s*0.11,0,0)) } }; put(sp, rod(W*0.5, 0.5), accent, .zero, rot: turn); put(sp, rod(W*0.2, 0.58), chrome, .zero, rot: turn); for a in 0..<6 { let t = Float(a)/6*2 * .pi; put(sp, rod(0.06, 0.54, 12), dark, V3(0,cos(t)*w*0.36,sin(t)*w*0.36), rot: turn) }
                case .slick: put(sp, hoop(W*0.72, W*0.28), rubber, .zero, scale: V3(1,2.4*width,1), rot: turn); put(sp, rod(W*0.66, 0.62*CGFloat(width)), chrome, .zero, rot: turn); put(sp, rod(W*0.5, 0.64*CGFloat(width)), dark, .zero, rot: turn); for a in 0..<5 { let t = Float(a)*1.2566; put(sp, block(0.66*CGFloat(width),W*0.6,0.07,0.02), accent, V3(0,cos(t)*w*0.3,sin(t)*w*0.3), rot: V3(t,0,0)) }
                case .low: put(sp, hoop(W*0.82, W*0.18), rubber, .zero, scale: V3(1,2.6,1), rot: turn); put(sp, rod(W*0.8, 0.36), dark, .zero, rot: turn); for a in 0..<7 { let t = Float(a)/7*2 * .pi; put(sp, block(0.42,W*0.7,0.09,0.03), chrome, V3(0,cos(t)*w*0.42,sin(t)*w*0.42), rot: V3(t,0,0)) }; put(sp, rod(W*0.17, 0.46), accent, .zero, rot: turn)
                case .road: put(sp, hoop(W*0.7, W*0.3), rubber, .zero, scale: V3(1,1.45,1), rot: turn); put(sp, rod(W*0.62, 0.36), accent, .zero, rot: turn); put(sp, rod(W*0.2, 0.46), chrome, .zero, rot: turn); for a in 0..<5 { let t = Float(a)*1.2566; put(sp, rod(0.065, 0.4, 14), dark, V3(0,cos(t)*w*0.4,sin(t)*w*0.4), rot: turn) }
                }
                // How far round the wheel's pattern repeats: knobs, spokes or bolts. The wheel never turns more than part of it in one frame (see animate)
                let pitch: Float = 2 * .pi/[Tire.road: 5, .slick: 5, .knobbly: 14, .sweet: 1, .low: 7][kind]!
                spinners.append((sp, w, pitch)); if z > 0 { steerers.append(st) } } }
        }
        put(driver, hoop(0.34, 0.065), dark, V3(0,1.42,0.78), rot: V3(0.5,0,0)); put(driver, rod(0.05, 0.7), chrome, V3(0,1.2,1.02), rot: V3(1.0,0,0)) // steering wheel

        switch c.id {
        case 1: // Teacup: a china cup on its saucer, with a spoon that wobbles
            shape(paint) { m in m.spin([(0.9,0.5),(1.12,0.62),(1.38,0.92),(1.5,1.28),(1.53,1.55)], V3(1,1,1), seg: 56, at: V3(0,0,-0.1), smoothRings: true) }; shape(trim) { m in m.spin([(1.4,1.52),(1.3,1.2),(0.6,0.9),(0,0.88)], V3(1,1,1), seg: 48, at: V3(0,0,-0.1), smoothRings: true); m.i = m.i.enumerated().map { k, _ in m.i[k - k % 3 + [0,2,1][k % 3]] }; m.n = m.n.map { -$0 } }
            put(body, hoop(1.46, 0.085), accent, V3(0,1.56,-0.1)); put(body, hoop(1.22, 0.05), accent, V3(0,0.72,-0.1), scale: V3(1,0.8,1))
            shape(accent) { m in m.spin([(0.6,0.3),(1.3,0.36),(1.82,0.52),(1.9,0.6),(1.8,0.6),(1.2,0.46),(0.6,0.44)], V3(1,1,1), seg: 56, at: V3(0,0,-0.02), smoothRings: true) }; put(body, hoop(1.86, 0.055), paint, V3(0,0.59,-0.02)) // the saucer is the bumper
            for k in 0..<10 { let a = Float(k)/10*2 * .pi + 0.314; put(body, orb(0.12, 20), accent, V3(sin(a)*1.45,1.12,cos(a)*1.45 - 0.1), scale: V3(1,1,1)) }
            put(body, hoop(0.4, 0.12), paint, V3(0,1.08,-1.82), scale: V3(1,1,1.15), rot: V3(0,0,.pi/2)); lights(0.55, 0.86, 1.2, 0.13); for x: Float in [-1,1] { put(body, orb(0.1), tail, V3(x*0.85,0.8,-1.32)); exhaust(x*0.5, 0.42, -1.95, 0.12, tilt: 0.1) }
            let spoon = mover(V3(0.92,1.35,-0.95)) { n in put(n, pill(0.055, 1.7), chrome, V3(0,0.75,0)); put(n, orb(0.36), chrome, V3(0,1.85,0), scale: V3(0.8,1.15,0.26)); put(n, orb(0.3), accent, V3(0,1.85,-0.045), scale: V3(0.8,1.15,0.2)) }
            quirk = { t, v, boost, _ in let k = min(1, abs(v)/30); spoon.simdEulerAngles = V3(-0.28 - (boost ? 0.25 : 0) + sin(t*13)*0.06*k, 0, -0.3 + sin(t*9)*(0.04 + 0.09*k)) }
            wheels([(1.2,1.12,0.4),(1.24,-1.18,0.44)], .road)
        case 2: // Macaron: stacked shells with a ruffle of cream. The one behind the seat squeezes when you boost
            func shell(_ n: SCNNode, _ m: SCNMaterial, _ R: Float, _ h: Float, up: Bool, at o: V3) { shape(m, on: n, at: o) { q in let d: Float = up ? 1 : -1; let prof: [(Float, Float)] = [(R*0.97,0),(R,h*0.14),(R*0.97,h*0.4),(R*0.84,h*0.74),(R*0.55,h*0.95),(0,h)]; q.spin(up ? prof : prof.reversed().map { ($0.0, $0.1*d) }, V3(1,1,1), seg: 48, smoothRings: true) } }
            func cream(_ n: SCNNode, _ R: Float, _ o: V3, _ k: Int, _ r: CGFloat) { for j in 0..<k { let a = Float(j)/Float(k)*2 * .pi; put(n, orb(r, 18), accent, o + V3(sin(a)*R,0,cos(a)*R), scale: V3(1,0.85,1)) } }
            shell(body, paint, 1.62, 0.36, up: false, at: V3(0,0.68,0)); cream(body, 1.48, V3(0,0.8,0), 30, 0.19); put(body, rod(1.5, 0.22, 48), accent, V3(0,0.8,0)); shell(body, paint, 1.62, 0.46, up: true, at: V3(0,0.93,0))
            var halves: [SCNNode] = []; let back = mover(V3(0,1.85,-1.42)) { n in n.simdEulerAngles.x = .pi/2 - 0.16; cream(n, 0.88, .zero, 22, 0.14); put(n, rod(0.9, 0.18, 40), accent, .zero); for up in [true, false] { let h = SCNNode(); n.addChildNode(h); shell(h, paint, 1, 0.34, up: up, at: V3(0,up ? 0.1 : -0.1,0)); halves.append(h) } }; _ = back
            quirk = { t, v, boost, _ in let s = boost ? -0.07 + sin(t*30)*0.02 : sin(t*5)*0.02; halves[0].simdPosition.y = s; halves[1].simdPosition.y = -s }
            lights(0.5, 0.95, 1.5, 0.14); for x: Float in [-1,1] { put(body, orb(0.11), tail, V3(x*0.75,0.95,-1.42)); exhaust(x*0.42, 0.6, -1.95, 0.13, tilt: 0.12) }; wheels([(1.32,1.12,0.46),(1.36,-1.14,0.52)], .sweet)
        case 3: // Cloud Nine: soft puffs, with a small rainbow streaming out behind
            for (x, y, z, s) in [(0,0.62,0,1.12),(0,0.66,1.15,0.8),(0.62,0.58,1.5,0.56),(-0.62,0.58,1.5,0.56),(0,0.52,1.95,0.5),(0.98,0.62,0.45,0.66),(-0.98,0.62,0.45,0.66),(1.08,0.66,-0.5,0.7),(-1.08,0.66,-0.5,0.7),(0.62,0.74,-1.32,0.74),(-0.62,0.74,-1.32,0.74),(0,0.8,-1.45,0.72)] as [(Float, Float, Float, Float)] { put(body, orb(1, 40), paint, V3(x,y,z), scale: V3(s,s*0.72,s)) }
            for (x, y, z, s) in [(0,1.55,-1.3,0.6),(0.5,1.36,-1.28,0.45),(-0.5,1.36,-1.28,0.45),(0.78,1.14,-1.22,0.34),(-0.78,1.14,-1.22,0.34)] as [(Float, Float, Float, Float)] { put(body, orb(1, 32), accent, V3(x,y,z), scale: V3(s,s*0.95,s*0.72)) }
            put(body, block(1.5, 0.2, 3, 0.1), dark, V3(0,0.28,0)); var bows: [SCNNode] = []; let n = 12, stripes = SCNMaterial(); stripes.lightingModel = .constant; stripes.isDoubleSided = true; stripes.diffuse.contents = KartModel.rainbow; stripes.diffuse.mipFilter = .linear
            for k in 0..<n { let piece = SCNNode(); (bows.last ?? body).addChildNode(piece); piece.simdPosition = k == 0 ? V3(0,0.95,-1.9) : V3(0,0,-0.2); put(piece, SCNPlane(width: 0.92, height: 0.206), stripes, V3(0,0,-0.1), rot: V3(-.pi/2,0,0)).castsShadow = false; bows.append(piece) }
            quirk = { t, v, boost, _ in let k = min(1, abs(v)/32); for (i, b) in bows.enumerated() { b.simdEulerAngles.x = (i == 0 ? 0.55 - 0.35*k : -0.1 + 0.08*k) + sin(t*(4 + 6*k) - Float(i)*0.55)*(0.02 + 0.05*k); // an arch when parked, streaming when moving
                b.simdScale = V3(1, 1, boost ? 1.16 : 1) } }
            lights(0.36, 0.72, 2.02, 0.12); for x: Float in [-1,1] { put(body, orb(0.1), tail, V3(x*0.9,0.95,-1.82)); exhaust(x*0.62, 0.5, -2.12, 0.12, tilt: 0.1) }; wheels([(1.2,1.2,0.42),(1.26,-1.2,0.5)], .road)
        case 4: // Apex: a formula car whose rear wing lies flat when you boost
            hull(paint, [(-2.15,0.34,0.42,0.86,2.6),(-1.5,0.62,0.3,1.06,2.8),(-0.6,0.72,0.28,0.98,3),(0.4,0.66,0.28,0.92,3),(1.2,0.44,0.3,0.84,2.6),(2,0.27,0.36,0.64,2.4),(2.62,0.17,0.4,0.54,2.2)])
            for x: Float in [-1,1] { hull(paint, [(-1.35,0.16,0.34,0.62,2.6),(-0.7,0.34,0.3,0.84,3),(0.1,0.4,0.3,0.92,3.4),(0.52,0.4,0.34,0.94,4)], x: x*0.92); put(body, block(0.6,0.42,0.06,0.03), dark, V3(x*0.92,0.65,0.54)); put(body, block(0.06,0.06,2,0.03), accent, V3(x*1.3,0.62,-0.4))
                for z: Float in [1.42,-1.34] { for (y, q) in [(Float(0.46),Float(0.3)),(0.66,-0.24)] { put(body, rod(0.04, 1.1, 10), dark, V3(x*0.85,y,z + q*0.6), rot: V3(0,q,.pi/2)) } } }
            put(body, block(2.75,0.07,0.6,0.03), accent, V3(0,0.28,2.5)); put(body, block(2.5,0.06,0.28,0.03), paint, V3(0,0.4,2.28), rot: V3(-0.25,0,0)); for x: Float in [-1.38,1.38] { put(body, block(0.07,0.36,0.75,0.03), paint, V3(x,0.4,2.45)) }
            hull(accent, [(-0.4,0.1,0.95,1,2.4),(0.6,0.12,0.88,0.94,2.4),(1.6,0.1,0.66,0.76,2.4),(2.4,0.06,0.5,0.59,2.2)]); seat(dark, y: 1.2, tall: 1.1)
            for x: Float in [-1.22,1.22] { put(body, block(0.08,0.86,0.95,0.04), accent, V3(x,1.62,-2.1)) }; for x: Float in [-0.35,0.35] { put(body, block(0.07,0.9,0.3,0.03), dark, V3(x,1.25,-2.08), rot: V3(0.1,0,0)) }; put(body, block(2.4,0.08,0.5,0.04), paint, V3(0,1.62,-2.02), rot: V3(0.1,0,0))
            let flap = mover(V3(0,1.98,-2.28)) { n in put(n, block(2.36,0.07,0.46,0.035), paint, V3(0,0,0)); put(n, block(2.36,0.072,0.1,0.03), accent, V3(0,0.004,-0.2)) }; var open: Float = 0
            quirk = { _, _, boost, dt in open += ((boost ? 1 : 0) - open)*ease(10, dt); flap.simdEulerAngles.x = 0.75 - open*0.75 }
            put(body, block(0.34,0.16,0.08,0.03), tail, V3(0,0.66,-2.2)); lights(0.2, 0.66, 2.12, 0.06); for x: Float in [-1,1] { exhaust(x*0.2, 0.95, -2.2, 0.11, tilt: 0.15, length: 0.5) }; wheels([(1.3,1.46,0.5)], .slick, width: 0.85); wheels([(1.28,-1.34,0.6)], .slick)
        case 5: // Dune: a buggy with a roll cage, big tires and soft springs
            hull(paint, [(-1.5,0.72,0.72,1.22,3.4),(-0.8,0.86,0.62,1.2,3.6),(0.2,0.86,0.6,1.12,3.6),(1,0.74,0.62,1.2,3.2),(1.75,0.56,0.68,1.06,3),(2.08,0.44,0.73,0.96,2.8),(2.2,0.28,0.79,0.9,2.4),(2.23,0.02,0.84,0.86,2)]); put(body, block(1.5,0.14,3.3,0.06), dark, V3(0,0.6,0)); seat(dark, y: 1.5)
            shape(accent) { m in let w = V3(1,1,1), R: [Float] = [0.085]; for x: Float in [-1,1] { m.rope(smooth([V3(x*0.98,1,-1.25), V3(x*1.12,2,-1.25), V3(x*1.16,3,-1.3), V3(x*1.04,3.55,-1.32), V3(x*0.66,3.8,-1.33), V3(0,3.83,-1.33)]), R, w, seg: 10); m.rope([V3(x*1.06,3.4,-1.34), V3(x*0.96,2.3,-1.75), V3(x*0.72,1.15,-2.1)], R, w, seg: 10); m.rope(smooth([V3(x*1.04,1.62,-1.22), V3(x*1.12,1.5,-0.2), V3(x*1.04,1.36,0.75), V3(x*0.78,1.12,1.35)]), R, w, seg: 10) }; m.rope([V3(-0.86,2.3,-1.62), V3(0.86,2.3,-1.62)], R, w, seg: 10); for x: Float in [-1,1] { m.rope(smooth([V3(x*0.72,0.6,2.3), V3(x*0.71,1.02,2.3), V3(x*0.52,1.23,2.3), V3(x*0.28,1.25,2.3)]), R, w, seg: 10) }; m.rope([V3(-0.3,1.25,2.3), V3(0.3,1.25,2.3)], R, w, seg: 10) }
            put(body, block(1.7,0.16,0.16,0.06), dark, V3(0,3.98,-1.3)); for k in 0..<4 { put(body, orb(0.17), lamp, V3(Float(k)*0.44 - 0.66,4.02,-1.2), scale: V3(1,1,0.55)); put(body, hoop(0.17, 0.04), chrome, V3(Float(k)*0.44 - 0.66,4.02,-1.18), rot: V3(.pi/2,0,0)) }
            put(body, hoop(0.42, 0.2), material(0x2E2940, .rubber), V3(0,1.52,-2.02), rot: V3(.pi/2 - 0.15,0,0)); put(body, rod(0.36, 0.2), accent, V3(0,1.52,-2.02), rot: V3(.pi/2 - 0.15,0,0)); put(body, rod(0.13, 0.3), chrome, V3(0,1.52,-2.04), rot: V3(.pi/2 - 0.15,0,0)) // spare wheel
            for x: Float in [-1,1] { for z: Float in [1.36,-1.36] { shape(material(0xFF8A5C, .plain)) { m in m.rope((0...40).map { let u = Float($0)/40, a = u*5*2 * .pi; return V3(x*(0.86 + u*0.02) + cos(a)*0.13, 0.62 + u*0.72, z + sin(a)*0.13) }, [0.035], V3(1,1,1), seg: 6) }; put(body, rod(0.05, 0.9, 12), chrome, V3(x*0.87,1,z)) }; for (z, y, r, a, b, wide) in [(1.34,0.64,0.86,-0.75,0.95,0.3),(-1.36,0.72,0.96,-1,0.8,0.34)] as [(Float, Float, Float, Float, Float, Float)] { shape(paint) { m in let arc = (0...18).map { k -> V3 in let t = mix(a, b, Float(k)/18); return V3(0, y + cos(t)*r, z + sin(t)*r) }; m.panel(arc.map { $0 + V3(x*1.36 - wide,0,0) }, arc.map { $0 + V3(x*1.36 + wide,0,0) }, thick: -0.07) } }; put(body, orb(0.11), tail, V3(x*0.78,1.1,-1.56)); exhaust(x*0.58, 1.02, -2.2, 0.13, tilt: 0.45) }
            lights(0.36, 1.0, 2.02, 0.15); driver.simdPosition.y = 0.26; var bob: Float = 0, speed: Float = 0
            quirk = { [body] t, v, boost, dt in let bump = (sin(t*11) + sin(t*17.3 + 1))*0.035*min(1, abs(v)/25) + (boost ? 0.05 : 0); speed += ((bump - bob)*190 - speed*13)*min(dt, 0.02); bob += speed*min(dt, 0.02); body.simdPosition.y += bob }
            wheels([(1.36,1.34,0.64),(1.4,-1.36,0.72)], .knobbly)
        case 6: // Midnight: a wide street racer with a light strip, underglow and a wing that rises with speed
            hull(paint, [(-2.2,1,0.4,1.04,4.4),(-1.6,1.2,0.3,1.12,4.2),(-0.7,1.16,0.28,1.0,3.8),(0.3,1.1,0.28,0.94,3.6),(1.2,1.14,0.28,0.9,3.6),(1.95,1.02,0.3,0.74,3.4),(2.32,0.88,0.33,0.6,3.2),(2.42,0.7,0.38,0.53,2.8),(2.45,0.1,0.44,0.47,2)]); put(body, block(1.1,0.1,0.1,0.04), dark, V3(0,0.4,2.38))
            for x: Float in [-1,1] { hull(paint, [(-2.12,0.02,0.8,0.86,2),(-2,0.15,0.64,1.0,2.4),(-1.6,0.24,0.5,1.2,2.8),(-1.15,0.26,0.5,1.22,2.8),(-0.6,0.13,0.55,1,2.4),(-0.42,0.02,0.7,0.78,2)], x: x*1.16); hull(paint, [(0.42,0.02,0.66,0.72,2),(0.6,0.12,0.55,0.88,2.4),(1.05,0.22,0.5,1.04,2.8),(1.5,0.22,0.5,1.02,2.8),(2,0.12,0.5,0.76,2.4),(2.2,0.02,0.56,0.62,2)], x: x*1.14); hull(accent, [(-1.9,0.1,1.06,1.14,2.4),(-1.2,0.1,1,1.07,2.4)], x: x*0.34); hull(accent, [(1,0.1,0.86,0.93,2.4),(1.7,0.1,0.76,0.84,2.4),(2.25,0.08,0.58,0.64,2.4)], x: x*0.34) }
            let glow = material(p.accent, .glow(0.9)); glowPaint = [glow]; put(body, block(2,0.09,0.07,0.03), glow, V3(0,0.86,-2.21)); put(body, block(0.12,0.09,0.4,0.03), glow, V3(1.02,0.86,-2.04)); put(body, block(0.12,0.09,0.4,0.03), glow, V3(-1.02,0.86,-2.04)); put(body, block(1.7,0.26,0.12,0.05), dark, V3(0,0.48,-2.2)); for k in -2...2 { put(body, block(0.06,0.24,0.34,0.02), dark, V3(Float(k)*0.3,0.36,-2.2)) }
            for x: Float in [-1,1] { put(body, block(0.5,0.09,0.12,0.04), lamp, V3(x*0.68,0.66,2.1), rot: V3(0,x*0.35,-x*0.12)); put(body, block(0.28,0.1,0.06,0.03), tail, V3(x*0.75,0.7,-2.23)); for q in [Float(0.42),0.7] { exhaust(x*q, 0.46, -2.3, 0.1, tilt: 0.06, length: 0.4) } }
            shape(dark) { m in let arc = (0...22).map { k -> (V3, Float) in let t = mix(-1.15, 1.15, Float(k)/22); return (V3(sin(t)*0.95,0,0.25 + cos(t)*0.95), cos(t*1.2)) }; m.panel(arc.map { $0.0 + V3(0,0.86,0) }, arc.map { V3($0.0.x*0.9, 0.94 + 0.36*max(0,$0.1), $0.0.z - 0.22*max(0,$0.1)) }, thick: 0.05) }; seat(dark, y: 1.22, tall: 1.15)
            let wing = mover(V3(0,1.2,-1.95)) { n in put(n, block(2.3,0.09,0.5,0.045), paint, V3(0,0.5,0), rot: V3(0.1,0,0)); put(n, block(2.1,0.05,0.06,0.02), glow, V3(0,0.52,-0.25)); for x: Float in [-0.7,0.7] { put(n, block(0.08,0.9,0.22,0.03), dark, V3(x,0.1,0.02)) } }; var up: Float = 0
            let m = SCNMaterial(); m.lightingModel = .constant; m.blendMode = .add; m.writesToDepthBuffer = false; m.isDoubleSided = true; m.diffuse.contents = KartDot.image; m.multiply.contents = rgb(p.accent); under = m; let plane = SCNPlane(width: 4.6, height: 6.4), g = put(body, plane, m, V3(0,0.1,0), rot: V3(-.pi/2,0,0)); g.castsShadow = false; g.renderingOrder = 6
            quirk = { t, v, boost, dt in up += ((boost ? 1 : min(1, abs(v)/42)*0.55) - up)*ease(5, dt); wing.simdPosition.y = 0.86 + up*0.52; wing.simdEulerAngles.x = up*0.12; g.opacity = CGFloat(0.5 + 0.12*sin(t*3) + (boost ? 0.35 : 0)) }
            wheels([(1.24,1.32,0.5),(1.28,-1.38,0.55)], .low)
        case 7: // Seafoam: a little sailboat on wheels, with portholes, a life ring, and a sail that fills as you speed up
            let sail = material(0xFFF8EE, .paint(0)), wood = material(0xC98A5A, .plain)
            let hullLine: [Mesh.Slice] = [(-2.05,0.78,0.5,1.04,3.2),(-1.5,0.92,0.36,1.02,3),(-0.4,0.96,0.32,0.98,2.8),(0.6,0.92,0.32,1.02,2.6),(1.4,0.72,0.36,1.12,2.4),(2.0,0.42,0.46,1.24,2.2),(2.42,0.1,0.6,1.34,2)]
            hull(paint, hullLine); hull(accent, hullLine.map { ($0.z, $0.w + 0.035, $0.hi - 0.17, $0.hi + 0.012, $0.e) }) // the rubbing strake round the top
            hull(accent, hullLine.prefix(5).map { ($0.z, $0.w + 0.02, $0.lo - 0.01, $0.lo + 0.12, $0.e) }) // a waterline stripe
            put(body, block(1.5, 0.16, 3.6, 0.07), dark, V3(0,0.3,0)); seat(accent, y: 1.3)
            shape(wood) { m in m.hull([(1.0,0.66,1.0,1.1,2.4),(1.5,0.6,1.06,1.16,2.4),(2.0,0.36,1.18,1.27,2.2),(2.36,0.08,1.3,1.37,2)]) } // a little wooden foredeck
            for x: Float in [-1,1] { for z: Float in [0.55,-0.55] { put(body, hoop(0.17, 0.045), chrome, V3(x*0.955,0.74,z), rot: V3(0,0,.pi/2)); put(body, orb(0.15), material(0x6FC4E8, .glow(0.35)), V3(x*0.93,0.74,z), scale: V3(0.35,1,1)) } } // portholes
            put(body, hoop(0.34, 0.1), sail, V3(0,0.96,-2.1), rot: V3(.pi/2,0,0)); for k in 0..<4 { let a = Float(k)*Float.pi/2 + 0.785; put(body, block(0.2,0.12,0.24,0.04), tail, V3(cos(a)*0.34,0.96 + sin(a)*0.34,-2.1), rot: V3(0,0,a)) } // life ring
            put(body, rod(0.055, 1.6), wood, V3(0,1.85,1.45)); put(body, orb(0.09), accent, V3(0,2.68,1.45))
            let canvas = mover(V3(0,1.12,1.5)) { n in // the jib, from the mast to the bow; it bellies out with speed
                shape(sail, on: n) { m in let a = (0...10).map { k in V3(0, Float(k)*0.145, 0) }, b = (0...10).map { k -> V3 in let u = Float(k)/10; return V3(0.001, u*1.45, (1 - u)*0.88) }; m.panel(a, b, thick: 0.035) }
                put(n, block(0.04,0.07,0.9,0.02), accent, V3(0,0.03,0.44)) }
            lights(0.34, 1.0, 1.9, 0.1); for x: Float in [-1,1] { put(body, orb(0.1), tail, V3(x*0.62,0.86,-2.06)); exhaust(x*0.5, 0.5, -2.15, 0.12, tilt: 0.1) }
            var fill: Float = 0
            quirk = { [unowned self] t, v, boost, dt in fill += ((boost ? 1 : min(1, abs(v)/36)) - fill)*ease(4, dt); canvas.simdScale = V3(1 + fill*5, 1, 1); canvas.simdEulerAngles.y = 0.08 + fill*0.18 + sin(t*7)*0.03*fill
                sway = sin(t*2.2)*0.012*min(1, abs(v)/20) } // and a gentle roll, like a boat on a swell, which the game adds to the lean into a turn
            wheels([(1.18,1.28,0.48),(1.24,-1.3,0.54)], .road)
        default: // Standard: low nose, clean lines, small lights
            hull(paint, [(-2.02,0.66,0.42,0.9,3.4),(-1.4,0.8,0.32,0.92,3.4),(-0.4,0.84,0.3,0.82,3.4),(0.6,0.76,0.3,0.84,3.2),(1.4,0.58,0.32,0.78,2.8),(2.1,0.4,0.36,0.64,2.6),(2.5,0.28,0.4,0.55,2.4)])
            hull(accent, [(0.95,0.13,0.8,0.855,2.4),(1.5,0.13,0.7,0.785,2.4),(2.1,0.11,0.55,0.655,2.4),(2.45,0.08,0.45,0.575,2.4)]); put(body, block(1.5, 0.16, 3.5, 0.07), dark, V3(0,0.3,0))
            for x: Float in [-1, 1] { hull(paint, [(-0.95,0.12,0.42,0.72,2.6),(-0.4,0.25,0.36,0.84,3),(0.4,0.25,0.36,0.82,3),(0.95,0.12,0.42,0.68,2.6)], x: x*0.98); put(body, block(0.05,0.07,1.5,0.025), accent, V3(x*1.235,0.62,0)); put(body, block(0.36, 0.09, 0.08, 0.035), tail, V3(x*0.46,0.76,-2.03)); exhaust(x*0.4, 0.62, -2.3, 0.13, tilt: 0.16); put(body, block(0.07,0.5,0.2,0.03), dark, V3(x*0.7,1.12,-1.86), rot: V3(0.25,0,0)) }
            put(body, block(2.1,0.1,0.36,0.05), dark, V3(0,0.34,2.42)); put(body, block(1.7,0.08,0.2,0.04), accent, V3(0,0.42,2.46)); put(body, block(1.75,0.16,0.14,0.06), dark, V3(0,0.46,-2.06)); lights(0.36, 0.68, 1.84, 0.105); seat(accent)
            let lip = mover(V3(0,1.4,-1.8)) { n in put(n, block(2.05,0.08,0.52,0.04), paint, V3(0,0,-0.14)); for x: Float in [-1.04,1.04] { put(n, block(0.07,0.24,0.56,0.03), accent, V3(x,0,-0.14)) } }; var tip: Float = 0
            quirk = { _, _, boost, dt in tip += ((boost ? 1 : 0) - tip)*ease(9, dt); lip.simdEulerAngles.x = 0.1 + tip*0.36 }
            wheels([(1.18,1.3,0.48),(1.24,-1.28,0.56)], .road)
        }
    }
}
