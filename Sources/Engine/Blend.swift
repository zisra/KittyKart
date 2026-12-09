import SceneKit

/// Melts touching round pieces of the same colour into one seamless, softly joined shape, the way a plush toy is sewn
/// from one piece of cloth rather than glued from balls. Each piece becomes a distance field, the fields are joined with a
/// smooth minimum, and the surface is meshed with surface nets. Shapes are cached, so each one is only worked out once.
enum Blend {
    enum Shape { case ellipsoid(V3), capsule(Float, Float), cone(Float, Float, Float), torus(Float, Float), box(V3, Float) }
    struct Piece {
        let shape: Shape, toLocal: simd_float4x4, scale: V3, center: V3, reach: Float
        /// Distance in the parent's space, close enough for meshing. Shapes are measured where they were drawn, then scaled.
        func distance(_ p: V3) -> Float {
            let w = toLocal*V4(p, 1), l = V3(w.x, w.y, w.z), s = min(scale.x, min(scale.y, scale.z))
            switch shape {
            case .ellipsoid(let r): let q = l*scale, rr = r*scale, k0 = simd_length(q/rr), k1 = simd_length(q/(rr*rr)); return k1 < 1e-6 ? -min(rr.x, min(rr.y, rr.z)) : k0*(k0 - 1)/k1
            case .capsule(let r, let h): var q = l; q.y -= clamp(q.y, -max(0, h/2 - r), max(0, h/2 - r)); return (simd_length(q) - r)*s
            case .cone(let top, let bottom, let h): // rounded, so the tip is soft
                let b = (bottom - top)/h, a = sqrt(max(0, 1 - b*b)), q = V2(simd_length(V2(l.x, l.z)), l.y + h/2), k = simd_dot(q, V2(-b, a))
                let d: Float = k < 0 ? simd_length(q) - bottom : k > a*h ? simd_length(q - V2(0, h)) - top : simd_dot(q, V2(a, b)) - bottom; return d*s
            case .torus(let R, let r): return (simd_length(V2(simd_length(V2(l.x, l.z)) - R, l.y)) - r)*s
            case .box(let half, let c): let q = abs(l) - (half - c); return (simd_length(simd_max(q, .zero)) + min(max(q.x, max(q.y, q.z)), 0) - c)*s
            }
        }
        /// Bows, petals and badges are flattened pieces. They keep their crisp shapes.
        var flatness: Float { min(scale.x, min(scale.y, scale.z))/max(scale.x, max(scale.y, scale.z)) }
        var thinnest: Float { switch shape { case .ellipsoid(let r): return min(r.x*scale.x, min(r.y*scale.y, r.z*scale.z)); case .capsule(let r, _): return r*min(scale.x, scale.z); case .cone(let t, let b, _): return max(t, b*0.4)*min(scale.x, scale.z); case .torus(_, let r): return r*min(scale.x, min(scale.y, scale.z)); case .box(let h, _): return min(h.x*scale.x, min(h.y*scale.y, h.z*scale.z)) } }
    }

    /// A piece placed directly: an ellipsoid or a soft cone, turned by `rot`.
    static func ellipsoid(_ c: V3, _ r: V3, rot: simd_quatf = simd_quatf(angle: 0, axis: V3(0,1,0))) -> Piece { let m = translated(simd_float4x4(rot), c); return Piece(shape: .ellipsoid(r), toLocal: m.inverse, scale: V3(1,1,1), center: c, reach: max(r.x, max(r.y, r.z))) }
    static func cone(_ base: V3, top: Float, bottom: Float, height h: Float, rot: simd_quatf) -> Piece { let c = base + rot.act(V3(0, h/2, 0)); return Piece(shape: .cone(top, bottom, h), toLocal: translated(simd_float4x4(rot), c).inverse, scale: V3(1,1,1), center: c, reach: h/2 + bottom) }
    private static func translated(_ m: simd_float4x4, _ c: V3) -> simd_float4x4 { var m = m; m.columns.3 = V4(c, 1); return m }
    /// A shape SceneKit can draw that has a distance field here, or nil.
    static func piece(_ n: SCNNode) -> Piece? {
        let shape: Shape, extent: V3
        switch n.geometry {
        case let g as SCNSphere: let r = Float(g.radius); shape = .ellipsoid(V3(repeating: r)); extent = V3(repeating: r)
        case let g as SCNCapsule: let r = Float(g.capRadius), h = Float(g.height); shape = .capsule(r, h); extent = V3(r, h/2, r)
        case let g as SCNCone: let t = Float(g.topRadius), b = Float(g.bottomRadius), h = Float(g.height); guard b >= t else { return nil }; shape = .cone(t, b, h); extent = V3(b, h/2 + t, b)
        case let g as SCNTorus: let R = Float(g.ringRadius), r = Float(g.pipeRadius); shape = .torus(R, r); extent = V3(R + r, r, R + r)
        case let g as SCNBox: let half = V3(Float(g.width), Float(g.height), Float(g.length))/2, c = Float(g.chamferRadius); guard c >= 0.06 else { return nil }; shape = .box(half, c); extent = half
        default: return nil
        }
        let t = n.simdTransform; return Piece(shape: shape, toLocal: t.inverse, scale: n.simdScale, center: V3(t.columns.3.x, t.columns.3.y, t.columns.3.z), reach: simd_length(extent*n.simdScale))
    }

