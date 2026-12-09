import Foundation
import simd

/// A loop the player drew, kept in the save. Points are on a square canvas from 0 to 1, as drawn (y downwards).
/// The drawing belongs to no world: it's fitted to whichever world it's raced in.
struct DrawnTrack: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var points: [SIMD2<Float>]
    var best: [String: Float] = [:]   // best lap, by world number
    func best(in world: Int) -> Float? { best["\(world)"] }
}

/// Turns a drawing into a track for a world, and says why not when it can't be one.
/// The drawing is tidied into a smooth loop, scaled to the world's size, given hills in the world's range, and started on its
/// straightest part. It must then pass the same safety rules as the hand-made tracks: no crossings or crowding, no corner
/// sharper than the tightest real one, no slope steeper than the steepest, and room for a jump and a boost pad
/// (the road places those itself, on the straightest stretches). Unlike the old made tracks it needn't be twisty: the shape is the player's.
enum Fit {
    /// What's wrong, in plain words, and where on the canvas, to circle it.
    struct Problem: Error, Equatable { let text: String; var at: SIMD2<Float>? = nil }

    /// A world's own size and hills, measured from its hand-made track.
    struct Room { let reach: Float, lo: Float, hi: Float, length: Float }
    static let rooms: [Room] = Theme.all.map { t in
        Room(reach: t.points.map { simd_length(SIMD2($0.x, $0.z)) }.max()!, lo: t.points.map(\.y).min()!, hi: t.points.map(\.y).max()!, length: Track(t).length)
    }

    /// The track for a drawing in a world, or the problem. Tries a little more smoothing before giving up on a tight bend.
    static func theme(_ drawing: [SIMD2<Float>], world: Int) -> Result<Theme, Problem> {
        var last = Problem(text: "Draw one whole loop")
        for passes in [8, 18, 32] {
            switch loop(drawing, passes: passes) {
            case .failure(let p): return .failure(p)
            case .success(let c): switch place(c, world: world) { case .success(let t): return .success(t); case .failure(let p): last = p }
            }
        }
        return .failure(last)
    }

    /// The drawing as a tidy loop of control points on the canvas: closed, evenly spaced, smoothed, and going the same way round as the hand-made tracks.
    static func loop(_ raw: [SIMD2<Float>], passes: Int = 8) -> Result<[SIMD2<Float>], Problem> {
        guard raw.count >= 8 else { return .failure(Problem(text: "Draw one whole loop")) }
        let lo = raw.reduce(raw[0], simd_min), hi = raw.reduce(raw[0], simd_max), mid = (lo + hi)/2
        guard max(hi.x - lo.x, hi.y - lo.y) > 0.2 else { return .failure(Problem(text: "Draw it bigger, using most of the square", at: mid)) }
        // Where the end comes back past the start, cut the overlap so the loop closes cleanly
        var p = raw; let third = max(2, p.count/3); var cut: (Int, Int, Float)?
        for i in 0..<third { for j in (p.count - third)..<p.count { let d = simd_distance(p[i], p[j]); if cut == nil || d < cut!.2 { cut = (i, j, d) } } }
        if let c = cut, c.2 < 0.06 { p = Array(p[c.0...c.1]) }
        guard simd_distance(p.first!, p.last!) < 0.2 else { return .failure(Problem(text: "Finish near where you started, to close the loop", at: p.last)) }
        var r = resample(p, 120)
        if let x = crossing(r) { return .failure(Problem(text: "The loop crosses itself. Draw it without crossing", at: x)) }
        for _ in 0..<passes { let n = r.count; r = (0..<n).map { r[($0 + n - 1) % n]*0.25 + r[$0]*0.5 + r[($0 + 1) % n]*0.25 } }
        if area(r) * handedness < 0 { r.reverse() }
        return .success(stride(from: 0, to: r.count, by: 5).map { r[$0] }) // 24 control points
    }

