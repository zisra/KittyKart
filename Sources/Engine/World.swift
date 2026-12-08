import SceneKit

/// One fully built world: track, landscape, sky and life. Safe to build off the main thread.
final class World {
    let theme: Theme, track: Track, root = SCNNode(), environment: CGImage
    private let shaders: Shaders, sky: SCNNode
    private var animated: [SCNMaterial] = [], spinners: [(SCNNode, Float)] = [], drifters: [(node: SCNNode, home: V3, phase: Float)] = [], birds: [SCNNode] = []
    private var rng: SeededRNG
    private var chunks: [SIMD2<Int32>: Mesh] = [:]
    private lazy var leafMat: SCNMaterial = keep(shaders.props())

    private func keep(_ m: SCNMaterial) -> SCNMaterial { animated.append(m); return m }

    init(_ t: Theme) {
        theme = t; track = Track(t); shaders = Shaders(t: t, length: track.length); environment = shaders.environment(); rng = SeededRNG(UInt64(t.id * 97 + 11))
        let dome = SCNSphere(radius: 1800); dome.segmentCount = 48
        sky = SCNNode(geometry: dome); sky.castsShadow = false; sky.renderingOrder = -1000
        dome.materials = [keep(shaders.sky())]; root.addChildNode(sky)
        if t.hasGround { buildTerrain() }
        if t.water != nil { buildWater() }
        buildRoad(); dressTrack(); scatter(); buildClouds(); buildFlock(); flush()
    }

    func update(time: Float, camera: V3) {
        sky.simdPosition = camera
        let v = NSNumber(value: time); for m in animated { m.setValue(v, forKey: "gtime") }
        for (n, s) in spinners { n.simdEulerAngles.z = time * s }
        for d in drifters { d.node.simdPosition = d.home + V3(sin(time*0.05 + d.phase)*14, sin(time*0.35 + d.phase)*1.8, cos(time*0.04 + d.phase)*14); d.node.simdEulerAngles.y = time*0.05 + d.phase }
        for (k, b) in birds.enumerated() {
            let a = time*0.14 + Float(k)*0.11, r = 95 + Float(k % 5)*7
            b.simdPosition = V3(cos(a)*r, 46 + sin(time*0.4 + Float(k))*4 + Float(k % 3)*3, sin(a)*r); b.simdEulerAngles.y = -a
            let f = sin(time*7 + Float(k)*1.7)*0.6; b.childNodes[0].simdEulerAngles.z = f; b.childNodes[1].simdEulerAngles.z = -f
        }
    }

    @discardableResult private func add(_ m: Mesh, _ mat: SCNMaterial, shadow: Bool = true, to parent: SCNNode? = nil) -> SCNNode {
        let n = SCNNode(geometry: m.geometry([mat])); n.castsShadow = shadow; (parent ?? root).addChildNode(n); return n
    }
    /// Props go into 130-unit tiles, so anything off screen is skipped as a block.
    private func prop(_ p: V3, yaw: Float = 0, scale: Float = 1, _ f: (inout Mesh) -> Void) {
        let key = SIMD2<Int32>(Int32(floor(p.x/130)), Int32(floor(p.z/130)))
        chunks[key, default: Mesh()].at(p, yaw: yaw, scale: scale, f)
    }
    private func flush() { for m in chunks.values where !m.i.isEmpty { add(m, leafMat) }; chunks = [:] }
    private func height(_ p: V3) -> Float { track.terrain(p.x, p.z).height }

    // MARK: Ground

