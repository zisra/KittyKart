import SceneKit

/// One fully built world: track, landscape, sky and life. Safe to build off the main thread.
final class World {
    let theme: Theme, track: Track, root = SCNNode(), environment: CGImage
    let life = Life(); private let shaders: Shaders, sky: SCNNode
    /// Places already spoken for, so trees and rocks stay out of them.
    var reserved: [(V3, Float)] = [], rng2: SeededRNG, cave: (Float, Float)?; private var guarding = false
    private var animated: [SCNMaterial] = [], spinners: [(SCNNode, Float)] = [], drifters: [(node: SCNNode, home: V3, phase: Float)] = [], birds: [SCNNode] = []
    private var clouds: [(node: SCNNode, angle: Float, r: Float, y: Float, speed: Float)] = []
    private var rng: SeededRNG
    private var chunks: [SIMD2<Int32>: Mesh] = [:]
    lazy var leafMat: SCNMaterial = calm(keep(shaders.props()))
    lazy var lineMat: SCNMaterial = keep(shaders.outline())
    private var roadMap: MTLTexture?, calmed: [SCNMaterial] = [], lamplit: [SCNMaterial] = [], dome: SCNMaterial?

    /// Hands a material the road map, so it can soften away from the track.
    private func calm(_ m: SCNMaterial) -> SCNMaterial {
        guard theme.calm > 0, let roadMap else { return m }
        m.setValue(SCNMaterialProperty(contents: roadMap), forKey: "kroad"); m.setValue(NSNumber(value: Float(0)), forKey: "kfocus"); calmed.append(m); return m
    }
    private func paintRoadMap(_ distance: [Float], _ w: Int) {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: w, mipmapped: false); d.usage = .shaderRead
        roadMap = MTLCreateSystemDefaultDevice()?.makeTexture(descriptor: d); roadMap?.replace(region: MTLRegionMake2D(0, 0, w, w), mipmapLevel: 0, withBytes: distance.map { UInt8(clamp($0/Shaders.mapReach, 0, 1)*255) }, bytesPerRow: w)
    }

    private func keep(_ m: SCNMaterial) -> SCNMaterial { animated.append(m); return m }

    init(_ t: Theme) {
        theme = t; track = Track(t); shaders = Shaders(t: t, length: track.length); environment = shaders.environment(); rng = SeededRNG(UInt64(t.id * 97 + 11)); rng2 = SeededRNG(UInt64(t.id * 131 + 7))
        let ball = SCNSphere(radius: 2450); ball.segmentCount = 48
        sky = SCNNode(geometry: ball); sky.castsShadow = false; sky.renderingOrder = -10 // scenery (-20), then sky, clouds, and everything that moves
        let skin = shaders.sky(); ball.materials = [keep(skin)]; self.dome = skin; root.addChildNode(sky)
        if t.hasGround { buildTerrain() } else if t.calm > 0 { let w = 191, cell = Shaders.mapSize/Float(w-1); paintRoadMap((0..<w*w).map { track.terrain(Float($0 % w)*cell - Shaders.mapSize/2, Float($0/w)*cell - Shaders.mapSize/2).distance }, w) }
        if t.water != nil { buildWater() }
        settleLife(); buildRoad(); dressTrack(); guarding = true; scatter(); guarding = false; buildClouds(); buildFlock(); flush()
    }

    /// `focus` is 0 when there is time to look around and 1 at full boost.
    func update(time: Float, camera: V3, focus: Float = 0, stage st: Stage = Stage()) {
        live(time, camera, st)
        // Fans jump as you pass, lanterns come on ahead of the leader on the first lap, and the evening draws in
        let cheer = NSValue(scnVector4: SCNVector4(CGFloat(st.player.x), CGFloat(st.player.z), CGFloat(st.cheer), st.racing ? 1 : 0)); leafMat.setValue(cheer, forKey: "kcheer"); lineMat.setValue(cheer, forKey: "kcheer")
        if theme.lampsWait { let lit = NSNumber(value: st.racing ? st.lead + 46 : 1e6); for m in [leafMat] + lamplit { m.setValue(lit, forKey: "klit") } }
        if theme.dusk != nil { let e = NSNumber(value: life.mood); for m in animated { m.setValue(e, forKey: "kev") } }
        if theme.aurora > 0 { dome?.setValue(NSNumber(value: 0.5 + 0.5*life.mood + 0.95*life.show), forKey: "kshow") }
        let f = NSNumber(value: focus); for m in calmed { m.setValue(f, forKey: "kfocus") }
        sky.simdPosition = camera
        let v = NSNumber(value: time); for m in animated { m.setValue(v, forKey: "gtime") }
        for c in clouds { let a = c.angle + time*c.speed; c.node.simdPosition = V3(cos(a)*c.r, c.y, sin(a)*c.r); c.node.simdLook(at: camera, up: V3(0,1,0), localFront: V3(0,0,1)) }
        for (n, s) in spinners { n.simdEulerAngles.z = time * s }
        for d in drifters { d.node.simdPosition = d.home + V3(sin(time*0.05 + d.phase)*14, sin(time*0.35 + d.phase)*1.8, cos(time*0.04 + d.phase)*14); d.node.simdEulerAngles.y = time*0.05 + d.phase }
        for (k, b) in birds.enumerated() {
            let a = time*0.14 + Float(k)*0.11, r = 95 + Float(k % 5)*7
            b.simdPosition = V3(cos(a)*r, 46 + sin(time*0.4 + Float(k))*4 + Float(k % 3)*3, sin(a)*r); b.simdEulerAngles.y = -a
            let f = sin(time*7 + Float(k)*1.7)*0.6; b.childNodes[0].simdEulerAngles.z = f; b.childNodes[1].simdEulerAngles.z = -f
        }
    }

    func turn(_ n: SCNNode, _ speed: Float) { spinners.append((n, speed)) }
    @discardableResult func add(_ m: Mesh, _ mat: SCNMaterial, shadow: Bool = true, to parent: SCNNode? = nil) -> SCNNode {
        let n = SCNNode(geometry: m.geometry([mat])); n.castsShadow = shadow; n.renderingOrder = -20; (parent ?? root).addChildNode(n); if mat === leafMat && shadow { inked(n) }; return n
    }
    /// The scenery's share of the outlines (see `Toon`). Grass, far hills and other shadowless filler are left without.
    @discardableResult func inked(_ n: SCNNode) -> SCNNode {
        guard let g = n.geometry, let e = g.elements.first else { return n }
        // Flags, bunting and wings are cards drawn from both sides. An outline would cover one side, so they go without.
        var tri: [UInt32] = []; e.data.withUnsafeBytes { b in tri = (0..<e.primitiveCount*3).map { b.loadUnaligned(fromByteOffset: $0*4, as: UInt32.self) } }
        var seen = Set<SIMD3<UInt32>>(); for t in stride(from: 0, to: tri.count, by: 3) { seen.insert(SIMD3(tri[t], tri[t+1], tri[t+2])) }
        var keep: [UInt32] = []; keep.reserveCapacity(tri.count); for t in stride(from: 0, to: tri.count, by: 3) { let a = tri[t], b = tri[t+1], c = tri[t+2]; if !seen.contains(SIMD3(a, c, b)) && !seen.contains(SIMD3(b, a, c)) && !seen.contains(SIMD3(c, b, a)) { keep += [a, b, c] } }
        guard !keep.isEmpty else { return n }
        let h = SCNGeometry(sources: g.sources, elements: [SCNGeometryElement(data: keep.withUnsafeBytes { Data($0) }, primitiveType: .triangles, primitiveCount: keep.count/3, bytesPerIndex: 4)]); h.materials = [lineMat]
        let o = SCNNode(geometry: h); o.name = "outline"; o.castsShadow = false; o.renderingOrder = n.renderingOrder; n.addChildNode(o); return n
    }
    /// Props go into 130-unit tiles, so anything off screen is skipped as a block.
    func prop(_ p: V3, yaw: Float = 0, scale: Float = 1, _ f: (inout Mesh) -> Void) {
        if guarding && taken(p) { return }
        let key = SIMD2<Int32>(Int32(floor(p.x/130)), Int32(floor(p.z/130)))
        chunks[key, default: Mesh()].at(p, yaw: yaw, scale: scale, f)
    }
    private func flush() { for var m in chunks.values where !m.i.isEmpty { let fine = m.takeFine(); add(m, leafMat); if let fine { add(fine, leafMat, shadow: false) } }; chunks = [:] }
    /// How leafy a tree needs to be: full beside the road, plain puffs further off.
    private func lush(_ p: V3) -> Int { let d = track.terrain(p.x, p.z).distance; return d < 38 ? 240 : d < 75 ? 120 : 0 }
    func height(_ p: V3) -> Float { track.terrain(p.x, p.z).height }

    // MARK: Ground

    private func lampLight(_ p: V3) -> Float { lamp(p).light }
    /// How much lamplight falls here, and how far round the lap the nearest lamp is.
    private func lamp(_ p: V3) -> (light: Float, s: Float) {
        var l: Float = 0, best = Float.infinity, s: Float = 0; for (k, q) in track.lamps.enumerated() { let d = simd_distance_squared(V3(q.x,0,q.z), V3(p.x,0,p.z)); if d < 200 { l += exp(-d/26) }; if d < best { best = d; s = 12 + Float(k)*24 } }
        return (min(l, 1), s)
    }
    private func groundColor(_ h: Float, _ ny: Float, _ dist: Float, _ x: Float, _ z: Float) -> V3 {
        let n = fbm(x*0.03 + 11, z*0.03 + 5)
        var c = mix(lin(theme.main), lin(theme.alt), smooth(-0.25, 0.3, n))
        if let w = theme.water { c = mix(lin(theme.low), c, smooth(w + 0.7 + n, w + 2.4 + n*1.6, h)) }
        c = mix(c, lin(theme.high), smooth(0.86, 0.68, ny + n*0.08))
        if theme.road != .snow { c = mix(c, lin(theme.low)*0.85, (1 - smooth(track.half + 0.5, track.half + 3.4 + n*2, dist))*0.65) }   // worn verge
        if let far = theme.layers { // near hills, far hills and peaks each get their own colour, so haze can separate them
            let r = sqrt(x*x + z*z) + n*40
            if !theme.fields.isEmpty { let u = (x*0.82 + z*0.57)/58 + n*0.35, v = (z*0.82 - x*0.57)/44 - n*0.3, k = noise(floor(u) + 31, floor(v) + 17), e = min(min(u - floor(u), 1 - u + floor(u)), min(v - floor(v), 1 - v + floor(v)))
                let patch = lin(theme.fields[min(theme.fields.count-1, Int(k*Float(theme.fields.count)))]); c = mix(c, patch*(e < 0.05 ? 0.8 : 1), smooth(215, 285, r)*(1 - smooth(760, 900, r))) }
            c = mix(c, lin(far.hill), smooth(480, 640, r)*0.7); c = mix(c, lin(far.peak), smooth(850, 980, r)); c = mix(c, lin(far.cap), smooth(theme.capAt, theme.capAt + 55, h + n*36)*smooth(850, 980, r))
            return theme.id == 1 && r > 400 ? mix(lin(theme.low), c, smooth(2, 7, h + n*2)) : c // the islands keep their beaches
        }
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
            let q = theme.night ? lamp(V3(x,0,z)) : (0, 0); m.glow = q.0; m.sway = q.1
            m.vertex(V3(x,y,z), nn, groundColor(y, nn.y, d[a*w+b], x, z))
        } }
        for a in 0..<n { for b in 0..<n { let u = UInt32(a*w+b), v = u + UInt32(w); m.i += [u,v,u+1,u+1,v,v+1] } }
        if theme.calm > 0 { paintRoadMap(d, w) }
        let mat = calm(keep(shaders.terrain())); lamplit.append(mat); add(m, mat)
        // Far mountains: the same landscape, carried on outwards with bigger triangles
        var far = Mesh(); let seg = 360, rings = 64
        for a in 0...rings { let r = 352 + pow(Float(a)/Float(rings), 1.5)*1150; for b in 0...seg {
            let q = Float(b % seg)/Float(seg)*2 * .pi
            func y(_ r: Float, _ q: Float) -> Float { track.terrain(cos(q)*r, sin(q)*r).height - 9*smooth(381, 366, max(abs(cos(q)*r), abs(sin(q)*r))) } // tucked under the near ground
            let x = cos(q)*r, z = sin(q)*r, e: Float = 9, yy = y(r, q)
            let nn = simd_normalize(V3(track.theme.natural(x-e,z) - track.theme.natural(x+e,z), 2*e, track.theme.natural(x,z-e) - track.theme.natural(x,z+e)))
            far.glow = theme.id == 2 ? -0.75*smooth(theme.capAt, theme.capAt + 55, yy + fbm(x*0.03 + 11, z*0.03 + 5)*36) : 0; far.vertex(V3(x, yy, z), nn, groundColor(yy, nn.y, 400, x, z))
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
                let b0 = m.p.count; m.vertex(p, up + r*edge*1.5, V3(track.bridge[i % n], theme.night && theme.hasGround ? lampLight(p) : 0, sheltered(Float(i)*track.step))); m.t[b0] = V2(l, Float(i)*track.step)
            }
        }
        let w = prof.count
        for i in 0..<n { for k in 0..<(w-1) { let u = UInt32(i*w+k), v = u + UInt32(w); m.i += [u,u+1,v,u+1,v+1,v] } }
        let mat = keep(shaders.road()); mat.isDoubleSided = true; lamplit.append(mat); add(m, mat)
        if !track.puddles.isEmpty { let wet = keep(shaders.puddle()); for (k, p) in track.puddles.enumerated() { var q = Mesh(); for a in 0...8 { for b in 0...8 { let u = Float(a)/4 - 1, v = Float(b)/4 - 1; q.vertex(track.position(p.s + v*p.r*1.5, lateral: p.lat + u*p.r, up: 0.055), V3(0,1,0), V3(Float(k)*7,0,0)); q.t[q.t.count-1] = V2(u, v) } }; for a in 0..<8 { for b in 0..<8 { let u = UInt32(a*9+b), v = u+9; q.i += [u,v,u+1,u+1,v,v+1,u,u+1,v,u+1,v+1,v] } }; add(q, wet, shadow: false).renderingOrder = 3 } }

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

    /// 1 inside the ice cave, easing off at its mouths.
    private func sheltered(_ s: Float) -> Float { guard let c = cave else { return 0 }; return smooth(c.0 - 3, c.0 + 14, s)*(1 - smooth(c.1 - 14, c.1 + 3, s)) }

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
                    case 3: if Int(q/gap) % 4 == 0 { prop(ga) { m in m.tube(0.08, 2, lin(0xFFF8EE), at: V3(0,-0.4,0), seg: 6); m.sway = 0.25; m.leaf(V3(0,1.6,0), V3(0,1.1,0), V3(0.9,1.2,0.2), V3(0.9,1.5,0.2), lin(side > 0 ? t.accent : 0xFF8FA8), normal: V3(0,0.3,1)); m.sway = 0 } }
                    default: prop(ga, yaw: yaw) { m in m.box(V3(0,0.45,0), V3(0.22,1.4,0.22), lin(0xFFF8EE), round: 0.06); m.at(.zero, yaw: -yaw) { w in for y: Float in [0.45,0.9] { w.rope([V3(0,y,0), gb - ga + V3(0,y,0)], [0.075], lin(0xFFF3E2), seg: 5) } } }
                    }
                }
            }
            s += gap
        }
        for (k, p) in track.lamps.enumerated() { prop(p, yaw: track.heading(track.project(p, near: nearest(p)).s), scale: 1.15) { $0.lantern(0xFF7A4A, after: 12 + Float(k)*24) } }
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
            for k in 0..<9 where k != 4 { let a = (Float(k)+0.5)/9; for z: Float in [-1,1] { m.at(V3((a*2-1)*(H+1.2), 8.6 + sin(a * .pi)*2.1, z*0.5), yaw: z > 0 ? 0 : .pi) { w in w.glow = 0.6; k % 2 == 0 ? w.badge(Motif.bowLoops + [Motif.knot], 1.25, lin(0xFFFFFF)) : w.badge([Motif.heart], 0.85, lin(0xFFFFFF)); w.glow = 0 } } }
        }
        for f: Float in [0.04, 0.965, 0.33, 0.66] where !track.isBridge(L*f) || !t.hasGround {
            for side: Float in [-1, 1] { var p = track.position(L*f, lateral: side*(H + (t.hasGround ? 11 : 9))); if t.hasGround { p.y = height(p) + 0.1; if p.y < (theme.water ?? -99) + 1 { continue } } else { p.y -= 0.6 }
                var g = rng; _ = rng.next(); prop(p, yaw: track.heading(L*f) + side * .pi/2) { $0.stand(side > 0 ? t.accent : t.accent2, &g) } }
        }
        for k in t.calm > 0 ? [0, 2, 5, 7] : Array(0..<(t.hasGround ? 9 : 6)) { let q = L*(Float(k)+0.55)/9; if track.isBridge(q) && t.hasGround { continue }
            let a = track.position(q, lateral: -H-3.4), b = track.position(q, lateral: H+3.4)
            prop(a) { m in for o in [V3.zero, b - a] { m.spin([(0.18,-1),(0.12,9.2)], lin(0xFFF8EE), seg: 8, at: o); m.ball(o + V3(0,9.3,0), 0.25, lin(0xFFD25E), seg: 8) }; m.bunting(V3(0,9.1,0), b - a + V3(0,9.1,0), sag: 1.3, t.night ? [0xFF9AA8, 0xFFE3C8, t.accent] : t.calm > 0 ? [t.id == 1 ? t.accent2 : t.accent, 0xFFF8EE] : fest, glowing: t.night ? 3.5 : 0) } }
    }
    func nearest(_ p: V3) -> Float { var b = 0, d = Float.infinity; for i in 0..<track.count { let q = simd_distance_squared(track.flat[i], V3(p.x,0,p.z)); if q < d { d = q; b = i } }; return Float(b)*track.step }

    // MARK: Life

    /// Tries random places until `count` are dry, flat enough and clear of the road.
    private func place(_ count: Int, clear: Float, within: Float = 330, near: Float = .infinity, minUp: Float = 1.6, flat: Float = 1.6, _ f: (V3, inout SeededRNG) -> Void) {
        let clear = theme.code == nil ? clear : clear + 2.5 // made tracks bend in places nobody planned for, so their scenery keeps a little further back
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
    func spinner(_ m: Mesh, at p: V3, yaw: Float, speed: Float) { let h = SCNNode(), n = SCNNode(geometry: m.geometry([leafMat])); h.simdPosition = p; h.simdEulerAngles.y = yaw; h.addChildNode(inked(n)); root.addChildNode(h); spinners.append((n, speed)) }
    private func drifter(_ p: V3, _ scale: Float, _ f: (inout Mesh) -> Void) { var m = Mesh(); m.at(.zero, scale: scale, f); let n = add(m, leafMat); n.simdPosition = p; drifters.append((n, p, p.x)) }

    private func scatter() {
        switch theme.id {
        case 0:
            let green = [(0x3F8A3C,0xA0D258),(0x4A9448,0xB4DC6A)], pink = (0xF07FA4,0xFFC6DA), sage = (0x62A884,0xBDE6BC), peach = (0xFA9F92,0xFFD5C8) // no gold: that belongs to the coins
            func grove(_ p: V3, _ g: inout SeededRNG) -> (Int, Int) { let k = noise(p.x*0.014 + 40, p.z*0.014 + 9) + g.f(-0.05,0.05); return k > 0.68 ? pink : k < 0.27 ? sage : k > 0.63 ? peach : g.pick(green) }
            place(330, clear: 11) { p, g in let w = grove(p, &g); var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.85,1.7)) { $0.roundTree(w.0, w.1, &q, lush: lush(p)) } }
            place(130, clear: 12, near: 48) { p, g in let w = grove(p, &g); var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.75)) { $0.roundTree(w.0, w.1, &q, lush: lush(p)) } }
            place(120, clear: 10, near: 30) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.2)) { $0.bush(0x357A38, 0x8CC94A, berry: 0xF0405E, &q) } }
            place(330, clear: 12, near: 40) { p, g in var q = g; _ = g.next(); prop(p, scale: g.f(0.8,1.25)) { $0.flowers([0xFF9DBB,0xFFFFFF,0xFFF0C4,0xD3B8FF], &q) } }
            place(34, clear: 9, near: 40) { p, g in let c = g.pick([0xF0506E,0xFF9A5C,0xB98CFF]); prop(p, scale: g.f(0.6,1.3)) { $0.toadstool(c) } }
            place(13, clear: 17, within: 210, flat: 0.7) { p, g in var q = g; _ = g.next(); let r = g.pick([0xE0607A,0x5FA8C8,0xE89A4A,0x8E78C8]); let y = g.f(0,6); prop(p, yaw: y, scale: 1.25) { $0.cottage(0xFFF1DC, r, lit: false, &q) }; if !taken(p) { homely(p, y, 1.25); steppingStones(p, &g) } }
            distantVillages()
            place(5, clear: 19, within: 220, flat: 0.9) { p, g in let y = g.f(0,6); if taken(p) { return }; prop(p, yaw: y, scale: 1.7) { $0.windmill() }; var b = Mesh(); b.at(.zero, scale: 1.7) { $0.windmillBlades() }; spinner(b, at: p + V3(sin(y)*3.9, 15.6, cos(y)*3.9), yaw: y, speed: 0.5) }
            for k in 0..<8 { let a = Float(k)*0.785 + 0.3, r = rng.f(110,260), c = [(0xFF6F9C,0xFFF8EE),(0xFFC36B,0xE8556A),(0x5FB8E8,0xFFF8EE),(0xB98CFF,0xFFD25E)][k % 4]; drifter(V3(cos(a)*r, rng.f(48,85), sin(a)*r), 1.9) { $0.balloon(c.0, c.1) } }
        case 1:
            place(190, clear: 8.5, within: 215, minUp: 0.9) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.95,1.6)) { $0.palm(&q) } }
            place(62, clear: 10, near: 28, minUp: 1.5) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.5)) { $0.palm(&q) } }
            place(70, clear: 13, within: 150, minUp: 5) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.9,1.4)) { $0.roundTree(0x43A070, 0xA9DE94, &q) } }
            place(90, clear: 10, near: 34, minUp: 2.5) { p, g in var q = g; _ = g.next(); let hi = g.pick([0x9CDB8A,0xFFA9BC]); prop(p, scale: g.f(0.7,1.2)) { $0.bush(hi == 0x9CDB8A ? 0x3A9466 : 0xE0708E, hi, berry: hi == 0x9CDB8A ? 0xFF5F7A : nil, &q) } }
            place(170, clear: 11, near: 38, minUp: 3) { p, g in var q = g; _ = g.next(); prop(p) { $0.flowers([0xFF94A4,0xFFD0B8,0xFFF6EA,0xFFB4DC], &q) } }
            place(46, clear: 11, within: 225, minUp: 0.5, flat: 0.6) { p, g in if p.y < 4.5 { let c = g.pick([0xFF8F9C,0x62D4CE,0xFFB59C]); prop(p, yaw: g.f(0,6), scale: 1.15) { $0.parasol(c) } } }
            place(60, clear: 10, within: 240, minUp: 0.1) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.9)) { $0.rock(0xC8ABA8, &q) } }
            place(12, clear: 16, within: 170, flat: 0.7) { p, g in var q = g; _ = g.next(); let r = g.pick([0x37A8B0,0xF0806A,0xE8A84A]); let y = g.f(0,6); prop(p, yaw: y, scale: 1.2) { $0.cottage(0xFFF6EA, r, lit: true, &q) }; if !taken(p) { homely(p, y, 1.2) } }
            var l = V3(178, 0, -48); if theme.code != nil { while track.terrain(l.x, l.z).distance < track.half + 16 { l *= 1.05 } } // on a made track, out of the way
            prop(V3(l.x, max(height(l), 0.5), l.z), scale: 1.7) { $0.lighthouse() }
            floating(26) { p, g in let c = g.pick([0xFF7F6A,0x37C8C3,0xFFC36B,0xB98CFF]); prop(p, yaw: g.f(0,6), scale: g.f(1,1.8)) { $0.sailboat(c) } }
            distantVillages()
        case 2:
            func grove(_ p: V3) -> (Int, Int) { let k = noise(p.x*0.013 + 21, p.z*0.013 + 4); return k < 0.3 ? (0x2F8478,0x7FD4B4) : k < 0.5 ? (0x8058C4,0xDCC2FF) : k < 0.72 ? (0xD0609C,0xFFCCE6) : (0xB858A8,0xFFBDE6) }
            place(270, clear: 10) { p, g in var q = g; _ = g.next(); let w = grove(p); prop(p, yaw: g.f(0,6), scale: g.f(0.9,1.8)) { $0.glow = 0.1; $0.roundTree(w.0, w.1, &q, bark: 0x5A3F58, lush: lush(p)) } }
            place(120, clear: 12, near: 46) { p, g in var q = g; _ = g.next(); let w = grove(p); prop(p, yaw: g.f(0,6), scale: g.f(1,1.7)) { $0.glow = 0.1; $0.roundTree(w.0, w.1, &q, bark: 0x5A3F58, lush: lush(p)) } }
            place(90, clear: 10, near: 32) { p, g in var q = g; _ = g.next(); prop(p, scale: g.f(0.7,1.1)) { $0.bush(0x2A7064, 0x5FB08A, berry: 0xFFB0DC, &q) } }
            place(230, clear: 11, near: 38) { p, g in var q = g; _ = g.next(); prop(p) { $0.flowers([0x9BE8FF,0xFFB0F0,0xC9A0FF], &q, glowing: 1.0) } }
            place(34, clear: 11, near: 32) { p, g in let c = g.pick([0x6FD8E8,0xC78CFF]); prop(p, scale: g.f(0.5,1.1)) { $0.glow = 1.0; $0.toadstool(c); $0.glow = 0 } }
            place(9, clear: 19, within: 215, flat: 0.8) { p, g in let c = g.pick([0x4B3F8C,0x8C3F6E,0x2F6E7A]), n = Int(g.f(2,4.9)); prop(p, yaw: g.f(0,6), scale: 1.2) { $0.pagoda(c, tiers: n) } }
            place(10, clear: 15, within: 190, flat: 0.8) { p, g in var q = g; _ = g.next(); let y = g.f(0,6); prop(p, yaw: y, scale: 1.15) { $0.cottage(0xD8CCE8, 0x5A4A9C, lit: true, &q) }; if !taken(p) { homely(p, y, 1.15) } }
            for f: Float in [0.17, 0.205, 0.24, 0.72, 0.755, 0.79] where !track.isBridge(track.length*f) { prop(track.position(track.length*f), yaw: track.heading(track.length*f), scale: (track.half + 2.2)/5) { $0.gate(0xE2506A) } }
            place(40, clear: 9, within: 240, minUp: 0.2) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.7,1.6)) { $0.rock(0x77709C, &q) } }
            floating(46) { p, g in let c = g.pick([0xFF9A5C,0xFFC36B,0xFF7FB0]); prop(p) { m in m.sway = -0.12; m.box(V3(0,0.1,0), V3(1,0.14,1), lin(0x6B3B4E), round: 0.04); m.glow = 5; m.spin([(0.34,0.15),(0.42,0.5),(0.3,0.95)], lin(c), seg: 8); m.glow = 0; m.sway = 0 } }
            for _ in 0..<34 { let a = rng.f(0,6.28), r = rng.f(60,260), c = rng.pick([0xFF9A86,0xFFA494,0xFF8FA8]); drifter(V3(cos(a)*r, rng.f(22,70), sin(a)*r), 1.5) { m in m.glow = 4; m.spin([(0.5,0),(0.75,0.6),(0.7,1.4),(0.3,1.8)], lin(c), top: lin(0xFFC4A8), seg: 10, smoothRings: true); m.glow = 0 } }
            distantVillages()
        case 3:
            let woods = [(0x2F7F86,0x7CC4BC),(0x3F7FA0,0x9CCBE6),(0x4C8F8A,0xA6DCCB)]; func grove(_ p: V3) -> (Int, Int) { woods[min(2, Int(noise(p.x*0.012 + 5, p.z*0.012 + 3)*3))] }
            place(360, clear: 11, flat: 2.2) { p, g in let w = grove(p); var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.9,2)) { $0.pine(w.0, w.1, snow: true, fine: lush(p) > 0, &q) } }
            place(140, clear: 12, near: 44, flat: 2.6) { p, g in let w = grove(p); var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(1,1.9)) { $0.pine(w.0, w.1, snow: true, fine: lush(p) > 0, &q) } }
            place(70, clear: 11, near: 40, flat: 2.4) { p, g in var q = g; _ = g.next(); prop(p, yaw: g.f(0,6), scale: g.f(0.6,1.9)) { $0.rock(0xA4B2DE, &q, snow: true) } }
            place(46, clear: 11, near: 42, flat: 2.4) { p, g in var q = g; _ = g.next(); let c = g.pick([(0x3FA8F0,0xC8F4FF),(0x7A7CF0,0xE4D8FF),(0x3CD0B8,0xD0FFF0)]); prop(p, yaw: g.f(0,6), scale: g.f(0.6,1.7)) { $0.crystal(c.0, c.1, &q) } }
            place(14, clear: 9, near: 14, flat: 1) { p, g in prop(p, yaw: g.f(0,6), scale: g.f(0.8,1.1)) { $0.snowman() } }
            distantVillages()
            place(17, clear: 17, within: 230, flat: 1) { p, g in var q = g; _ = g.next(); let r = g.pick([0x9A4A50,0x3F6E9C,0x6E5AA0]); let y = g.f(0,6); prop(p, yaw: y, scale: 1.3) { $0.cottage(0xB98560, r, lit: true, snow: true, &q) }; if !taken(p) { homely(p, y, 1.3) } }
        default:
            for k in 0..<44 { let s = track.length*Float(k)/44, side: Float = k % 2 == 0 ? 1 : -1; var p = track.position(s, lateral: side*rng.f(28,85)); p.y += rng.f(-26,16); let d = track.terrain(p.x, p.z).distance; if d < 34 { continue }
                var g = rng; _ = rng.next(); let r = rng.f(5, min(13, d - 25)); prop(p, yaw: rng.f(0,6)) { $0.island(&g, r: r, home: k % 5 == 0) } }
            var away = Mesh(), q = SeededRNG(404); for k in 0..<26 { let a = Float(k)/26*6.2832 + q.f(-0.1,0.1), d = q.f(290,620), r = q.f(14,34), yaw = q.f(0,6); away.at(V3(cos(a)*d, q.f(-40,70), sin(a)*d), yaw: yaw) { $0.island(&q, r: r, home: k % 2 == 0) } } // little worlds in the distance
            add(away, leafMat, shadow: false)
            let sys: [(V3, Float, Int, Int, Bool)] = [(V3(330,120,-260),62,0xFF9BC8,0xFFE3B8,true),(V3(-420,70,-120),40,0x6FD8F0,0xB98CFF,false),(V3(-190,170,380),34,0xFFC36B,0xFF7F8A,true),(V3(150,40,470),46,0x8CF0C0,0x4A9CE8,false),(V3(0,210,-560),80,0x9A78F0,0xFFB4E4,true)]
            for (p, r, a, b, ring) in sys { var m = Mesh(); m.at(.zero, pitch: 0.35, roll: 0.3) { $0.planet(a, b, r: r, rings: ring) }; add(m, leafMat, shadow: false).simdPosition = p }
            for _ in 0..<54 { var p = track.position(rng.f(0,track.length), lateral: (rng.f(0,1) < 0.5 ? -1 : 1)*rng.f(22,70)); p.y += rng.f(-8,24); if track.terrain(p.x,p.z).distance < 14 { continue }; let c = rng.pick([0xE8DCFF,0xFFB4EA,0xA8ECFF]); prop(p, yaw: rng.f(0,6), scale: rng.f(0.6,1.5)) { m in m.sway = -0.6; m.glow = 1.6; m.star(lin(c)); m.glow = 0; m.sway = 0 } }
            var sea = Mesh(); for q in [V2(-1,-1),V2(1,-1),V2(1,1),V2(-1,1)] { sea.vertex(V3(q.x*1700,-62,q.y*1700), V3(0,1,0), V3(1,1,1)) }; sea.i = [0,2,1,0,3,2]; let mat = keep(shaders.cloudSea()); mat.isDoubleSided = true; add(sea, mat, shadow: false)
        }
        if theme.grass > 0 { buildGrass() }
    }
    /// A winding path of flat stones from a front door to the fence by the road.
    private func steppingStones(_ p: V3, _ g: inout SeededRNG) {
        let s = nearest(p), c = track.position(s), side: Float = simd_dot(p - c, Track.right(track.tangent(s))) > 0 ? 1 : -1, end = track.position(s, lateral: side*(track.half + 8)), d = V3(end.x - p.x, 0, end.z - p.z), L = simd_length(d); if L < 8 || L > 70 || track.isBridge(s) { return }
        let f = d/L, w = V3(-f.z, 0, f.x), bend = g.f(-4,4); var t: Float = 5.5
        while t < L { let k = t/L; var q = p + f*t + w*(sin(k * .pi)*bend + g.f(-0.25,0.25)); q.y = height(q); if theme.water == nil || q.y > theme.water! + 0.6 { let c = lin(g.pick([0xE9DDCB,0xDCCFC4,0xF2E8D8])); prop(q, yaw: g.f(0,6), scale: g.f(0.85,1.15)) { $0.ball(V3(0,0.02,0), V3(0.85,0.13,0.62), c*0.8, top: c, seg: 9) } }; t += 1.75 }
    }
    /// Small things to spot on the far hills: copses, villages and landmarks. One mesh, no shadows.
    private func distantVillages() {
        var m = Mesh(), g = SeededRNG(77); func spot(_ a: Float, _ r: Float) -> V3 { let x = cos(a)*r, z = sin(a)*r; return V3(x, height(V3(x,0,z)) - 0.4, z) }
        func copses(_ n: Int, _ range: ClosedRange<Float>, _ f: (inout Mesh, inout SeededRNG, (Int, Int)) -> Void, _ colors: [(Int, Int)]) {
            for _ in 0..<n { let a = g.f(0,6.2832), r = g.f(range.lowerBound, range.upperBound), c = g.pick(colors); for _ in 0..<Int(g.f(3,8)) { let p = spot(a + g.f(-14,14)/r, r + g.f(-14,14)); if let w = theme.water, p.y < w + 2 || (theme.id == 1 && p.y > 30) { continue }; let yaw = g.f(0,6), size = g.f(1.1,1.9); m.at(p, yaw: yaw, scale: size) { f(&$0, &g, c) } } }
        }
        func hamlets(_ n: Int, _ range: ClosedRange<Float>, wall: Int, roofs: [Int], lit: Bool, snow: Bool = false) {
            for k in 0..<n { let a = Float(k)/Float(n)*6.2832 + 0.35, r = g.f(range.lowerBound, range.upperBound); for _ in 0..<5 { let p = spot(a + g.f(-24,24)/r, r + g.f(-18,18)), roof = g.pick(roofs); var q = g; _ = g.next(); if let w = theme.water, p.y < w + 2 || (theme.id == 1 && p.y > 22) { continue }; m.at(p, yaw: g.f(0,6), scale: g.f(1.5,2)) { $0.cottage(wall, roof, lit: lit, snow: snow, &q) } } }
        }
        switch theme.id {
        case 0:
            copses(70, 345...760, { $0.farTree($2.0, $2.1, &$1) }, [(0x4C9A4E,0xA9D95C),(0x57A552,0xC3E36E),(0xE58FB0,0xFFD0E0),(0x4F9F6C,0x9ADB8C)])
            hamlets(7, 350...470, wall: 0xFFF4E2, roofs: [0xF08098,0x7CB8DC,0xF2AE68,0xA993DC], lit: false)
            for k in 0..<5 { let a = Float(k)*1.2566 + 0.9, p = spot(a, g.f(560,690)), yaw = atan2(-p.x, -p.z); m.at(p, yaw: yaw, scale: 2.6) { $0.windmill() }; m.at(p + V3(sin(yaw)*6, 23.9, cos(yaw)*6), yaw: yaw, roll: 0.4, scale: 2.6) { $0.windmillBlades() } }
        case 1:
            copses(900, 420...1010, { $0.farPalm(&$1); _ = $2 }, [(0,0)])
            hamlets(60, 430...700, wall: 0xFFF6EA, roofs: [0x5FC0C4,0xFF9A88,0xF4B890], lit: true)
        case 2:
            copses(90, 345...800, { $0.glow = 0.1; $0.farTree($2.0, $2.1, bark: 0x5A3F58, &$1); $0.glow = 0 }, [(0x2F8478,0x7FD4B4),(0xD0609C,0xFFCCE6),(0x8058C4,0xDCC2FF),(0xD0609C,0xFFCCE6)])
            hamlets(9, 350...500, wall: 0xDCD2EE, roofs: [0x6A5AB0,0x8C5A9C,0x4F6FB0], lit: true)
            for k in 0..<6 { let a = Float(k)*1.047 + 0.5, p = spot(a, g.f(400,700)); m.at(p, yaw: g.f(0,6), scale: g.f(1.6,2.3)) { $0.pagoda([0x5A4FA8,0x9C4F82,0x3F7E92][k % 3], tiers: 3 + k % 2) } }
        default:
            copses(95, 345...800, { $0.farPine($2.0, $2.1, &$1) }, [(0x3F8F98,0xA8DCD8),(0x5A93B8,0xBFDDF2),(0x5FA59C,0xBCE6D8)])
            hamlets(8, 350...480, wall: 0xC99470, roofs: [0xC8607A,0x5F8FC8,0x8E78C8], lit: true, snow: true)
        }
        add(m, leafMat, shadow: false)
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
    /// Three layers: great heaps behind the mountains, clouds over the hills, and small puffs overhead.
    private func buildClouds() {
        let t = theme, mat = keep(shaders.cloud()); var g = SeededRNG(UInt64(t.id*53 + 5))
        for k in 0..<t.cloudCount {
            let layer = k*5/t.cloudCount < 2 ? 0 : k*5/t.cloudCount < 4 ? 1 : 2, tile = layer == 2 ? g.pick(Array(CloudArt.puffs)) : t.cloudWide > 1.2 && g.f(0,1) < 0.6 ? g.pick(Array(CloudArt.banks)) : g.pick(Array(CloudArt.heaps))
            let width = [g.f(420,760), g.f(170,330), g.f(60,120)][layer], r = [g.f(1550,1800), g.f(720,1150), g.f(380,640)][layer], y = [g.f(210,400), g.f(190,330), g.f(150,240)][layer]
            let x = width/2*t.cloudWide, h = width/2*Float(CloudArt.h)/Float(CloudArt.w), u = Float(tile % CloudArt.columns), v = Float(tile/CloudArt.columns), C = Float(CloudArt.columns), R = Float(CloudArt.rows); var m = Mesh()
            for (a, b) in [(0,0),(1,0),(1,1),(0,1)] as [(Float, Float)] { m.vertex(V3((a*2-1)*x, (b*2-1)*h, 0), V3(0,0,1), V3(1,1,1)); m.t[m.t.count-1] = V2((u + 0.004 + a*0.992)/C, (v + 0.996 - b*0.992)/R) }
            m.i = [0,1,2,0,2,3]; let n = add(m, mat, shadow: false); n.renderingOrder = -5 + (layer == 0 ? -2 : layer == 1 ? -1 : 0)
            let spread = [2,2,1][layer]*t.cloudCount/5; clouds.append((n, (Float(k) + g.f(-0.4,0.4))/Float(max(1, spread))*2 * .pi, r, y + (t.hasGround ? 0 : g.f(-260,-60)), [0.0007, 0.0016, 0.003][layer]))
        }
    }
    private func buildFlock() {
        guard theme.id != 4 else { return }
        for _ in 0..<14 { let b = SCNNode(); for s: Float in [-1,1] { var m = Mesh(); let c = lin(theme.night ? 0xB9B0E8 : 0xFFFFFF); m.leaf(.zero, V3(s*1.2,0.12,-0.25), V3(s*2.1,0,0.35), V3(0,0,0.7), c, normal: V3(0,1,0)); b.addChildNode(SCNNode(geometry: m.geometry([leafMat]))) }; b.castsShadow = false; root.addChildNode(b); birds.append(b) }
    }
}

extension Mesh {
    /// A flat emblem facing +z, standing just proud of the surface behind it.
    mutating func badge(_ shapes: [CGPath], _ size: Float, _ c: V3) {
        for s in shapes { let q = Motif.points(s).map { V3(Float($0.x)*size, -Float($0.y)*size, 0.1) }, mid = q.reduce(V3.zero, +)/Float(q.count); for i in q.indices { let a = q[i], b = q[(i+1) % q.count]; if simd_distance(a, b) > 0.0001 { tri(mid, a, b, c, normal: V3(0,0,1)) } } }
    }
    mutating func star(_ c: V3) { for z: Float in [-0.35,0.35] { for k in 0..<10 { func q(_ k: Int) -> V3 { let a = Float(k)*0.6283 + .pi/2, r: Float = k % 2 == 0 ? 1.1 : 0.55; return V3(cos(a)*r, sin(a)*r, 0) }; let a = z > 0 ? q(k) : q(k+1), b = z > 0 ? q(k+1) : q(k); tri(V3(0,0,z), a, b, c) } } }
}
