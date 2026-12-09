import simd

enum RoadStyle: Int { case tarmac, beach, cobble, snow, cosmic }

/// Everything that makes one world look and drive differently from another.
struct Theme {
    let id: Int, name: String, accent: Int, accent2: Int, stars: Int
    // sky
    var zenith = 0, mid = 0, horizon = 0, below = 0
    var sun = V3(0,1,0), sunColor = 0, sunDisc: Float = 6, glow: Float = 0.5
    var cloudLit = 0xFFFFFF, cloudShade = 0xB9C6E8, cloudCover: Float = 0.5, wisps: Float = 0.55
    var cloudCount = 26, cloudWide: Float = 1, cloudSolid: Float = 1     // how many, how stretched, how see-through
    /// The sky at the start and at the end of a race. The colours above are halfway.
    struct Dusk { let zenith: (Int, Int), mid: (Int, Int), horizon: (Int, Int), sunColor: (Int, Int), sunY: (Float, Float), lit: (Int, Int), shade: (Int, Int), light: (Int, Int), power: (Float, Float) }
    var dusk: Dusk?, lampsWait = false
    var starry: Float = 0, aurora: Float = 0, nebula: Float = 0, moon = false
    // light
    var light = 0xFFFFFF, lightPower: Float = 1500, ambient: Float = 1, exposure: Float = 0, fog: Float = 0.0022, night = false
    var grade = V3(1, 1, 1), gradeSat: Float = 1   // a light colour grade over the whole picture: a tint, and saturation
    // ground
    var road = RoadStyle.tarmac, roadA = 0, roadB = 0, kerbA = 0, kerbB = 0xFFFFFF
    var low = 0, main = 0, alt = 0, high = 0, tip = 0
    var water: Float? = nil, shallow = 0, deep = 0
    var layers: (hill: Int, peak: Int, cap: Int)? = nil, fields: [Int] = [], petals: [Int] = []
    /// How much the scenery steps back for the race: softer away from the road, and more so at speed. 0 leaves it alone.
    var calm: Float = 0, calmInto = V3(0.56, 0.68, 0.76), capAt: Float = 150   // how far, towards which colour; where the far peaks turn pale
    // distance colours, patchwork, tiny flowers in the grass
    var halfWidth: Float = 9, follow: Float = 0, grass = 0, hasGround = true
    var points: [V3] = []                       // x, height, z
    var code: String? = nil                     // a made track's code (Maker); nil for the world's own
    var natural: (Float, Float) -> Float = { _, _ in 0 }
    // feel
    var rivalSkill: Float = 0.95, tempo: Float = 112, key = 0, minor = false

    static let all = [meadow, bay, garden, peak, stardust]

    private static func pts(_ a: [(Float, Float, Float)]) -> [V3] { a.map { V3($0.0, $0.2, $0.1) } }
    private static func dip(_ x: Float, _ z: Float, _ cx: Float, _ cz: Float, _ r: Float) -> Float { exp(-((x-cx)*(x-cx) + (z-cz)*(z-cz)) / (r*r)) }
    static let peakHills = ring(18, seed: 14, at: 340...440, r: 90...150, h: 24...52) + ring(15, seed: 61, at: 620...780, r: 170...260, h: 95...170, tip: 0.35, fold: 0.12) + ring(11, seed: 27, at: 1060...1260, r: 260...380, h: 330...500, tip: 0.8, fold: 0.22) + ring(13, seed: 40, at: 960...1100, r: 170...250, h: 150...250, tip: 0.6, fold: 0.2)
    /// Tall, rounded hills like an ink painting, and one great snow-capped mountain beside the moon.
    static let gardenHills = ring(17, seed: 9, at: 335...430, r: 85...140, h: 20...44) + ring(21, seed: 72, at: 570...780, r: 110...185, h: 70...150, tip: 0.1) + ring(13, seed: 19, at: 980...1200, r: 210...320, h: 160...250, tip: 0.2) + [Dome(x: -230, z: -1120, r: 540, h: 430, tip: 0.92, fold: 0.06)]
    /// Islands with a wide, low apron each, so they meet the sea in a beach.
    static let bayIslands: [Dome] = { let tall = ring(8, seed: 31, at: 470...620, r: 62...105, h: 58...112, tip: 0.1) + ring(8, seed: 55, at: 790...980, r: 110...180, h: 100...190, tip: 0.2) + ring(10, seed: 12, at: 1140...1330, r: 170...290, h: 170...300, tip: 0.3, fold: 0.1); return tall + tall.map { Dome(x: $0.x + 14, z: $0.z - 10, r: $0.r*1.55, h: 27) } }()