    private func lampLight(_ p: V3) -> Float {
        var l: Float = 0; for q in track.lamps { let d = simd_distance_squared(V3(q.x,0,q.z), V3(p.x,0,p.z)); if d < 200 { l += exp(-d/26) } }
        return min(l, 1)
    }
    private func groundColor(_ h: Float, _ ny: Float, _ dist: Float, _ x: Float, _ z: Float) -> V3 {
        let n = fbm(x*0.03 + 11, z*0.03 + 5)
        var c = mix(lin(theme.main), lin(theme.alt), smooth(-0.25, 0.3, n))
        if let w = theme.water { c = mix(lin(theme.low), c, smooth(w + 0.7 + n, w + 2.4 + n*1.6, h)) }
        c = mix(c, lin(theme.high), smooth(0.86, 0.68, ny + n*0.08))
        if theme.road != .snow { c = mix(c, lin(theme.low)*0.85, (1 - smooth(track.half + 0.5, track.half + 3.4 + n*2, dist))*0.65) }   // worn verge
        if theme.id != 1 && theme.hasGround { c = mix(c, theme.road == .snow ? lin(0xF4F8FF) : lin(theme.high)*1.25, smooth(62, 105, h + n*18)) }
        return c
    }
    private func buildTerrain() {
        let n = 310, size: Float = 760, cell = size/Float(n), w = n + 1
        var h = [Float](repeating: 0, count: w*w), d = h
        h.withUnsafeMutableBufferPointer { hp in d.withUnsafeMutableBufferPointer { dp in
            nonisolated(unsafe) let hp = hp; nonisolated(unsafe) let dp = dp; let track = self.track
            DispatchQueue.concurrentPerform(iterations: w) { a in for b in 0..<w { let r = track.terrain(Float(b)*cell - size/2, Float(a)*cell - size/2); hp[a*w+b] = r.height; dp[a*w+b] = r.distance } }
        } }
        var m = Mesh()
        for a in 0..<w { for b in 0..<w {
            let x = Float(b)*cell - size/2, z = Float(a)*cell - size/2, y = h[a*w+b]
            let nn = simd_normalize(V3(h[a*w+max(0,b-1)] - h[a*w+min(n,b+1)], 2*cell, h[max(0,a-1)*w+b] - h[min(n,a+1)*w+b]))
            m.glow = theme.night ? lampLight(V3(x,0,z)) : 0
            m.vertex(V3(x,y,z), nn, groundColor(y, nn.y, d[a*w+b], x, z))
        } }
        for a in 0..<n { for b in 0..<n { let u = UInt32(a*w+b), v = u + UInt32(w); m.i += [u,v,u+1,u+1,v,v+1] } }
        let mat = keep(shaders.terrain()); add(m, mat)
        // Far mountains: the same landscape, carried on outwards with bigger triangles
        var far = Mesh(); let seg = 200, rings = 22
        for a in 0...rings { let r = 352 + pow(Float(a)/Float(rings), 1.5)*1150; for b in 0...seg {
            let q = Float(b % seg)/Float(seg)*2 * .pi
            func y(_ r: Float, _ q: Float) -> Float { track.terrain(cos(q)*r, sin(q)*r).height - (a == 0 ? 9 : a == 1 ? 3 : 0) }
            let x = cos(q)*r, z = sin(q)*r, e: Float = 9, yy = y(r, q)
            let nn = simd_normalize(V3(track.theme.natural(x-e,z) - track.theme.natural(x+e,z), 2*e, track.theme.natural(x,z-e) - track.theme.natural(x,z+e)))
            far.vertex(V3(x, yy, z), nn, groundColor(yy, nn.y, 400, x, z))
        } }
        for a in 0..<rings { for b in 0..<seg { let u = UInt32(a*(seg+1)+b), v = u + UInt32(seg+1); far.i += [u,u+1,v,u+1,v+1,v] } }
        add(far, mat, shadow: false)
    }
    private func buildWater() {
        var m = Mesh(); let level = theme.water!, n = 190, size: Float = 760, cell = size/Float(n)
        func v(_ x: Float, _ z: Float) { m.vertex(V3(x, level, z), V3(0,1,0), V3(clamp((level - track.terrain(x, z).height)/12, 0, 1), 0, 0)) }
        for a in 0...n { for b in 0...n { v(Float(b)*cell - size/2, Float(a)*cell - size/2) } }
        for a in 0..<n { for b in 0..<n { let u = UInt32(a*(n+1)+b), w = u + UInt32(n+1); if [u,u+1,w,w+1].contains(where: { m.c[Int($0)].x > 0 }) { m.i += [u,w,u+1,u+1,w,w+1] } } }
        if theme.id == 1 { let b0 = UInt32(m.p.count), R: Float = 1700, r: Float = size/2 // open sea to the horizon
            for q in [V2(-r,-r),V2(r,-r),V2(r,r),V2(-r,r),V2(-R,-R),V2(R,-R),V2(R,R),V2(-R,R)] { m.vertex(V3(q.x,level,q.y), V3(0,1,0), V3(1,0,0)) }
            for k: UInt32 in 0..<4 { let j = (k+1) % 4; m.i += [b0+k, b0+j, b0+4+k, b0+j, b0+4+j, b0+4+k] } }
        let mat = keep(shaders.water()); mat.isDoubleSided = true; add(m, mat, shadow: false).renderingOrder = 10
    }

    // MARK: Road