    /// The loop scaled and lifted into a world, started on a straight, and checked there.
    static func place(_ c: [SIMD2<Float>], world: Int) -> Result<Theme, Problem> {
        let room = rooms[world], lo = c.reduce(c[0], simd_min), hi = c.reduce(c[0], simd_max), mid = (lo + hi)/2
        var s = room.reach / c.map { simd_length($0 - mid) }.max()!
        let around = zip(c, c.dropFirst() + [c[0]]).map { simd_distance($0, $1) }.reduce(0, +)
        if around*s > room.length*1.1 { s = room.length*1.1/around }   // about as long as the world's own track
        if around*s < Maker.limits.length.lowerBound*1.04 { s = Maker.limits.length.lowerBound*1.04/around }
        func canvas(_ v: V3) -> SIMD2<Float> { SIMD2(v.x, v.z)/s + mid }
        let a = Float(world)*1.7 + 0.4, b = Float(world)*2.3 + 1.1
        var t = Theme.all[world]; t.drawn = true
        for lift: Float in [0.8, 0.55, 0.3, 0] { // the world's hills, gentler until the climbs are drivable
            t.points = c.map { p in let q = (p - mid)*s; return V3(q.x, mix(room.lo, room.hi, 0.5 + 0.5*lift*sin(q.x/room.reach*2.2 + a)*cos(q.y/room.reach*1.8 + b)), q.y) }
            guard let start = Maker.straightStart(Track(t), limit: 0.02) else {
                return .failure(Problem(text: "It needs one straighter part, for the start line", at: nil)) }
            t.points = Array(t.points[start...] + t.points[..<start])
            let no = Maker.check(Track(t), drawn: true)
            if no.isEmpty { return .success(t) }
            if no.allSatisfy({ $0.kind == .steep }) && lift > 0 { continue }
            let f = no[0]; return .failure(Problem(text: f.text, at: f.at.map(canvas)))
        }
        return .failure(Problem(text: "It doesn't fit in this world"))
    }

    // MARK: Shapes

    /// The same path with `n` points, evenly spaced along it, closed.
    static func resample(_ p: [SIMD2<Float>], _ n: Int) -> [SIMD2<Float>] {
        let ring = p + [p[0]]; var d: [Float] = [0]; for i in 1..<ring.count { d.append(d[i - 1] + simd_distance(ring[i - 1], ring[i])) }
        var out: [SIMD2<Float>] = [], j = 0
        for k in 0..<n { let want = d.last!*Float(k)/Float(n); while j < ring.count - 2 && d[j + 1] < want { j += 1 }
            let span = max(d[j + 1] - d[j], 1e-6); out.append(mix(ring[j], ring[j + 1], t: (want - d[j])/span)) }
        return out
    }
    /// Where a closed path first crosses itself, if it does.
    static func crossing(_ r: [SIMD2<Float>]) -> SIMD2<Float>? {
        let n = r.count
        for i in 0..<(n - 2) { for j in (i + 2)..<n where !(i == 0 && j == n - 1) {
            let a = r[i], b = r[(i + 1) % n], c = r[j], d = r[(j + 1) % n], e = b - a, f = d - c, den = e.x*f.y - e.y*f.x
            guard abs(den) > 1e-9 else { continue }
            let u = ((c.x - a.x)*f.y - (c.y - a.y)*f.x)/den, v = ((c.x - a.x)*e.y - (c.y - a.y)*e.x)/den
            if u > 0 && u < 1 && v > 0 && v < 1 { return a + e*u } } }
        return nil
    }
    static func area(_ r: [SIMD2<Float>]) -> Float { zip(r, r.dropFirst() + [r[0]]).map { $0.x*$1.y - $1.x*$0.y }.reduce(0, +)/2 }
    /// Which way round the hand-made tracks go, seen from above with x across and z down, like the canvas.
    static let handedness: Float = area(Theme.all[0].points.map { SIMD2($0.x, $0.z) }) < 0 ? -1 : 1
}