    /// A rounded hill. Melting many together gives soft, toy-like outlines instead of crumpled ones.
    /// `tip` 0 is a smooth dome and 1 a mountain with a soft point. `fold` presses gentle valleys into its sides.
    struct Dome { let x: Float, z: Float, r: Float, h: Float; var tip: Float = 0, fold: Float = 0 }
    static func ring(_ n: Int, seed: UInt64, at: ClosedRange<Float>, r: ClosedRange<Float>, h: ClosedRange<Float>, tip: Float = 0, fold: Float = 0) -> [Dome] {
        var g = SeededRNG(seed); return (0..<n).map { k in let a = (Float(k) + g.f(-0.35,0.35))/Float(n)*2 * .pi, d = g.f(at.lowerBound, at.upperBound); return Dome(x: cos(a)*d, z: sin(a)*d, r: g.f(r.lowerBound, r.upperBound), h: g.f(h.lowerBound, h.upperBound), tip: tip, fold: fold) }
    }
    static func rise(_ x: Float, _ z: Float, _ list: [Dome]) -> Float {
        var s: Float = 0
        for d in list { var q = ((x-d.x)*(x-d.x) + (z-d.z)*(z-d.z))/(d.r*d.r); if q >= 1.4 { continue }
            if d.fold > 0 { let a = atan2(z-d.z, x-d.x); q *= 1 + d.fold*(0.6*sin(a*5 + d.x) + 0.4*sin(a*8 + d.z))*smooth(0.01, 0.3, q) }
            if q < 1 { let b = 1 - q, v = d.h*mix(b*sqrt(b), (1 - sqrt(q*0.95 + 0.05))/0.7764, d.tip); s += v*v*v } }
        return cbrt(s)
    }
    static let meadowHills = ring(17, seed: 21, at: 330...430, r: 95...150, h: 22...48) + ring(17, seed: 8, at: 600...790, r: 170...260, h: 75...125) + ring(12, seed: 33, at: 1080...1300, r: 260...400, h: 210...340) + ring(14, seed: 5, at: 1000...1200, r: 170...260, h: 110...170)