    private func buildRoad() {
        let H = track.half, prof: [(Float, Float)] = [(-H-1.5,-0.8),(-H-1.1,0.08),(-H-0.5,0.16),(-H,0.03),(-H*0.66,0.02),(-H*0.33,0.02),(0,0.02),(H*0.33,0.02),(H*0.66,0.02),(H,0.03),(H+0.5,0.16),(H+1.1,0.08),(H+1.5,-0.8)]
        var m = Mesh(); let n = track.count
        for i in 0...n {
            let s = Float(i)*track.step, t = track.tangents[i % n], r = Track.right(t), bk = track.bank[i % n]
            let up = simd_normalize(V3(0,1,0) - r*bk - t*(track.points[(i+1) % n].y - track.points[(i+n-1) % n].y)/(2*track.step))
            for (k, (l, y)) in prof.enumerated() {
                let p = track.position(s, lateral: l, up: y), edge: Float = k == 0 ? -1 : k == prof.count-1 ? 1 : 0
                let b0 = m.p.count; m.vertex(p, up + r*edge*1.5, V3(track.bridge[i % n], theme.night && theme.hasGround ? lampLight(p) : 0, 0)); m.t[b0] = V2(l, Float(i)*track.step)
            }
        }
        let w = prof.count
        for i in 0..<n { for k in 0..<(w-1) { let u = UInt32(i*w+k), v = u + UInt32(w); m.i += [u,u+1,v,u+1,v+1,v] } }
        let mat = keep(shaders.road()); mat.isDoubleSided = true; add(m, mat)

        let pad = keep(shaders.pad())
        for p in track.pads { var q = Mesh(); for a in 0...10 { for b in 0...4 { let u = Float(b)/4, v = Float(a)/10; q.vertex(track.position(p.s - 4.5 + v*9, lateral: p.lat + (u-0.5)*5.4, up: 0.09), V3(0,1,0), V3(1,1,1)); q.t[q.t.count-1] = V2(u,v) } }
            for a in 0..<10 { for b in 0..<4 { let u = UInt32(a*5+b), v = u+5; q.i += [u,u+1,v,u+1,v+1,v] } }; add(q, pad, shadow: false).renderingOrder = 5 }
        for r in track.ramps { // wedge with a glowing face
            var body = Mesh(), face = Mesh(); let W = Track.rampHalf
            for a in 0...10 { let v = Float(a)/10, s = r.s + v*Track.rampLength*0.999, y = track.rampLift(s, r.lat)
                for b in 0...4 { let u = Float(b)/4, p = track.position(s, lateral: r.lat + (u-0.5)*2*W, up: y + 0.05); body.vertex(p, V3(0,1,0), mix(lin(theme.accent), lin(0xFFF8EE), 0.55)); face.vertex(p + V3(0,0.06,0), V3(0,1,0), V3(1,1,1)); face.t[face.t.count-1] = V2(u,v) } }
            for a in 0..<10 { for b in 0..<4 { let u = UInt32(a*5+b), v = u+5; body.i += [u,u+1,v,u+1,v+1,v]; face.i += [u,u+1,v,u+1,v+1,v] } }
            for side: Float in [-1,1] { for a in 0..<10 { func q(_ a: Int, _ top: Bool) -> V3 { let s = r.s + Float(a)/10*Track.rampLength*0.999; return track.position(s, lateral: r.lat + side*W, up: top ? track.rampLift(s, r.lat) + 0.05 : 0) }
                body.leaf(q(a,false), q(a+1,false), q(a+1,true), q(a,true), lin(theme.accent), normal: Track.right(track.tangent(r.s))*side) } }
            let e = r.s + Track.rampLength*0.999; let lip = Track.rampHeight - 0.32
            func back(_ l0: Float, _ l1: Float, _ y0: Float, _ y1: Float, _ c: V3) { body.leaf(track.position(e, lateral: l0, up: y0), track.position(e, lateral: l1, up: y0), track.position(e, lateral: l1, up: y1), track.position(e, lateral: l0, up: y1), c, normal: track.tangent(r.s)) }
            for k in 0..<9 { let w = 2*W/9, l = r.lat - W + Float(k)*w; back(l, l + w, 0, lip, k % 2 == 0 ? lin(theme.accent)*0.85 : lin(0xFFF8EE)*0.9) } // candy-striped back
            back(r.lat - W, r.lat + W, lip, Track.rampHeight + 0.05, lin(theme.accent2))
            add(body, leafMat); add(face, pad, shadow: false).renderingOrder = 5 }
    }

