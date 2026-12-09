import simd

struct Spot { let s: Float, lat: Float; var r: Float = 0 }

/// A closed circuit with hills and banked corners, sampled evenly along its centre line.
/// "lateral" is the distance to the right of the centre.
final class Track {
    let theme: Theme, half: Float
    private(set) var points: [V3] = [], flat: [V3] = [], tangents: [V3] = [], bank: [Float] = [], curve: [Float] = [], bridge: [Float] = []
    private(set) var length: Float = 0, step: Float = 0
    let count = 720
    private(set) var ramps: [Spot] = [], pads: [Spot] = [], gifts: [Spot] = [], puddles: [Spot] = [], lamps: [V3] = []
    static let rampLength: Float = 9, rampHeight: Float = 1.9, rampHalf: Float = 3.4

    init(_ t: Theme) {
        theme = t; half = t.halfWidth
        let c = t.points, m = c.count
        var dense: [V3] = []
        for i in 0..<m {
            let a = c[(i+m-1) % m], b = c[i], d = c[(i+1) % m], e = c[(i+2) % m]
            for k in 0..<100 {
                let u = Float(k) / 100
                let p1 = (d - a) * u, p2 = (2*a - 5*b + 4*d - e) * (u*u), p3 = (3*b - a - 3*d + e) * (u*u*u)
                dense.append(0.5 * (2*b + p1 + p2 + p3))
            }
        }
        dense.append(dense[0])
        var cum: [Float] = [0]
        for i in 1..<dense.count { let d = dense[i] - dense[i-1]; cum.append(cum[i-1] + sqrt(d.x*d.x + d.z*d.z)) }
        length = cum.last!; step = length / Float(count)
        var j = 0
        for i in 0..<count {
            let s = Float(i) * step
            while cum[j+1] < s { j += 1 }
            points.append(mix(dense[j], dense[j+1], (s - cum[j]) / (cum[j+1] - cum[j])))
        }
        points = blur(points, 4, 2)
        flat = points.map { V3($0.x, 0, $0.z) }
        tangents = (0..<count).map { simd_normalize(flat[($0+1) % count] - flat[($0+count-1) % count]) }
        curve = (0..<count).map { i in
            let a = tangents[(i+count-2) % count], b = tangents[(i+2) % count]
            return wrapAngle(atan2(b.x, b.z) - atan2(a.x, a.z)) / (4 * step) }
        curve = blur(curve, 6, 2)
        bank = blur(curve.map { clamp($0 * 6.5, -0.2, 0.2) }, 10, 2)
        bridge = flat.map { p in !t.hasGround ? 1 : (t.water != nil && t.follow == 0 && t.natural(p.x, p.z) < t.water! + 0.4) ? 1 : 0 }
        if t.hasGround { bridge = blur(bridge.indices.map { i in (-5...5).contains { bridge[(i+$0+count) % count] > 0.5 } ? 1 : 0 }, 3, 1) }
        placeFeatures()
    }
    private func blur(_ a: [Float], _ r: Int, _ n: Int) -> [Float] { blur(a.map { V3($0, 0, 0) }, r, n).map(\.x) }
    private func blur(_ a: [V3], _ r: Int, _ passes: Int) -> [V3] {
        var v = a; let n = a.count
        for _ in 0..<passes { v = v.indices.map { i in var s = V3.zero; for k in -r...r { s += v[(i+k+n) % n] }; return s / Float(2*r + 1) } }
        return v
    }

    private func placeFeatures() {
        // The straightest stretches get ramps and boost pads, kept apart from each other and the start.
        let bend = blur(curve.map(abs), 14, 2)
        var taken: [Float] = [0, length]
        func best(_ gap: Float) -> Float? {
            let i = bend.indices.filter { i in taken.allSatisfy { abs($0 - Float(i)*step) > gap } }.min { bend[$0] < bend[$1] }
            guard let i else { return nil }
            taken.append(Float(i) * step); return Float(i) * step
        }
        for k in 0..<3 { if let s = best(95) { ramps.append(Spot(s: s, lat: [0, -3, 3][k])) } }
        for k in 0..<3 { if let s = best(62) { pads.append(Spot(s: s, lat: [3.5, -3.5, 0][k])) } }
        for _ in 0..<3 { if let s = best(48) { for l: Float in [-5.4, -1.8, 1.8, 5.4] { gifts.append(Spot(s: s, lat: l)) } } }
        if theme.road == .beach { // rain left over from the afternoon
            for (f, lat, r) in [(0.155,-4.6,2.4),(0.185,3.8,1.9),(0.235,-2,2.2),(0.4,4.6,2.3),(0.63,-4.4,2.5),(0.648,1.6,1.7),(0.7,4.4,2.2),(0.87,-3.6,2.3),(0.965,5,2)] as [(Float, Float, Float)] { puddles.append(Spot(s: length*f, lat: lat, r: r)) }
        }
        if theme.night && theme.hasGround {
            var s: Float = 12, side: Float = 1
            while s < length - 8 { lamps.append(position(s, lateral: side * (half + 2.6))); s += 24; side = -side }
        }
    }