    /// Points, normals and triangles, ready for `Mesh`.
    typealias Surface = (p: [V3], n: [V3], i: [UInt32])
    private static var cache: [String: Surface] = [:]; private static let lock = NSLock()

    /// Joins pieces whose edges come within `k`. Pieces must share a material: colour seams stay as they are.
    static func surface(_ ps: [Piece], k: Float) -> Surface {
        let key = ps.map { p in "\(p.shape)|\(p.toLocal.columns.0)\(p.toLocal.columns.1)\(p.toLocal.columns.2)\(p.toLocal.columns.3)\(p.scale)" }.joined(separator: ";") + "k\(k)"
        lock.lock(); if let s = cache[key] { lock.unlock(); return s }; lock.unlock()
        let ks = ps.map { clamp($0.thinnest*0.45, 0.02, k) } // small pieces join with a small, tidy seam
        func f(_ p: V3) -> Float { var d: Float = 1e9; for (q, kq) in zip(ps, ks) { let e = q.distance(p); let h = max(kq - abs(d - e), 0)/kq; d = min(d, e) - h*h*kq*0.25 }; return d }
        // A grid fine enough for the thinnest piece, but never huge
        var lo = V3(repeating: .infinity), hi = V3(repeating: -.infinity); for q in ps { lo = simd_min(lo, q.center - q.reach); hi = simd_max(hi, q.center + q.reach) }
        let thin = ps.map(\.thinnest).min() ?? 0.1; var c = clamp(thin*0.42, 0.018, 0.06); lo -= k + c*2; hi += k + c*2
        let size = hi - lo; c = max(c, max(size.x, max(size.y, size.z))/110)
        let nx = Int(ceil(size.x/c)) + 1, ny = Int(ceil(size.y/c)) + 1, nz = Int(ceil(size.z/c)) + 1
        func at(_ i: Int, _ j: Int, _ l: Int) -> V3 { lo + V3(Float(i), Float(j), Float(l))*c }
        var v = [Float](repeating: 0, count: nx*ny*nz); for l in 0..<nz { for j in 0..<ny { for i in 0..<nx { v[(l*ny + j)*nx + i] = f(at(i, j, l)) } } }
        func val(_ i: Int, _ j: Int, _ l: Int) -> Float { v[(l*ny + j)*nx + i] }
        // One point per cell the surface passes through, nudged onto the surface
        var cellVertex = [Int32](repeating: -1, count: nx*ny*nz), P: [V3] = [], N: [V3] = []
        let corners: [(Int, Int, Int)] = [(0,0,0),(1,0,0),(0,1,0),(1,1,0),(0,0,1),(1,0,1),(0,1,1),(1,1,1)], edges = [(0,1),(2,3),(4,5),(6,7),(0,2),(1,3),(4,6),(5,7),(0,4),(1,5),(2,6),(3,7)]
        func grad(_ p: V3) -> V3 { let e = c*0.5; return V3(f(p + V3(e,0,0)) - f(p - V3(e,0,0)), f(p + V3(0,e,0)) - f(p - V3(0,e,0)), f(p + V3(0,0,e)) - f(p - V3(0,0,e))) }
        for l in 0..<(nz-1) { for j in 0..<(ny-1) { for i in 0..<(nx-1) {
            var d = [Float](repeating: 0, count: 8), inside = 0; for (q, o) in corners.enumerated() { d[q] = val(i + o.0, j + o.1, l + o.2); if d[q] < 0 { inside += 1 } }
            guard inside > 0 && inside < 8 else { continue }
            var sum = V3.zero, cnt: Float = 0
            for (a, b) in edges where (d[a] < 0) != (d[b] < 0) { let pa = at(i + corners[a].0, j + corners[a].1, l + corners[a].2), pb = at(i + corners[b].0, j + corners[b].1, l + corners[b].2), t = d[a]/(d[a] - d[b]); sum += pa + (pb - pa)*t; cnt += 1 }
            var p = sum/cnt; for _ in 0..<2 { let g = grad(p), gg = simd_length_squared(g); if gg > 1e-12 { p -= g*(f(p)*c/gg) } }
            cellVertex[(l*ny + j)*nx + i] = Int32(P.count); P.append(p); let g = grad(p); N.append(simd_length_squared(g) > 1e-12 ? simd_normalize(g) : V3(0,1,0))
        } } }
        // Two triangles for every grid edge the surface crosses, turned to face out
        var I: [UInt32] = []
        func cell(_ i: Int, _ j: Int, _ l: Int) -> Int32 { cellVertex[(l*ny + j)*nx + i] }
        func quad(_ a: Int32, _ b: Int32, _ cc: Int32, _ d: Int32) {
            guard a >= 0, b >= 0, cc >= 0, d >= 0 else { return }
            var t = [UInt32(a), UInt32(b), UInt32(cc), UInt32(a), UInt32(cc), UInt32(d)]
            let fn = simd_cross(P[Int(b)] - P[Int(a)], P[Int(cc)] - P[Int(a)]); if simd_dot(fn, N[Int(a)] + N[Int(b)] + N[Int(cc)] + N[Int(d)]) < 0 { t = [t[0], t[2], t[1], t[3], t[5], t[4]] }
            I += t
        }
        for l in 1..<(nz-1) { for j in 1..<(ny-1) { for i in 1..<(nx-1) {
            let s = val(i, j, l) < 0
            if (val(i+1, j, l) < 0) != s { quad(cell(i,j-1,l-1), cell(i,j,l-1), cell(i,j,l), cell(i,j-1,l)) }
            if (val(i, j+1, l) < 0) != s { quad(cell(i-1,j,l-1), cell(i,j,l-1), cell(i,j,l), cell(i-1,j,l)) }
            if (val(i, j, l+1) < 0) != s { quad(cell(i-1,j-1,l), cell(i,j-1,l), cell(i,j,l), cell(i-1,j,l)) }
        } } }
        let out: Surface = (P, N, I); lock.lock(); cache[key] = out; lock.unlock(); return out
    }

