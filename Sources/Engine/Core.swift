import SceneKit

typealias V2 = SIMD2<Float>
typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>

struct SeededRNG: RandomNumberGenerator {
    var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func f(_ a: Float, _ b: Float) -> Float { .random(in: a...b, using: &self) }
    mutating func pick<T>(_ a: [T]) -> T { a[Int.random(in: 0..<a.count, using: &self)] }
}

func wrapAngle(_ a: Float) -> Float { atan2(sin(a), cos(a)) }
func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
/// Frame-rate independent easing factor.
func ease(_ rate: Float, _ dt: Float) -> Float { 1 - exp(-rate * dt) }

func rgb(_ h: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((h >> 16) & 255)/255, green: CGFloat((h >> 8) & 255)/255, blue: CGFloat(h & 255)/255, alpha: a)
}
/// sRGB hex to linear light, which is what vertex colours and shaders work in.
func lin(_ h: Int) -> V3 {
    func f(_ v: Int) -> Float { let c = Float(v & 255) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return V3(f(h >> 16), f(h >> 8), f(h))
}

// MARK: Noise

private func hash(_ x: Int32, _ y: Int32) -> Float {
    var h = UInt32(bitPattern: x) &* 374761393 &+ UInt32(bitPattern: y) &* 668265263
    h = (h ^ (h >> 13)) &* 1274126177; h ^= h >> 16
    return Float(h & 0xFFFFFF) / Float(0xFFFFFF)
}
func noise(_ x: Float, _ y: Float) -> Float {
    let ix = floor(x), iy = floor(y), fx = x - ix, fy = y - iy
    let u = fx*fx*(3-2*fx), v = fy*fy*(3-2*fy), a = Int32(ix), b = Int32(iy)
    return mix(mix(hash(a, b), hash(a+1, b), u), mix(hash(a, b+1), hash(a+1, b+1), u), v)
}
/// Layered noise in -1...1.
func fbm(_ x: Float, _ y: Float, _ oct: Int = 4) -> Float {
    var s: Float = 0, a: Float = 0.5, px = x, py = y
    for _ in 0..<oct { s += a * (noise(px, py) * 2 - 1); (px, py) = (px*1.6 + py*1.2 + 7.3, py*1.6 - px*1.2 + 3.1); a *= 0.5 }
    return s
}

// MARK: Mesh

/// Collects shapes into one vertex-coloured mesh, so a whole forest is a single draw call.
/// `sway` drives the vertex shader: 0...2 wind, >= 10 hopping (phase = sway - 10), < 0 bobbing.
struct Mesh {
    var p: [V3] = [], n: [V3] = [], c: [V4] = [], t: [V2] = [], i: [UInt32] = []
    var m = matrix_identity_float4x4
    var sway: Float = 0, glow: Float = 0
    /// Triangles too small to be worth a shadow. Drawn with the rest, skipped in the shadow passes.
    var fine: [UInt32] = []

    mutating func vertex(_ pos: V3, _ nor: V3, _ col: V3, sway w: Float? = nil) {
        let q = m * V4(pos, 1), r = m * V4(nor, 0)
        p.append(V3(q.x, q.y, q.z)); n.append(simd_normalize(V3(r.x, r.y, r.z)))
        c.append(V4(col, 1)); t.append(V2(w ?? sway, glow))
    }
    mutating func at(_ pos: V3, yaw: Float = 0, pitch: Float = 0, roll: Float = 0, scale: Float = 1, _ f: (inout Mesh) -> Void) {
        let old = m
        let q = simd_quatf(angle: yaw, axis: V3(0,1,0)) * simd_quatf(angle: pitch, axis: V3(1,0,0)) * simd_quatf(angle: roll, axis: V3(0,0,1))
        var r = simd_float4x4(q); r.columns.0 *= scale; r.columns.1 *= scale; r.columns.2 *= scale; r.columns.3 = V4(pos, 1)
        m = old * r; f(&self); m = old
    }
    private mutating func gridIndices(_ base: Int, _ rows: Int, _ cols: Int) {
        for a in 0..<rows { for b in 0..<cols {
            let x = UInt32(base + a*(cols+1) + b), y = x + UInt32(cols + 1)
            i += [x, y, x+1, x+1, y, y+1]
        } }
    }
    /// Ellipsoid, shaded from `color` at the bottom to `top`. `bump` makes it lumpy.
    mutating func ball(_ o: V3, _ r: V3, _ color: V3, top: V3? = nil, bump: Float = 0, seg: Int = 10) {
        let base = p.count, rows = max(4, seg * 2 / 3)
        for a in 0...rows { for b in 0...seg {
            let th = Float(a) / Float(rows) * .pi, ph = Float(b % seg) / Float(seg) * 2 * .pi
            let d = V3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph))
            let k = bump == 0 ? 1 : 1 + bump * (noise(d.x*2.2 + o.x*3 + d.y*1.3 + 9, d.z*2.2 + o.z*3 + d.y + 5) * 2 - 1)
            vertex(o + d * r * k, d / r, mix(color, top ?? color, smooth(-0.7, 0.9, d.y)))
        } }
        gridIndices(base, rows, seg)
    }
    mutating func ball(_ o: V3, _ r: Float, _ color: V3, top: V3? = nil, bump: Float = 0, seg: Int = 10) { ball(o, V3(repeating: r), color, top: top, bump: bump, seg: seg) }

    /// Spins a (radius, height) profile, listed bottom to top, round the Y axis. Edges between rings stay crisp.
    mutating func spin(_ prof: [(Float, Float)], _ color: V3, top: V3? = nil, seg: Int = 12, at o: V3 = .zero, smoothRings: Bool = false) {
        let lo = prof.first!.1, hi = prof.last!.1
        for k in 0..<(prof.count - 1) {
            let (r0, y0) = prof[k], (r1, y1) = prof[k+1], base = p.count
            for (r, y, j) in [(r1, y1, k+1), (r0, y0, k)] { for b in 0...seg {
                let a = Float(b) / Float(seg) * 2 * .pi, s = sin(a), c = cos(a)
                var dr = r1 - r0, dy = y1 - y0
                if smoothRings { let u = prof[max(0, j-1)], v = prof[min(prof.count-1, j+1)]; dr = v.0 - u.0; dy = v.1 - u.1 }
                var nn = V3(s*dy, -dr, c*dy); if simd_length_squared(nn) < 1e-8 { nn = V3(0,1,0) }
                vertex(o + V3(s*r, y, c*r), nn, mix(color, top ?? color, hi == lo ? 0 : (y - lo) / (hi - lo)))
            } }
            gridIndices(base, 1, seg)
        }
    }
    mutating func tube(_ r: Float, _ h: Float, _ color: V3, at o: V3 = .zero, seg: Int = 10, top: V3? = nil) { spin([(0,0),(r,0),(r,h),(0,h)], color, top: top, seg: seg, at: o) }

    /// Box with softly rounded edges, centred on `o`.
    mutating func box(_ o: V3, _ size: V3, _ color: V3, round r: Float = 0.08, top: V3? = nil) {
        let h = size / 2, rr = min(r, min(h.x, min(h.y, h.z)))
        func line(_ e: Float) -> [Float] { [-e, -e + rr*0.35, -e + rr, e - rr, e - rr*0.35, e] }
        for axis in 0..<3 { for sgn: Float in [-1, 1] {
            let u = (axis + 1) % 3, v = (axis + 2) % 3, base = p.count
            for a in line(h[u]) { for b in line(h[v]) {
                var q = V3.zero; q[axis] = h[axis] * sgn; q[u] = sgn > 0 ? a : -a; q[v] = b
                let inner = simd_clamp(q, -(h - rr), h - rr); var d = q - inner
                if simd_length_squared(d) < 1e-9 { d = .zero; d[axis] = sgn }
                d = simd_normalize(d)
                vertex(o + inner + d * rr, d, mix(color, top ?? color, (inner.y + h.y) / size.y))
            } }
            for a in 0..<5 { for b in 0..<5 { let x = UInt32(base + a*6 + b), y = x + 6; i += [x, y, x+1, x+1, y, y+1] } }
        } }
    }
    /// A tube swept through points, with a radius at each.
    mutating func rope(_ pts: [V3], _ radii: [Float], _ color: V3, top: V3? = nil, seg: Int = 7) {
        let base = p.count, along = simd_normalize(pts.last! - pts[0]), ref: V3 = abs(along.y) > 0.6 ? V3(0.1,0.05,1) : V3(0,1,0) // one reference, so the tube never twists
        for k in pts.indices {
            let d = simd_normalize(pts[min(k+1, pts.count-1)] - pts[max(0, k-1)])
            let x = simd_normalize(simd_cross(ref, d)), y = simd_cross(d, x)
            for b in 0...seg { let a = Float(b) / Float(seg) * 2 * .pi, q = x*cos(a) + y*sin(a)
                vertex(pts[k] + q * radii[min(k, radii.count-1)], q, mix(color, top ?? color, Float(k) / Float(pts.count - 1))) }
        }
        for a in 0..<(pts.count-1) { for b in 0..<seg { let x = UInt32(base + a*(seg+1) + b), y = x + UInt32(seg+1); i += [x, x+1, y, x+1, y+1, y] } }
    }
    mutating func tri(_ a: V3, _ b: V3, _ c3: V3, _ col: V3, normal: V3? = nil, sways: (Float, Float, Float)? = nil, tip: V3? = nil) {
        let nn = normal ?? simd_normalize(simd_cross(b - a, c3 - a)), b0 = UInt32(p.count)
        vertex(a, nn, col, sway: sways?.0); vertex(b, nn, col, sway: sways?.1); vertex(c3, nn, tip ?? col, sway: sways?.2)
        i += [b0, b0+1, b0+2, b0, b0+2, b0+1]
    }
    /// Two-sided panel for flags, petals and fronds.
    mutating func leaf(_ a: V3, _ b: V3, _ c3: V3, _ d: V3, _ col: V3, normal: V3, tip: V3? = nil) {
        let b0 = UInt32(p.count)
        vertex(a, normal, col); vertex(b, normal, col); vertex(c3, normal, tip ?? col); vertex(d, normal, tip ?? col)
        i += [b0, b0+1, b0+2, b0, b0+2, b0+3, b0, b0+2, b0+1, b0, b0+3, b0+2]
    }
    /// A soft cloud of leaves: shading normals point out from the centre, so it reads as one fluffy mass.
    mutating func foliage(_ o: V3, _ r: V3, _ low: V3, _ high: V3, count: Int, size: Float, _ g: inout SeededRNG) {
        ball(o, r * 0.9, low * 0.85, top: mix(low, high, 0.7), bump: 0.12, seg: 12)
        func tone(_ d: V3) -> V3 { mix(low, high, clamp(smooth(-0.9, 0.95, d.y) + g.f(-0.1, 0.1), 0, 1)) }
        let puffs = clamp(count / 11, 9, 26)
        for k in 0..<puffs { // each puff keeps some of the crown's own roundness, so the shading stays soft
            let y = 1 - 1.75 * (Float(k) + 0.5) / Float(puffs), a = Float(k) * 2.39996 + g.f(-0.3, 0.3), q = sqrt(max(0, 1 - y*y)), d = V3(cos(a)*q, y, sin(a)*q)
            let c = o + d * r * 0.74, w = r * g.f(0.36, 0.5), col = tone(d), b0 = p.count, rows = 5, seg = 8
            for u in 0...rows { for v in 0...seg { let th = Float(u)/Float(rows) * .pi, ph = Float(v % seg)/Float(seg)*2 * .pi, e = V3(sin(th)*sin(ph), cos(th), sin(th)*cos(ph)); vertex(c + e*w, simd_normalize(e + d*0.9), mix(col*0.82, col*1.06, smooth(-0.8, 0.9, e.y))) } }
            gridIndices(b0, rows, seg)
        }
        for k in 0..<(count*3/5) { // small leaves, cupped round the crown
            let y = 1 - 2 * (Float(k) + 0.5) / Float(count*3/5), a = Float(k) * 2.39996 + g.f(-0.2, 0.2), q = sqrt(max(0, 1 - y*y))
            let d = V3(cos(a)*q, y, sin(a)*q), pos = o + d * r * g.f(0.98, 1.12), j = simd_normalize(d + V3(g.f(-0.5,0.5), g.f(-0.3,0.6), g.f(-0.5,0.5))), s = size * g.f(0.5, 0.85)
            let x = simd_normalize(simd_cross(j, V3(0.13, 1, 0.21))) * s * 0.52, z = simd_normalize(simd_cross(x, j)) * s, col = tone(d), nn = simd_normalize(d + V3(0, 0.25, 0)), b0 = UInt32(p.count)
            for e in [z*1.1, z*0.35 + x, x*0.8 - z*0.55, -z, -x*0.8 - z*0.55, z*0.35 - x] { vertex(pos + e, nn, col) }
            for (u, v) in [(1,2),(2,3),(3,4),(4,5)] as [(UInt32, UInt32)] { fine += [b0, b0+u, b0+v, b0, b0+v, b0+u] }
        }
    }
    /// Round pieces melted into one seamless shape (see `Blend`), coloured by `color` at each point.
    mutating func blob(_ pieces: [Blend.Piece], k: Float = 0.1, _ color: (V3) -> V3) {
        let s = Blend.surface(pieces, k: k), base = UInt32(p.count)
        for (q, nn) in zip(s.p, s.n) { vertex(q, nn, color(q)) }
        i += s.i.map { $0 + base }
    }
    /// Moves the fine triangles into a mesh of their own.
    mutating func takeFine() -> Mesh? {
        if fine.isEmpty { return nil }
        var o = Mesh(), map: [UInt32: UInt32] = [:]; for v in fine { if let k = map[v] { o.i.append(k) } else { let k = UInt32(o.p.count), j = Int(v); map[v] = k; o.p.append(p[j]); o.n.append(n[j]); o.c.append(c[j]); o.t.append(t[j]); o.i.append(k) } }; fine = []
        var keep = Mesh(), back: [UInt32: UInt32] = [:]; for v in i { if let k = back[v] { keep.i.append(k) } else { let k = UInt32(keep.p.count), j = Int(v); back[v] = k; keep.p.append(p[j]); keep.n.append(n[j]); keep.c.append(c[j]); keep.t.append(t[j]); keep.i.append(k) } }
        p = keep.p; n = keep.n; c = keep.c; t = keep.t; i = keep.i; return o
    }

    func geometry(_ mats: [SCNMaterial]) -> SCNGeometry {
        func src<T>(_ a: [T], _ s: SCNGeometrySource.Semantic, _ k: Int) -> SCNGeometrySource {
            SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: s, vectorCount: a.count, usesFloatComponents: true,
                              componentsPerVector: k, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<T>.stride)
        }
        let e = SCNGeometryElement(data: i.withUnsafeBytes { Data($0) }, primitiveType: .triangles, primitiveCount: i.count / 3, bytesPerIndex: 4)
        let g = SCNGeometry(sources: [src(p, .vertex, 3), src(n, .normal, 3), src(c, .color, 4), src(t, .texcoord, 2)], elements: [e])
        g.materials = mats
        return g
    }
}

func drawImage(_ w: Int, _ h: Int, _ f: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    f(c); return c.makeImage()!
}
func starPath(_ c: CGPoint, _ r: CGFloat) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<10 {
        let a = CGFloat(i) * .pi / 5 + .pi / 2, q = i % 2 == 0 ? r : r * 0.52
        let pt = CGPoint(x: c.x + cos(a) * q, y: c.y + sin(a) * q)
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    p.closeSubpath(); return p
}