    private func dressTrack() {
        let t = theme, H = track.half, L = track.length, fest = [t.accent, t.accent2, 0xFFFFFF, 0xFFD25E, 0x7BD3F0]
        // Rails on bridges, themed fencing on land
        var s: Float = 0; let gap: Float = 4
        while s < L - 1 {
            let br = track.isBridge(s), q = s
            for side: Float in [-1, 1] {
                let lat = side * (br ? H + 0.75 : H + 6.4), a = track.position(q, lateral: lat), b = track.position(min(q+gap, L), lateral: lat), yaw = track.heading(q)
                if !t.hasGround {
                    if Int(q/gap) % 3 == 0 { prop(a, yaw: yaw) { m in m.glow = 2.5; m.ball(V3(0,0.75,0), 0.32, lin(side > 0 ? t.accent : t.accent2), seg: 8); m.glow = 0; m.spin([(0.3,-0.3),(0.12,0.5)], lin(0xC9B4FF), seg: 8) } }
                } else if br {
                    prop(a) { m in m.box(V3(0,0.4,0), V3(0.3,1.9,0.3), lin(0x9A6C50), round: 0.06); m.rope([V3(0,1.05,0), b - a + V3(0,1.05,0)], [0.1], lin(0xB98A62), seg: 6); m.rope([V3(0,0.55,0), b - a + V3(0,0.55,0)], [0.07], lin(0xB98A62), seg: 6)
                        if Int(q/gap) % 3 == 0 { m.spin([(0.45,-14),(0.4,-0.6)], lin(0x6E4B3C), seg: 8) } }
                } else {
                    let ga = V3(a.x, height(a), a.z), gb = V3(b.x, height(b), b.z)
                    switch t.id {
                    case 1: if Int(q/gap) % 2 == 0 { prop(ga) { m in m.spin([(0.26,-0.5),(0.24,1.1),(0.3,1.15),(0,1.3)], lin(0xB98A62), seg: 8); let c = track.position(min(q+gap*2, L), lateral: lat); let e = V3(c.x, height(c), c.z) - ga; m.rope((0...6).map { let k = Float($0)/6; return e*k + V3(0, 0.95 - 1.5*k*(1-k), 0) }, [0.07], lin(0xF3E3CC), seg: 5) } }
                    case 2: if Int(q/gap) % 2 == 0 { prop(ga, yaw: yaw) { m in m.box(V3(0,0.35,0), V3(0.5,1.2,0.5), lin(0x7D769C), round: 0.08); m.box(V3(0,1.05,0), V3(0.75,0.22,0.75), lin(0x9A92BC), round: 0.08) } }
                    case 3: if Int(q/gap) % 2 == 0 { prop(ga) { m in m.tube(0.07, 2, lin(0xE8556A), at: V3(0,-0.4,0), seg: 6); m.sway = 0.25; m.leaf(V3(0,1.6,0), V3(0,1.1,0), V3(0.9,1.2,0.2), V3(0.9,1.5,0.2), lin(Int(q/gap) % 4 == 0 ? t.accent : 0xE8556A), normal: V3(0,0.3,1)); m.sway = 0 } }
                    default: prop(ga, yaw: yaw) { m in m.box(V3(0,0.45,0), V3(0.22,1.4,0.22), lin(0xFFF8EE), round: 0.06); m.at(.zero, yaw: -yaw) { w in for y: Float in [0.45,0.9] { w.rope([V3(0,y,0), gb - ga + V3(0,y,0)], [0.075], lin(0xFFF3E2), seg: 5) } } }
                    }
                }
            }
            s += gap
        }
        for p in track.lamps { prop(p, yaw: track.heading(track.project(p, near: nearest(p)).s), scale: 1.15) { $0.lantern(0xFF7A4A) } }
        // Arrow boards on the outside of sharp corners
        var lastSign: Float = -100
        for i in stride(from: 0, to: track.count, by: 3) where abs(track.curve[i]) > 0.019 && Float(i)*track.step - lastSign > 17 {
            let q = Float(i)*track.step, left = track.curve[i] > 0; lastSign = q; if track.isBridge(q) && t.hasGround { continue }
            let p = track.position(q, lateral: (left ? 1 : -1)*(H + (t.hasGround ? 7.6 : 2.4))); prop(p, yaw: track.heading(q) + .pi + (left ? -0.35 : 0.35)) { $0.chevron(t.accent, left: left) }
        }
        // Start arch, stands, flags overhead
        prop(track.position(0), yaw: track.heading(0)) { m in
            for x: Float in [-1,1] { let X = x*(H+2.6)
                for k in 0..<8 { m.spin([(0.95,Float(k)*1.15 - 0.6),(0.95,Float(k)*1.15 + 0.55)], lin(k % 2 == 0 ? t.accent : 0xFFF8EE), seg: 18, at: V3(X,0,0)) }
                m.ball(V3(X,9.6,0), 1.25, lin(0xF0B63C), top: lin(0xFFE08A), seg: 18)
                for (j, c) in [t.accent2, 0xFFFFFF, t.accent, 0xFFD25E].enumerated() { m.sway = 0.4; m.ball(V3(X + x*(1.6 + Float(j % 2)*0.9), 7.6 + Float(j)*0.95, Float(j % 3)*0.8 - 0.8), V3(0.75,0.9,0.75), lin(c)*0.8, top: lin(c), seg: 12); m.sway = 0 } }
            for k in 0..<24 { let a0 = Float(k)/24, a1 = Float(k+1)/24; func q(_ a: Float) -> V3 { V3((a*2-1)*(H+2.6), 8.6 + sin(a * .pi)*2.1, 0) }; let a = q(a0), b = q(a1); m.glow = t.night ? 0.8 : 0.1
                for z: Float in [-0.45,0.45] { m.leaf(a + V3(0,-1.1,z), b + V3(0,-1.1,z), b + V3(0,1.1,z), a + V3(0,1.1,z), lin(t.accent), normal: V3(0,0,z*2), tip: mix(lin(t.accent), lin(t.accent2), 0.6)) }
                m.leaf(a + V3(0,1.1,-0.45), b + V3(0,1.1,-0.45), b + V3(0,1.1,0.45), a + V3(0,1.1,0.45), lin(0xFFF8EE), normal: V3(0,1,0)); m.leaf(a + V3(0,-1.1,-0.45), b + V3(0,-1.1,-0.45), b + V3(0,-1.1,0.45), a + V3(0,-1.1,0.45), lin(0xFFF8EE), normal: V3(0,-1,0)); m.glow = 0 }
            for k in 0..<9 where k != 4 { let a = (Float(k)+0.5)/9; for z: Float in [-1,1] { m.at(V3((a*2-1)*(H+1.2), 8.6 + sin(a * .pi)*2.1, z*0.5), yaw: z > 0 ? 0 : .pi) { w in w.glow = 0.6; w.pawPrint(lin(0xFFFFFF)); w.glow = 0 } } }
        }
        for f: Float in [0.04, 0.965, 0.33, 0.66] where !track.isBridge(L*f) || !t.hasGround {
            for side: Float in [-1, 1] { var p = track.position(L*f, lateral: side*(H + (t.hasGround ? 11 : 9))); if t.hasGround { p.y = height(p) + 0.1; if p.y < (theme.water ?? -99) + 1 { continue } } else { p.y -= 0.6 }
                var g = rng; _ = rng.next(); prop(p, yaw: track.heading(L*f) + side * .pi/2) { $0.stand(side > 0 ? t.accent : t.accent2, &g) } }
        }
        for k in 0..<(t.hasGround ? 9 : 6) { let q = L*(Float(k)+0.55)/9; if track.isBridge(q) && t.hasGround { continue }
            let a = track.position(q, lateral: -H-3.4), b = track.position(q, lateral: H+3.4)
            prop(a) { m in for o in [V3.zero, b - a] { m.spin([(0.18,-1),(0.12,8.4)], lin(0xFFF8EE), seg: 8, at: o); m.ball(o + V3(0,8.5,0), 0.25, lin(0xFFD25E), seg: 8) }; m.bunting(V3(0,8.3,0), b - a + V3(0,8.3,0), sag: 1.3, t.night ? [0xFF9A5C, 0xFFC36B, t.accent] : fest, glowing: t.night ? 3.5 : 0) } }
    }
    private func nearest(_ p: V3) -> Float { var b = 0, d = Float.infinity; for i in 0..<track.count { let q = simd_distance_squared(track.flat[i], V3(p.x,0,p.z)); if q < d { d = q; b = i } }; return Float(b)*track.step }