    static let meadow: Theme = {
        var t = Theme(id: 0, name: "Strawberry Meadow", accent: 0xFF6F9C, accent2: 0xFFC36B, stars: 0)
        t.grade = V3(1.03, 1.0, 0.965); t.gradeSat = 1.02   // a little warmer
        t.zenith = 0x3F86DB; t.mid = 0x8FCBF6; t.horizon = 0xE4EDFC; t.below = 0xCFE3C0
        t.sun = simd_normalize(V3(0.55, 0.42, 0.62)); t.sunColor = 0xFFD9A0; t.glow = 0.45; t.cloudLit = 0xFFFDF8; t.cloudShade = 0xC9D3F2; t.cloudCover = 0.46; t.wisps = 0.3; t.cloudCount = 34
        t.light = 0xFFE3BA; t.lightPower = 1780; t.fog = 0.00105
        t.roadA = 0x8F86A6; t.roadB = 0xA096B4; t.kerbA = 0xFF5F8F
        t.low = 0xE9D3A0; t.main = 0x6DB545; t.alt = 0x97CB4E; t.high = 0x64B065; t.tip = 0xD2EC7C
        t.water = 0; t.shallow = 0x6FD6CC; t.deep = 0x1E6FA8; t.grass = 46000
        t.points = pts([(0,111,4),(90,105,5),(157,67,11),(165,0,19),(120,-45,14),(60,-30,7),(15,15,4),(-37,0,6),(-52,-60,14),(-112,-97,22),(-172,-52,15),(-165,37,7),(-90,102,4)])
        t.natural = { x, z in 8 + fbm(x*0.013, z*0.013)*13 - 20*dip(x,z,85,40,40) - 18*dip(x,z,-108,2,34) + (x*x + z*z > 32000 ? rise(x, z, meadowHills) : 0) }
        t.layers = (0x74C79C, 0x8FA2EC, 0xFFE9F1); t.fields = [0x8FCB5A,0xB9DB66,0xF2DE85,0x79BF5C,0xFFC4D8,0xA6D477]; t.petals = [0xFFFFFF,0xFFA9C6,0xFFF0C4]; t.calm = 1
        t.rivalSkill = 0.92; t.tempo = 112; t.key = 0
        return t
    }()
    static let bay: Theme = {
        var t = Theme(id: 1, name: "Mochi Bay", accent: 0xFF8A5C, accent2: 0x37C8C3, stars: 4)
        t.grade = V3(1.03, 0.99, 0.975); t.gradeSat = 1.03   // sunset warm
        t.zenith = 0x5566BE; t.mid = 0xEE9DBC; t.horizon = 0xFFD2A4; t.below = 0x7C8CC4
        t.sun = simd_normalize(V3(-0.35, 0.17, -0.9)); t.sunColor = 0xFFB066; t.sunDisc = 10; t.glow = 0.85; t.cloudLit = 0xFFD2B0; t.cloudShade = 0xB97FB0; t.cloudCover = 0.5; t.starry = 0.12; t.cloudWide = 1.5
        t.dusk = Dusk(zenith: (0x6E9DE4,0x343A8E), mid: (0xF6C4C6,0xCF6C9E), horizon: (0xFFE9C6,0xFFA074), sunColor: (0xFFD694,0xFF7F52), sunY: (0.31,0.055), lit: (0xFFF0DC,0xFFA890), shade: (0xD2AACC,0x8A5C9C), light: (0xFFE3C2,0xFFAE90), power: (1780,1420))
        t.light = 0xFFCDA2; t.lightPower = 1700; t.ambient = 1.2; t.fog = 0.00085
        t.road = .beach; t.roadA = 0xAD98A4; t.roadB = 0xBFA9AE; t.kerbA = 0x2FB9B5
        t.low = 0xFBE6C0; t.main = 0x58B57A; t.alt = 0x86CC8A; t.high = 0xB7C08C; t.tip = 0xCBEBA2
        t.layers = (0x7CC6A0, 0xB49AD6, 0xFFDCD0); t.capAt = 175; t.petals = [0xFFFFFF,0xFFB4C0,0xFFE0C4]; t.calm = 0.8; t.calmInto = V3(0.82, 0.56, 0.56)
        t.water = 0; t.shallow = 0x62E6D8; t.deep = 0x2A66AE; t.grass = 24000
        t.points = pts([(0,120,4),(80,118,4),(140,80,6),(150,15,12),(118,-35,16),(120,-90,10),(70,-125,7),(0,-135,9),(-70,-122,7),(-125,-85,6),(-150,-20,11),(-105,20,15),(-122,75,8),(-70,115,4)])
        t.natural = { x, z in
            let r = sqrt(x*x + z*z), far = r > 330 ? rise(x, z, bayIslands) : 0
            return 12 + fbm(x*0.016, z*0.016)*7 - 30*smooth(128, 232, r + fbm(x*0.01, z*0.01)*24) - 24*dip(x,z,0,-140,66) + far }
        t.rivalSkill = 0.98; t.tempo = 104; t.key = 5
        return t
    }()
    static let garden: Theme = {
        var t = Theme(id: 2, name: "Lantern Garden", accent: 0xB98CFF, accent2: 0xFFB45E, stars: 10)
        t.grade = V3(0.99, 0.975, 1.03); t.gradeSat = 1.08   // richer night colours
        t.zenith = 0x121A50; t.mid = 0x363F96; t.horizon = 0x9A86D6; t.below = 0x23265C
        t.sun = simd_normalize(V3(0.45, 0.36, -0.8)); t.sunColor = 0xBFD2FF; t.sunDisc = 2.4; t.glow = 0.22; t.cloudLit = 0x8F8FD0; t.cloudShade = 0x343676; t.cloudCover = 0.4; t.cloudWide = 1.3; t.cloudCount = 18; t.cloudSolid = 0.85; t.starry = 1; t.moon = true
        t.light = 0xB9C9FF; t.lightPower = 980; t.ambient = 1.5; t.exposure = 0.35; t.fog = 0.0009; t.night = true; t.lampsWait = true
        t.road = .cobble; t.roadA = 0x8A84B4; t.roadB = 0x9C96C6; t.kerbA = 0x9A70E6; t.kerbB = 0xE6DAFF
        t.low = 0x8C86B4; t.main = 0x3C8A80; t.alt = 0x55A68C; t.high = 0x5F7CB0; t.tip = 0x8ADCB8
        t.layers = (0x4C74B4, 0x6468C0, 0xE6DCFF); t.capAt = 225; t.petals = [0xC4EAFF,0xFFC8EE,0xDCCBFF]; t.calm = 0.8; t.calmInto = V3(0.13, 0.13, 0.33)
        t.water = 0; t.shallow = 0x3C7FB0; t.deep = 0x10205A; t.halfWidth = 8.6; t.grass = 38000
        t.points = pts([(0,130,4),(80,128,4),(140,90,7),(130,30,12),(72,12,10),(62,-40,6),(120,-78,7),(110,-132,11),(40,-140,12),(-10,-95,7),(-22,-30,6),(-70,8,9),(-130,-20,13),(-168,30,10),(-132,95,6),(-70,126,4)])
        t.natural = { x, z in
            let river = z + 62 - 26 * sin(x / 48), w: Float = 15
            return 6.5 + fbm(x*0.015, z*0.015)*9 - 15*exp(-river*river/(w*w)) - 12*dip(x,z,60,72,30) + (x*x + z*z > 36000 ? rise(x, z, gardenHills) : 0) }
        t.rivalSkill = 1.03; t.tempo = 92; t.key = 9; t.minor = true
        return t
    }()
    static let peak: Theme = {
        var t = Theme(id: 3, name: "Aurora Peak", accent: 0x48C6F0, accent2: 0x8CF0C0, stars: 17)
        t.grade = V3(0.97, 1.0, 1.04)   // a little cooler
        t.zenith = 0x1B2F74; t.mid = 0x5C8FD2; t.horizon = 0xF9D3DF; t.below = 0xC4D6F2
        t.sun = simd_normalize(V3(0.75, 0.32, 0.5)); t.sunColor = 0xFFD2BC; t.sunDisc = 7; t.glow = 0.5; t.cloudLit = 0xFFDDE4; t.cloudShade = 0x8FA3D6; t.cloudCover = 0.38; t.cloudWide = 1.7; t.cloudCount = 20; t.starry = 0.55; t.aurora = 1
        t.light = 0xFFE4D2; t.lightPower = 1330; t.ambient = 1.12; t.fog = 0.00098
        t.road = .snow; t.roadA = 0x8FA6DA; t.roadB = 0xA6BAE8; t.kerbA = 0x2F9BEA
        t.low = 0xE2EDFB; t.main = 0xF6F9FF; t.alt = 0xE4EEFC; t.high = 0xB4C3EC; t.tip = 0xFFFFFF
        t.layers = (0xD3E2FA, 0x9FB2EA, 0xFFF3F7); t.capAt = 215; t.calm = 0.8; t.calmInto = V3(0.68, 0.76, 0.92)
        t.follow = 1; t.grass = 5000
        t.points = pts([(0,140,3),(90,138,6),(155,100,14),(165,30,25),(128,-18,33),(150,-78,40),(100,-130,45),(20,-137,41),(-45,-112,34),(-60,-52,27),(-8,-15,21),(18,40,17),(-38,72,14),(-100,45,12),(-150,5,12),(-188,50,9),(-155,115,4),(-80,142,2)])
        t.natural = { x, z in fbm(x*0.014, z*0.014)*15 + max(0, fbm(x*0.024 + 40, z*0.024, 2))*13 + (x*x + z*z > 44000 ? rise(x, z, peakHills) : 0) }
        t.rivalSkill = 1.07; t.tempo = 120; t.key = 2
        return t
    }()
    static let stardust: Theme = {
        var t = Theme(id: 4, name: "Stardust Skyway", accent: 0xFF7BD5, accent2: 0x7CE8FF, stars: 25)
        t.grade = V3(1.01, 0.975, 1.03); t.gradeSat = 1.05   // a touch of violet
        t.zenith = 0x151046; t.mid = 0x4A3FA4; t.horizon = 0xCFA0EA; t.below = 0x5A46A8
        t.sun = simd_normalize(V3(-0.6, 0.38, 0.5)); t.sunColor = 0xFFC8F0; t.sunDisc = 5; t.glow = 0.4; t.cloudLit = 0xFFC6EA; t.cloudShade = 0x8E7BEA; t.cloudCover = 0.3; t.cloudCount = 40; t.starry = 1.3; t.nebula = 0.5; t.calm = 0.8; t.calmInto = V3(0.38, 0.28, 0.72)
        t.light = 0xFFDDF5; t.lightPower = 1300; t.ambient = 1.7; t.exposure = 0.15; t.fog = 0.0010; t.night = true; t.hasGround = false
        t.road = .cosmic; t.roadA = 0x2A1E66; t.roadB = 0x46309A; t.kerbA = 0xFF8FDC; t.kerbB = 0x8CEAFF
        t.halfWidth = 10
        t.points = (0..<20).map { k in let a = Float.pi + Float(k) / 20 * 2 * .pi; return V3(180*sin(a), 18 + 18*cos(a) + 4*sin(a*3), 128*sin(a*2)) }
        t.rivalSkill = 1.05; t.tempo = 126; t.key = 4   // lower than Aurora Peak, but this track is harder: a good driver wins narrowly
        return t
    }()
}