    /// Replaces each cluster of touching, same-material round pieces among `nodes` (all children of one parent) with one
    /// melted shape. Returns the nodes left, melted ones included. Small details and anything marked `Toon.bare` stay put.
    static func melt(_ nodes: [SCNNode], k: Float = 0.12) -> [SCNNode] {
        var groups: [ObjectIdentifier: [(SCNNode, Piece)]] = [:], keep: [SCNNode] = []
        for n in nodes {
            guard let m = n.geometry?.materials.first, m.lightingModel == .physicallyBased, m.name != Toon.bare, let p = piece(n), p.thinnest >= 0.1, p.flatness >= 0.55 else { keep.append(n); continue }
            groups[ObjectIdentifier(m), default: []].append((n, p))
        }
        for (_, g) in groups {
            // Clusters: pieces whose bounds touch, joined transitively
            var root = Array(g.indices); func find(_ a: Int) -> Int { var a = a; while root[a] != a { root[a] = root[root[a]]; a = root[a] }; return a }
            for a in g.indices { for b in g.indices where b > a && simd_distance(g[a].1.center, g[b].1.center) < g[a].1.reach + g[b].1.reach + k && close(g[a].1, g[b].1, k) { root[find(a)] = find(b) } }
            var clusters: [Int: [Int]] = [:]; for a in g.indices { clusters[find(a), default: []].append(a) }
            for c in clusters.values {
                guard c.count > 1, let parent = g[c[0]].0.parent else { keep += c.map { g[$0].0 }; continue }
                let s = surface(c.map { g[$0].1 }, k: k); guard !s.i.isEmpty else { keep += c.map { g[$0].0 }; continue }
                func src(_ a: [V3], _ sem: SCNGeometrySource.Semantic) -> SCNGeometrySource { SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: sem, vectorCount: a.count, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<V3>.stride) }
                let geo = SCNGeometry(sources: [src(s.p, .vertex), src(s.n, .normal)], elements: [SCNGeometryElement(data: s.i.withUnsafeBytes { Data($0) }, primitiveType: .triangles, primitiveCount: s.i.count/3, bytesPerIndex: 4)])
                geo.materials = [g[c[0]].0.geometry!.materials[0]]; let n = SCNNode(geometry: geo); parent.addChildNode(n); keep.append(n)
                for a in c { g[a].0.removeFromParentNode() }
            }
        }
        return keep
    }
    /// Whether two pieces actually come near each other, checked along the line between them.
    private static func close(_ a: Piece, _ b: Piece, _ k: Float) -> Bool { for t in stride(from: Float(0), through: 1, by: 0.05) { let p = mix(a.center, b.center, t); if a.distance(p) < k*0.5 && b.distance(p) < k*0.5 { return true } }; return false }
}