    // MARK: Life

    /// Tries random places until `count` are dry, flat enough and clear of the road.
    private func place(_ count: Int, clear: Float, within: Float = 330, near: Float = .infinity, minUp: Float = 1.6, flat: Float = 1.6, _ f: (V3, inout SeededRNG) -> Void) {
        var n = 0, tries = 0
        while n < count && tries < count*14 {
            tries += 1; var p: V3
            if near < .infinity { let s = rng.f(0, track.length); p = track.position(s, lateral: (rng.f(0,1) < 0.5 ? -1 : 1)*(track.half + clear + pow(rng.f(0,1), 1.6)*near)) }
            else { let a = rng.f(0, 6.2832), r = sqrt(rng.f(0.0,1))*within; p = V3(cos(a)*r, 0, sin(a)*r) }
            let (h, d) = track.terrain(p.x, p.z); if d < track.half + clear || (theme.water != nil && h < theme.water! + minUp) { continue }
            if abs(track.terrain(p.x+2,p.z).height - h) > flat || abs(track.terrain(p.x,p.z+2).height - h) > flat { continue }
            p.y = h; f(p, &rng); n += 1
        }
    }
    private func floating(_ count: Int, _ f: (V3, inout SeededRNG) -> Void) { // spots on open water
        var n = 0, tries = 0
        while n < count && tries < 3000 { tries += 1; let a = rng.f(0,6.2832), r = rng.f(30, theme.id == 1 ? 520 : 200), p = V3(cos(a)*r, theme.water!, sin(a)*r), (h, d) = track.terrain(p.x, p.z); if h < theme.water! - 2.5 && d > track.half + 12 { f(p, &rng); n += 1 } }
    }
    private func spinner(_ m: Mesh, at p: V3, yaw: Float, speed: Float) { let h = SCNNode(), n = SCNNode(geometry: m.geometry([leafMat])); h.simdPosition = p; h.simdEulerAngles.y = yaw; h.addChildNode(n); root.addChildNode(h); spinners.append((n, speed)) }
    private func drifter(_ p: V3, _ scale: Float, _ f: (inout Mesh) -> Void) { var m = Mesh(); m.at(.zero, scale: scale, f); let n = add(m, leafMat); n.simdPosition = p; drifters.append((n, p, p.x)) }

