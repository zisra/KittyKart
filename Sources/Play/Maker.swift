import simd

/// Builds new tracks in the style of a world. Every track has a short code of cute words, like
/// "strawberry-muffin-42": the first word picks the world, and the whole code always gives the same track.
/// A layout is kept only if it drives as well as the hand-made ones: no crossings, no cramped bits, no corner
/// sharper than the tightest real one, a mix of fast curves and tight bends, a straight start, and a ramp and a boost pad.
enum Maker {
    /// One word list per world, in world order.
    static let styleWords: [[String]] = [
        ["strawberry", "daisy", "clover", "buttercup", "apple", "honey", "tulip", "cherry", "poppy", "peach", "berry", "bluebell"],
        ["mochi", "seashell", "coral", "pebble", "sandy", "bubble", "lagoon", "pearl", "sunset", "tide", "shore", "sailboat"],
        ["lantern", "lotus", "peony", "sakura", "plum", "jade", "moonlit", "bamboo", "koi", "firefly", "petal", "teahouse"],
        ["frosty", "snowy", "cocoa", "maple", "mitten", "icicle", "pine", "flurry", "cozy", "crystal", "glacier", "snowdrop"],
        ["comet", "starry", "nova", "cosmic", "moonbeam", "galaxy", "twinkle", "orbit", "nebula", "stardust", "rocket", "zodiac"],
    ]
    static let nouns = ["muffin", "button", "sprinkle", "cupcake", "bunny", "teacup", "marshmallow", "jelly", "biscuit", "pudding", "kitten", "lollipop",
                        "waffle", "cookie", "bonbon", "dumpling", "macaron", "puff", "noodle", "pancake", "truffle", "gumdrop", "sundae", "cocoon"]

    /// A fresh code for a world, from any random source.
    static func newCode<G: RandomNumberGenerator>(style: Int, using g: inout G) -> String {
        "\(styleWords[style].randomElement(using: &g)!)-\(nouns.randomElement(using: &g)!)-\(Int.random(in: 1...99, using: &g))"
    }
    /// Reads a code as typed: any case, spaces or dashes. Nil if it isn't one.
    static func parse(_ text: String) -> (style: Int, code: String)? {
        let w = text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard w.count == 3, let style = styleWords.firstIndex(where: { $0.contains(w[0]) }), nouns.contains(w[1]), let n = Int(w[2]), (1...99).contains(n) else { return nil }
        return (style, "\(w[0])-\(w[1])-\(n)")
    }

    /// The world a code builds, ready for `World(_:)`. Nil only for a code that isn't one.
    static func theme(for text: String) -> Theme? {
        guard let (style, code) = parse(text) else { return nil }; var h: UInt64 = 0xcbf29ce484222325
        for b in code.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        var t = Theme.all[style]; t.code = code
        for attempt in 0..<400 { // a fixed sequence of tries, so the same code always lands on the same track
            let p = layout(style, seed: h &+ UInt64(attempt) &* 0x9E3779B97F4A7C15); t.points = p
            if let start = straightStart(Track(t)) { t.points = Array(p[start...] + p[..<start]); if check(Track(t)).isEmpty { return t } }
        }
        return Theme.all[style] // never reached in testing: thousands of codes each found a track within a few tries
    }

    /// Control points for a loop in a world's own space: as wide and as hilly as its hand-made track.
    static func layout(_ style: Int, seed: UInt64) -> [V3] {
        var g = SeededRNG(seed); let ref = Theme.all[style].points
        let reach = ref.map { simd_length(SIMD2($0.x, $0.z)) }.max()!, lo = ref.map(\.y).min()!, hi = ref.map(\.y).max()!
        let n = Int.random(in: 10...14, using: &g), phase = g.f(0, 6.3), waves = Float(Int.random(in: 1...2, using: &g)), lift = g.f(0.55, 0.85), lean = g.f(0.7, 1.25)
        return (0..<n).map { k in
            let a = -(Float(k) + g.f(-0.22, 0.22))/Float(n)*2 * .pi // clockwise, like the hand-made tracks
            var r = reach*g.f(0.58, 1); if g.f(0, 1) < 0.24 { r *= g.f(0.5, 0.7) } // now and then a pinch, for a hairpin
            let y = mix(lo, hi, 0.5 + 0.5*lift*sin(phase + Float(k)/Float(n)*2 * .pi*waves)) + g.f(-1, 1)*(hi - lo)*0.06
            return V3(cos(a)*r*lean, y, sin(a)*r/lean)
        }
    }

    /// What the hand-made tracks allow, measured from them.
    struct Limits { let curve: Float, slope: Float, length: ClosedRange<Float> }
    static let limits: Limits = {
        let ts = Theme.all.map(Track.init); let lens = ts.map(\.length)
        return Limits(curve: ts.map { $0.curve.map(abs).max()! }.max()!*1.03, slope: ts.map(maxSlope).max()!*1.05, length: lens.min()!*0.85...lens.max()!*1.2)
    }()
    static func maxSlope(_ t: Track) -> Float { (0..<t.count).map { abs(t.points[($0 + 1) % t.count].y - t.points[$0].y)/t.step }.max()! }

    /// The control point to start from: the one that begins the straightest stretch, so the grid sits on a straight.
    static func straightStart(_ t: Track) -> Int? {
        let n = t.theme.points.count; var best: (Int, Float)?
        for (i, c) in t.theme.points.enumerated() {
            let at = (0..<t.count).min { simd_distance_squared(t.flat[$0], V3(c.x, 0, c.z)) < simd_distance_squared(t.flat[$1], V3(c.x, 0, c.z)) }!
            let span = Int(110/t.step), worst = (-Int(30/t.step)...span).map { abs(t.curve[(at + $0 + t.count) % t.count]) }.max()!
            if best == nil || worst < best!.1 { best = (i, worst) }
        }
        guard let b = best, b.1 < 0.012 else { return nil }; return b.0 % n
    }

    /// Why a track isn't good enough, or nothing if it is.
    static func check(_ t: Track) -> [String] {
        var no: [String] = []; let l = limits, n = t.count, w = t.half*2 + 9
        if !l.length.contains(t.length) { no.append("length \(Int(t.length)) m") }
        if t.curve.map(abs).max()! > l.curve { no.append("a corner too sharp to drive") }
        if maxSlope(t) > l.slope { no.append("too steep") }
        let gap = Int(70/t.step) // parts of the road further apart than this along it must also be apart on the ground
        outer: for i in stride(from: 0, to: n, by: 3) { for j in stride(from: i + gap, to: n, by: 3) where n - (j - i) > gap {
            if simd_distance(t.flat[i], t.flat[j]) < w { no.append("crosses or crowds itself"); break outer } } }
        let bends = t.curve.filter { abs($0) > 0.018 }.count, tight = t.curve.filter { abs($0) > l.curve*0.55 }.count
        if Float(bends)/Float(n) < 0.18 { no.append("too few bends") }
        if Float(bends)/Float(n) > 0.68 { no.append("never straight") }
        if tight == 0 { no.append("no tight bend") }
        if t.ramps.isEmpty { no.append("no jump") }
        if t.pads.isEmpty { no.append("no boost pad") }
        if (-Int(30/t.step)...Int(110/t.step)).contains(where: { abs(t.curve[($0 + n) % n]) > 0.012 }) { no.append("bendy start") }
        return no
    }
}