/// The rules every track meets, measured from the hand-made ones.
enum Maker {
    /// What the hand-made tracks allow, measured from them.
    struct Limits { let curve: Float, slope: Float, length: ClosedRange<Float> }
    static let limits: Limits = {
        let ts = Theme.all.map(Track.init); let lens = ts.map(\.length)
        return Limits(curve: ts.map { $0.curve.map(abs).max()! }.max()!*1.03, slope: ts.map(maxSlope).max()!*1.05, length: lens.min()!*0.85...lens.max()!*1.2)
    }()
    static func maxSlope(_ t: Track) -> Float { (0..<t.count).map { abs(t.points[($0 + 1) % t.count].y - t.points[$0].y)/t.step }.max()! }

    /// The control point to start from: the one that begins the straightest stretch, so the grid sits on a straight.
    static func straightStart(_ t: Track, limit: Float = 0.012) -> Int? {
        let n = t.theme.points.count; var best: (Int, Float)?
        for (i, c) in t.theme.points.enumerated() {
            let at = (0..<t.count).min { simd_distance_squared(t.flat[$0], V3(c.x, 0, c.z)) < simd_distance_squared(t.flat[$1], V3(c.x, 0, c.z)) }!
            let span = Int(110/t.step), worst = (-Int(30/t.step)...span).map { abs(t.curve[(at + $0 + t.count) % t.count]) }.max()!
            if best == nil || worst < best!.1 { best = (i, worst) }
        }
        guard let b = best, b.1 < limit else { return nil }; return b.0 % n
    }

    struct Issue { enum Kind { case length, sharp, steep, crowded, dull, jump, pad, start }; let kind: Kind, text: String; var at: V3? = nil }
    /// Why a track isn't good enough, or nothing if it is. A drawn track skips the rules about being twisty enough: that's the player's choice.
    static func check(_ t: Track, drawn: Bool = false) -> [Issue] {
        var no: [Issue] = []; let l = limits, n = t.count, w = t.half*2 + 9
        if t.length < l.length.lowerBound { no.append(Issue(kind: .length, text: "Too short. Draw a bigger loop")) }
        if t.length > l.length.upperBound { no.append(Issue(kind: .length, text: "Too long for this world")) }
        if let i = t.curve.indices.max(by: { abs(t.curve[$0]) < abs(t.curve[$1]) }), abs(t.curve[i]) > l.curve { no.append(Issue(kind: .sharp, text: "This bend is too tight to drive. Make it rounder", at: t.flat[i])) }
        if maxSlope(t) > l.slope { no.append(Issue(kind: .steep, text: "Too steep here")) }
        let gap = Int(70/t.step) // parts of the road further apart than this along it must also be apart on the ground
        outer: for i in stride(from: 0, to: n, by: 3) { for j in stride(from: i + gap, to: n, by: 3) where n - (j - i) > gap {
            if simd_distance(t.flat[i], t.flat[j]) < w { no.append(Issue(kind: .crowded, text: "Two parts of the road come too close here", at: (t.flat[i] + t.flat[j])/2)); break outer } } }
        if !drawn {
            let bends = t.curve.filter { abs($0) > 0.018 }.count, tight = t.curve.filter { abs($0) > l.curve*0.55 }.count
            if Float(bends)/Float(n) < 0.18 { no.append(Issue(kind: .dull, text: "too few bends")) }
            if Float(bends)/Float(n) > 0.68 { no.append(Issue(kind: .dull, text: "never straight")) }
            if tight == 0 { no.append(Issue(kind: .dull, text: "no tight bend")) }
        }
        if t.ramps.isEmpty { no.append(Issue(kind: .jump, text: "No room for a jump. Draw a longer straight")) }
        if t.pads.isEmpty { no.append(Issue(kind: .pad, text: "No room for a boost pad. Draw a longer straight")) }
        let bent = (-Int(30/t.step)...Int(110/t.step)).first { abs(t.curve[($0 + n) % n]) > (drawn ? 0.02 : 0.012) }
        if let b = bent { no.append(Issue(kind: .start, text: "It needs one straighter part, for the start line", at: t.flat[(b + n) % n])) }
        return no
    }
}