    private func scatter() {
        switch theme.id {
        case 0:
            let woods: [(Int, Int)] = [(0x3F8A3C,0xA8D84E),(0x4F9A3A,0xC6E05A),(0xD9628A,0xFFC4D8),(0xE08A34,0xFFD46A)]
            place(330, clear: 11) { p, g in let w = woods[min(3, Int(pow(g.f(0,1), 1.7)*4))]; var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.85,1.7)) { $0.roundTree(w.0, w.1, &q) } }
            place(130, clear: 12, near: 48) { p, g in let w = woods[min(3, Int(g.f(0,1)*4))]; var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.75)) { $0.roundTree(w.0, w.1, &q) } }
            place(170, clear: 8, near: 26) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.2)) { $0.bush(0x357A38, 0x8CC94A, berry: 0xF0405E, &q) } }
            place(420, clear: 7.5, near: 34) { p, g in var q = g; _ = g.next(); prop(p, scale: g.f(0.8,1.25)) { $0.flowers([0xFF7FA6,0xFFFFFF,0xFFD25E,0xC9A0FF], &q) } }
            place(34, clear: 9, near: 40) { p, g in let c = g.pick([0xF0506E,0xFF9A5C,0xB98CFF]); prop(p, scale: g.f(0.6,1.3)) { $0.toadstool(c) } }
            place(13, clear: 17, within: 210, flat: 0.7) { p, g in var q = g; _ = g.next(); let r = g.pick([0xE0607A,0x5FA8C8,0xE89A4A,0x8E78C8]); prop(p, yaw: g.f(0,6), scale: 1.25) { $0.cottage(0xFFF1DC, r, lit: false, &q) } }
            place(5, clear: 19, within: 220, flat: 0.9) { p, g in let y = g.f(0,6); prop(p, yaw: y, scale: 1.7) { $0.windmill() }; var b = Mesh(); b.at(.zero, scale: 1.7) { $0.windmillBlades() }; spinner(b, at: p + V3(sin(y)*3.9, 15.6, cos(y)*3.9), yaw: y, speed: 0.5) }
            for k in 0..<8 { let a = Float(k)*0.785 + 0.3, r = rng.f(110,260), c = [(0xFF6F9C,0xFFF8EE),(0xFFC36B,0xE8556A),(0x5FB8E8,0xFFF8EE),(0xB98CFF,0xFFD25E)][k % 4]; drifter(V3(cos(a)*r, rng.f(48,85), sin(a)*r), 1.9) { $0.balloon(c.0, c.1) } }
        case 1:
            place(190, clear: 8.5, within: 215, minUp: 0.9) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.95,1.6)) { $0.palm(&q) } }
            place(80, clear: 8, near: 22, minUp: 1.5) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.5)) { $0.palm(&q) } }
            place(70, clear: 13, within: 150, minUp: 5) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.9,1.4)) { $0.roundTree(0x3E8A4A, 0xB4D85A, &q) } }
            place(130, clear: 8, near: 30, minUp: 2.5) { p, g in var q = g; _ = g.next(); let hi = g.pick([0x9CCB55,0xFF8FA8]); prop(p, scale: g.f(0.7,1.2)) { $0.bush(0x2F7A4A, hi, berry: hi == 0x9CCB55 ? 0xFF5F7A : nil, &q) } }
            place(220, clear: 7.5, near: 34, minUp: 3) { p, g in var q = g; _ = g.next(); prop(p) { $0.flowers([0xFF6F7F,0xFFB347,0xFFF1DC,0xFF9BD0], &q) } }
            place(46, clear: 11, within: 225, minUp: 0.5, flat: 0.6) { p, g in if p.y < 4.5 { let c = g.pick([0xFF6F7F,0x37C8C3,0xFFC36B]); prop(p, yaw: g.f(0,6), scale: 1.15) { $0.parasol(c) } } }
            place(60, clear: 10, within: 240, minUp: 0.1) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.9)) { $0.rock(0xB08F86, &q) } }
            place(12, clear: 16, within: 170, flat: 0.7) { p, g in var q = g; _ = g.next(); let r = g.pick([0x37A8B0,0xF0806A,0xE8A84A]); prop(p, yaw: g.f(0,6), scale: 1.2) { $0.cottage(0xFFF6EA, r, lit: true, &q) } }
            let l = V3(178, 0, -48); prop(V3(l.x, max(height(l), 0.5), l.z), scale: 1.7) { $0.lighthouse() }
            floating(26) { p, g in let c = g.pick([0xFF7F6A,0x37C8C3,0xFFC36B,0xB98CFF]); prop(p, yaw: g.f(0,6), scale: g.f(1,1.8)) { $0.sailboat(c) } }
        case 2:
            place(270, clear: 9) { p, g in var q = g; _ = g.next(); let w = g.pick([(0xC8508E,0xFFC0E0),(0xB04C9A,0xFFB0DC),(0x7A50B8,0xD8B8FF),(0x2F7A68,0x78CFA0)]); prop(p, yaw: g.f(0,6), scale: g.f(0.9,1.8)) { $0.glow = 0.1; $0.roundTree(w.0, w.1, &q, bark: 0x5A3F58) } }
            place(140, clear: 11, near: 42) { p, g in var q = g; _ = g.next(); let w = g.pick([(0xC8508E,0xFFC0E0),(0xB04C9A,0xFFB0DC),(0x7A50B8,0xD8B8FF)]); prop(p, yaw: g.f(0,6), scale: g.f(1,1.7)) { $0.glow = 0.1; $0.roundTree(w.0, w.1, &q, bark: 0x5A3F58) } }
            place(130, clear: 8, near: 28) { p, g in var q = g; _ = g.next(); prop(p, scale: g.f(0.7,1.1)) { $0.bush(0x24604E, 0x5FB08A, berry: 0xFFB0DC, &q) } }
            place(330, clear: 7, near: 30) { p, g in var q = g; _ = g.next(); prop(p) { $0.flowers([0x9BE8FF,0xFFB0F0,0xC9A0FF], &q, glowing: 1.4) } }
            place(60, clear: 8, near: 26) { p, g in let c = g.pick([0x6FD8E8,0xC78CFF]); prop(p, scale: g.f(0.5,1.1)) { $0.glow = 1.0; $0.toadstool(c); $0.glow = 0 } }
            place(9, clear: 19, within: 215, flat: 0.8) { p, g in let c = g.pick([0x4B3F8C,0x8C3F6E,0x2F6E7A]), n = Int(g.f(2,4.9)); prop(p, yaw: g.f(0,6), scale: 1.2) { $0.pagoda(c, tiers: n) } }
            place(10, clear: 15, within: 190, flat: 0.8) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: 1.15) { $0.cottage(0xD8CCE8, 0x5A4A9C, lit: true, &q) } }
            for f: Float in [0.17, 0.205, 0.24, 0.72, 0.755, 0.79] where !track.isBridge(track.length*f) { prop(track.position(track.length*f), yaw: track.heading(track.length*f), scale: (track.half + 2.2)/5) { $0.gate(0xE2506A) } }
            place(40, clear: 9, within: 240, minUp: 0.2) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.6)) { $0.rock(0x77709C, &q) } }
            floating(46) { p, g in let c = g.pick([0xFF9A5C,0xFFC36B,0xFF7FB0]); prop(p) { m in m.sway = -0.12; m.box(V3(0,0.1,0), V3(1,0.14,1), lin(0x6B3B4E), round: 0.04); m.glow = 5; m.spin([(0.34,0.15),(0.42,0.5),(0.3,0.95)], lin(c), seg: 8); m.glow = 0; m.sway = 0 } }
            for _ in 0..<34 { let a = rng.f(0,6.28), r = rng.f(30,230), c = rng.pick([0xFF9A5C,0xFFB45E,0xFF7FA0]); drifter(V3(cos(a)*r, rng.f(22,70), sin(a)*r), 1.5) { m in m.glow = 4; m.spin([(0.5,0),(0.75,0.6),(0.7,1.4),(0.3,1.8)], lin(c), top: lin(0xFFC878), seg: 10, smoothRings: true); m.glow = 0 } }
        case 3:
            place(420, clear: 10, flat: 2.2) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.9,2)) { $0.pine(0x2B5F6A, 0x5C9C98, snow: true, &q) } }
            place(170, clear: 10, near: 40, flat: 2.6) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.9)) { $0.pine(0x2B5F6A, 0x5C9C98, snow: true, &q) } }
            place(120, clear: 8, near: 36, flat: 2.4) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.6,1.9)) { $0.rock(0x7F8BA8, &q, snow: true) } }
            place(74, clear: 8.5, near: 40, flat: 2.4) { p, g in var q = g; _ = g.next(); let c = g.pick([(0x3FA8F0,0xC8F4FF),(0x7A7CF0,0xE4D8FF),(0x3CD0B8,0xD0FFF0)]); prop(p, yaw: g.f(0,6), scale: g.f(0.6,1.7)) { $0.crystal(c.0, c.1, &q) } }
            place(26, clear: 8, near: 12, flat: 1) { p, g in prop(p, yaw: g.f(0,6), scale: g.f(0.8,1.1)) { $0.snowman() } }
            place(17, clear: 17, within: 230, flat: 1) { p, g in var q = g; _ = g.next(); let r = g.pick([0x9A4A50,0x3F6E9C,0x6E5AA0]); prop(p, yaw: g.f(0,6), scale: 1.3) { $0.cottage(0xB98560, r, lit: true, snow: true, &q) } }
            for f: Float in [0.46, 0.475, 0.49, 0.505] { let s = track.length*f; prop(track.position(s), yaw: track.heading(s)) { m in m.glow = 0.5; for k in 0...14 { let a = Float(k)/14 * .pi, R = track.half + 4.2; m.ball(V3(cos(a)*R, sin(a)*(R*0.86) - 0.6, 0), V3(2.1,2.1,2.5), lin(0x62B8EE), top: lin(0xDFF8FF), bump: 0.3, seg: 8) }; m.glow = 0 } }
        default:
            for k in 0..<44 { let s = track.length*Float(k)/44, side: Float = k % 2 == 0 ? 1 : -1; var p = track.position(s, lateral: side*rng.f(28,85)); p.y += rng.f(-26,16); let d = track.terrain(p.x, p.z).distance; if d < 34 { continue }
                var g = rng; _ = rng.next(); let r = rng.f(5, min(13, d - 25)); prop(p, yaw: rng.f(0,6)) { $0.island(&g, r: r) } }
            let sys: [(V3, Float, Int, Int, Bool)] = [(V3(330,120,-260),62,0xFF9BC8,0xFFE3B8,true),(V3(-420,70,-120),40,0x6FD8F0,0xB98CFF,false),(V3(-190,170,380),34,0xFFC36B,0xFF7F8A,true),(V3(150,40,470),46,0x8CF0C0,0x4A9CE8,false),(V3(0,210,-560),80,0x9A78F0,0xFFB4E4,true)]
            for (p, r, a, b, ring) in sys { var m = Mesh(); m.at(.zero, pitch: 0.35, roll: 0.3) { $0.planet(a, b, r: r, rings: ring) }; add(m, leafMat, shadow: false).simdPosition = p }
            for _ in 0..<80 { var p = track.position(rng.f(0,track.length), lateral: (rng.f(0,1) < 0.5 ? -1 : 1)*rng.f(16,60)); p.y += rng.f(-8,24); if track.terrain(p.x,p.z).distance < 14 { continue }; let c = rng.pick([0xFFE27A,0xFF9BE4,0x9BE8FF]); prop(p, yaw: rng.f(0,6), scale: rng.f(0.6,1.5)) { m in m.sway = -0.6; m.glow = 3; m.star(lin(c)); m.glow = 0; m.sway = 0 } }
            var sea = Mesh(); for q in [V2(-1,-1),V2(1,-1),V2(1,1),V2(-1,1)] { sea.vertex(V3(q.x*1700,-62,q.y*1700), V3(0,1,0), V3(1,1,1)) }; sea.i = [0,2,1,0,3,2]; let mat = keep(shaders.cloudSea()); mat.isDoubleSided = true; add(sea, mat, shadow: false)
        }
        if theme.grass > 0 { buildGrass() }
    }
    private func buildGrass() {
        var tiles: [SIMD2<Int32>: Mesh] = [:]; let tip = lin(theme.tip)
        place(theme.grass/4, clear: 1.7, near: 30, minUp: 1.5, flat: 2) { p, g in
            let key = SIMD2<Int32>(Int32(floor(p.x/70)), Int32(floor(p.z/70))), base = groundColor(p.y, 1, 99, p.x, p.z), gl = theme.night ? lampLight(p)*0.5 : 0
            tiles[key, default: Mesh()].at(p) { m in m.glow = gl
                for _ in 0..<7 { let o = V3(g.f(-0.8,0.8),-0.08,g.f(-0.8,0.8)), h = g.f(0.35,0.95), a = g.f(0,6.28), w = V3(cos(a),0,sin(a))*0.085, lean = V3(g.f(-0.28,0.28),h,g.f(-0.28,0.28)); m.tri(o - w, o + w, o + lean, base*0.72, normal: V3(0,1,0), sways: (0,0,h*0.75), tip: mix(base, tip, g.f(0.35,0.85))) } }
        }
        for m in tiles.values { add(m, leafMat, shadow: false) }
    }
    private func buildClouds() {
        let mat = keep(shaders.puff()), holder = SCNNode(); holder.castsShadow = false; root.addChildNode(holder)
        for _ in 0..<(theme.night ? 9 : 20) { var m = Mesh(); let a = rng.f(0,6.28), r = rng.f(330,900); m.at(.zero, yaw: -a + .pi/2, scale: rng.f(2,5)) { $0.cloud(&rng) }; add(m, mat, shadow: false, to: holder).simdPosition = V3(cos(a)*r, rng.f(95,210) + (theme.id == 4 ? -120 : 0), sin(a)*r) }
        holder.runAction(.repeatForever(.rotateBy(x: 0, y: .pi*2, z: 0, duration: 1500)))
    }
    private func buildFlock() {
        guard theme.id != 4 else { return }
        for _ in 0..<14 { let b = SCNNode(); for s: Float in [-1,1] { var m = Mesh(); let c = lin(theme.night ? 0xB9B0E8 : 0xFFFFFF); m.leaf(.zero, V3(s*1.2,0.12,-0.25), V3(s*2.1,0,0.35), V3(0,0,0.7), c, normal: V3(0,1,0)); b.addChildNode(SCNNode(geometry: m.geometry([leafMat]))) }; b.castsShadow = false; root.addChildNode(b); birds.append(b) }
    }
}

extension Mesh {
    mutating func pawPrint(_ c: V3) { ball(V3(0,-0.2,0), V3(0.36,0.3,0.1), c, seg: 10); for (x, y) in [(-0.42,0.12),(-0.15,0.36),(0.15,0.36),(0.42,0.12)] as [(Float, Float)] { ball(V3(x,y,0), V3(0.13,0.17,0.08), c, seg: 8) } }
    mutating func star(_ c: V3) { for z: Float in [-0.35,0.35] { for k in 0..<10 { func q(_ k: Int) -> V3 { let a = Float(k)*0.6283 + .pi/2, r: Float = k % 2 == 0 ? 1.1 : 0.55; return V3(cos(a)*r, sin(a)*r, 0) }; let a = z > 0 ? q(k) : q(k+1), b = z > 0 ? q(k+1) : q(k); tri(V3(0,0,z), a, b, c) } } }
}