    // MARK: Lookups
    private func index(_ s: Float) -> (Int, Int, Float) {
        var m = s.truncatingRemainder(dividingBy: length); if m < 0 { m += length }
        let f = m / step, i = Int(f) % count
        return (i, (i+1) % count, f - floor(f))
    }
    private func sample(_ a: [Float], _ s: Float) -> Float { let (i, j, f) = index(s); return mix(a[i], a[j], f) }
    func tangent(_ s: Float) -> V3 { let (i, j, f) = index(s); return simd_normalize(mix(tangents[i], tangents[j], f)) }
    func heading(_ s: Float) -> Float { let t = tangent(s); return atan2(t.x, t.z) }
    /// Positive when the road bends left.
    func bend(_ s: Float) -> Float { sample(curve, s) }
    func isBridge(_ s: Float) -> Bool { sample(bridge, s) > 0.35 }
    static func right(_ t: V3) -> V3 { V3(-t.z, 0, t.x) }
    /// Distance from the centre where the soft wall begins.
    func wall(_ s: Float) -> Float { mix(half + 5.5, half - 1.1, smooth(0.05, 0.5, sample(bridge, s))) }

    func rampLift(_ s: Float, _ lat: Float) -> Float {
        for r in ramps {
            var d = (s - r.s).truncatingRemainder(dividingBy: length); if d < -length/2 { d += length }; if d > length/2 { d -= length }
            if d >= 0 && d <= Track.rampLength && abs(lat - r.lat) < Track.rampHalf { let k = d / Track.rampLength; return Track.rampHeight * k * (0.55 + 0.45 * k) }
        }
        return 0
    }
    func surface(_ s: Float, _ lat: Float) -> Float { let (i, j, f) = index(s); return mix(points[i].y, points[j].y, f) + lat * mix(bank[i], bank[j], f) }
    func ground(_ s: Float, _ lat: Float) -> Float { surface(s, lat) + rampLift(s, lat) }
    /// Where a kart rests: on the road, or on a ramp under either side of it, never sunk halfway into one.
    func support(_ s: Float, _ lat: Float) -> Float { surface(s, lat) + max(rampLift(s, lat), rampLift(s, lat - 1.1), rampLift(s, lat + 1.1)) }
    /// A kart straddling a ramp's edge slides gently off it, or onto it, whichever side its middle is on. Metres a second, across the road.
    func rampNudge(_ s: Float, _ lat: Float) -> Float {
        for r in ramps {
            var d = (s - r.s).truncatingRemainder(dividingBy: length); if d < -length/2 { d += length }; if d > length/2 { d -= length }
            let out = abs(lat - r.lat) - Track.rampHalf, side: Float = lat > r.lat ? 1 : -1
            if d > -3 && d <= Track.rampLength && abs(out) < 1.1 { return (out < 0 ? -side : side)*3.2 }
        }
        return 0
    }
    func position(_ s: Float, lateral: Float = 0, up: Float = 0) -> V3 {
        let (i, j, f) = index(s)
        var p = mix(flat[i], flat[j], f) + Track.right(tangent(s)) * lateral
        p.y = surface(s, lateral) + up
        return p
    }
    /// Finds where `p` is on the track, looking only near the previous distance, so nobody can skip a section.
    func project(_ p: V3, near s: Float) -> (s: Float, lateral: Float) {
        let q = V3(p.x, 0, p.z), i0 = index(s).0
        var best = i0, bd = Float.infinity
        for k in -14...14 { let i = (i0 + k + count) % count, d = simd_distance_squared(flat[i], q); if d < bd { bd = d; best = i } }
        let t = tangents[best], d = q - flat[best], local = Float(best) * step + simd_dot(d, t)
        var delta = (local - s).truncatingRemainder(dividingBy: length)
        if delta > length/2 { delta -= length }; if delta < -length/2 { delta += length }
        return (s + delta, simd_dot(d, Track.right(t)))
    }

    /// Terrain height, sculpted so that it always meets the road.
    func terrain(_ x: Float, _ z: Float) -> (height: Float, distance: Float) {
        let q = V3(x, 0, z); var best = 0, bd = Float.infinity, sw: Float = 0, sy: Float = 0
        for i in stride(from: 0, to: count, by: 2) {
            let d = simd_distance_squared(flat[i], q); if d < bd { bd = d; best = i }
            let w = 1 / ((d + 30) * (d + 30)); sw += w; sy += w * points[i].y
        }
        for i in [(best + 1) % count, (best + count - 1) % count] { let d = simd_distance_squared(flat[i], q); if d < bd { bd = d; best = i } }
        let avg = sy / sw, dist = sqrt(bd), lat = simd_dot(q - flat[best], Track.right(tangents[best]))
        let natural = theme.natural(x, z) + theme.follow * avg
        let exact = points[best].y + clamp(lat, -(half+7), half+7) * bank[best]
        let near = mix(exact, avg, smooth(half + 6, half + 20, dist)) - mix(1.0, 0.06, smooth(half - 1, half + 2, dist))
        let hold = (1 - smooth(half + 6, half + 46, dist)) * (1 - smooth(0.1, 0.8, bridge[best]))
        return (mix(natural, near, hold), dist)
    }
}
