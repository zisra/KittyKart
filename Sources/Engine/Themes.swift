import simd

enum RoadStyle: Int { case tarmac, beach, cobble, snow, cosmic }

/// Everything that makes one world look and drive differently from another.
struct Theme {
    let id: Int, name: String, tagline: String, accent: Int, accent2: Int, stars: Int
    // sky
    var zenith = 0, mid = 0, horizon = 0, below = 0
    var sun = V3(0,1,0), sunColor = 0, sunDisc: Float = 6, glow: Float = 0.5
    var cloudLit = 0xFFFFFF, cloudShade = 0xB9C6E8, cloudCover: Float = 0.5
    var starry: Float = 0, aurora: Float = 0, nebula: Float = 0, moon = false
    // light
    var light = 0xFFFFFF, lightPower: Float = 1500, ambient: Float = 1, exposure: Float = 0, fog: Float = 0.0022, night = false
    // ground
    var road = RoadStyle.tarmac, roadA = 0, roadB = 0, kerbA = 0, kerbB = 0xFFFFFF
    var low = 0, main = 0, alt = 0, high = 0, tip = 0
    var water: Float? = nil, shallow = 0, deep = 0
    var halfWidth: Float = 9, follow: Float = 0, grass = 0, hasGround = true
    var points: [V3] = []                       // x, height, z
    var natural: (Float, Float) -> Float = { _, _ in 0 }
    // feel
    var rivalSkill: Float = 0.95, tempo: Float = 112, key = 0, minor = false

    static let all = [meadow, bay, garden, peak, stardust]

    private static func pts(_ a: [(Float, Float, Float)]) -> [V3] { a.map { V3($0.0, $0.2, $0.1) } }
    private static func dip(_ x: Float, _ z: Float, _ cx: Float, _ cz: Float, _ r: Float) -> Float { exp(-((x-cx)*(x-cx) + (z-cz)*(z-cz)) / (r*r)) }
    private static func ridges(_ x: Float, _ z: Float, from: Float, height: Float) -> Float {
        let r = sqrt(x*x + z*z), k = smooth(from, from + 420, r)
        return k * height * (0.35 + 0.9 * (1 - abs(fbm(x * 0.0042 + 3, z * 0.0042 + 8, 4)) * 1.9))
    }

    static let meadow: Theme = {
        var t = Theme(id: 0, name: "Strawberry Meadow", tagline: "Golden hills, windmills and balloon season", accent: 0xFF6F9C, accent2: 0xFFC36B, stars: 0)
        t.zenith = 0x3F86DB; t.mid = 0x8CC3F2; t.horizon = 0xFFE6C8; t.below = 0xCFE3C0
        t.sun = simd_normalize(V3(0.55, 0.42, 0.62)); t.sunColor = 0xFFD9A0; t.glow = 0.45; t.cloudShade = 0xC3B9DC; t.cloudCover = 0.52
        t.light = 0xFFE7C4; t.lightPower = 1750; t.fog = 0.0016
        t.roadA = 0x8F86A6; t.roadB = 0xA096B4; t.kerbA = 0xFF5F8F
        t.low = 0xE9D3A0; t.main = 0x6DB545; t.alt = 0x97CB4E; t.high = 0xA39A92; t.tip = 0xD2EC7C
        t.water = 0; t.shallow = 0x6FD6CC; t.deep = 0x1E6FA8; t.grass = 46000
        t.points = pts([(0,111,4),(90,105,5),(157,67,11),(165,0,19),(120,-45,14),(60,-30,7),(15,15,4),(-37,0,6),(-52,-60,14),(-112,-97,22),(-172,-52,15),(-165,37,7),(-90,102,4)])
        t.natural = { x, z in 8 + fbm(x*0.013, z*0.013)*13 - 20*dip(x,z,85,40,40) - 18*dip(x,z,-108,2,34) + ridges(x, z, from: 270, height: 120) }
        t.rivalSkill = 0.92; t.tempo = 112; t.key = 0
        return t
    }()
    static let bay: Theme = {
        var t = Theme(id: 1, name: "Mochi Bay", tagline: "Race the sunset across the lagoon", accent: 0xFF8A5C, accent2: 0x37C8C3, stars: 4)
        t.zenith = 0x3B4FA3; t.mid = 0xE58CA8; t.horizon = 0xFFC07A; t.below = 0x5B6FA8
        t.sun = simd_normalize(V3(-0.35, 0.17, -0.9)); t.sunColor = 0xFFB066; t.sunDisc = 10; t.glow = 0.85; t.cloudLit = 0xFFD2B0; t.cloudShade = 0x9A6FA8; t.cloudCover = 0.5; t.starry = 0.12
        t.light = 0xFFBE85; t.lightPower = 1800; t.ambient = 1.15; t.fog = 0.0013
        t.road = .beach; t.roadA = 0xB59B93; t.roadB = 0xC9B0A0; t.kerbA = 0x2FB9B5
        t.low = 0xF6DDA9; t.main = 0x74B04A; t.alt = 0xA9C257; t.high = 0xC9A58A; t.tip = 0xE4E884
        t.water = 0; t.shallow = 0x4FE0CF; t.deep = 0x15518F; t.grass = 24000
        t.points = pts([(0,120,4),(80,118,4),(140,80,6),(150,15,12),(118,-35,16),(120,-90,10),(70,-125,7),(0,-135,9),(-70,-122,7),(-125,-85,6),(-150,-20,11),(-105,20,15),(-122,75,8),(-70,115,4)])
        t.natural = { x, z in
            let r = sqrt(x*x + z*z), far = smooth(430, 620, r) * pow(smooth(0.52, 0.98, noise(x*0.005 + 4, z*0.005 + 2)), 1.3) * (150 + 120 * fbm(x*0.012, z*0.012))
            return 12 + fbm(x*0.016, z*0.016)*7 - 30*smooth(128, 232, r + fbm(x*0.01, z*0.01)*24) - 24*dip(x,z,0,-140,66) + far }
        t.rivalSkill = 0.98; t.tempo = 104; t.key = 5
        return t
    }()
    static let garden: Theme = {
        var t = Theme(id: 2, name: "Lantern Garden", tagline: "Blossoms, fireflies and a very big moon", accent: 0xB98CFF, accent2: 0xFFB45E, stars: 10)
        t.zenith = 0x0E1440; t.mid = 0x2B2F78; t.horizon = 0x7A5AA6; t.below = 0x191B45
        t.sun = simd_normalize(V3(0.45, 0.36, -0.8)); t.sunColor = 0xBFD2FF; t.sunDisc = 2.4; t.glow = 0.22; t.cloudLit = 0x8F8FD0; t.cloudShade = 0x2A2A60; t.cloudCover = 0.4; t.starry = 1; t.moon = true
        t.light = 0xA9BEFF; t.lightPower = 900; t.ambient = 1.5; t.exposure = 0.35; t.fog = 0.0024; t.night = true
        t.road = .cobble; t.roadA = 0x6E6A92; t.roadB = 0x8B84AC; t.kerbA = 0x8D62D8; t.kerbB = 0xE6DAFF
        t.low = 0x7F78A0; t.main = 0x3C7F68; t.alt = 0x4F9A74; t.high = 0x6A6590; t.tip = 0x86D6A6
        t.water = 0; t.shallow = 0x3C7FB0; t.deep = 0x10205A; t.halfWidth = 8.6; t.grass = 38000
        t.points = pts([(0,130,4),(80,128,4),(140,90,7),(130,30,12),(72,12,10),(62,-40,6),(120,-78,7),(110,-132,11),(40,-140,12),(-10,-95,7),(-22,-30,6),(-70,8,9),(-130,-20,13),(-168,30,10),(-132,95,6),(-70,126,4)])
        t.natural = { x, z in
            let river = z + 62 - 26 * sin(x / 48), w: Float = 15
            return 6.5 + fbm(x*0.015, z*0.015)*9 - 15*exp(-river*river/(w*w)) - 12*dip(x,z,60,72,30) + ridges(x, z, from: 260, height: 105) }
        t.rivalSkill = 1.03; t.tempo = 92; t.key = 9; t.minor = true
        return t
    }()
    static let peak: Theme = {
        var t = Theme(id: 3, name: "Aurora Peak", tagline: "Climb the glacier, fly back down", accent: 0x48C6F0, accent2: 0x8CF0C0, stars: 17)
        t.zenith = 0x16265E; t.mid = 0x3F6FB0; t.horizon = 0xF3B6C6; t.below = 0x9FB8DC
        t.sun = simd_normalize(V3(0.75, 0.2, 0.5)); t.sunColor = 0xFFC2B0; t.sunDisc = 7; t.glow = 0.5; t.cloudLit = 0xFFDDE4; t.cloudShade = 0x6E86BE; t.cloudCover = 0.38; t.starry = 0.55; t.aurora = 1
        t.light = 0xFFD6C6; t.lightPower = 1350; t.ambient = 1.2; t.fog = 0.0021
        t.road = .snow; t.roadA = 0xB9CBE6; t.roadB = 0xD6E3F5; t.kerbA = 0x3DA8E8
        t.low = 0xDCE9F8; t.main = 0xF1F6FD; t.alt = 0xDDE8F8; t.high = 0x7F8BA8; t.tip = 0xFFFFFF
        t.follow = 1; t.grass = 5000
        t.points = pts([(0,140,3),(90,138,6),(155,100,14),(165,30,25),(128,-18,33),(150,-78,40),(100,-130,45),(20,-137,41),(-45,-112,34),(-60,-52,27),(-8,-15,21),(18,40,17),(-38,72,14),(-100,45,12),(-150,5,12),(-188,50,9),(-155,115,4),(-80,142,2)])
        t.natural = { x, z in fbm(x*0.014, z*0.014)*15 + max(0, fbm(x*0.03 + 40, z*0.03, 3))*16 + ridges(x, z, from: 230, height: 210) }
        t.rivalSkill = 1.07; t.tempo = 120; t.key = 2
        return t
    }()
    static let stardust: Theme = {
        var t = Theme(id: 4, name: "Stardust Skyway", tagline: "One ribbon of light above the clouds", accent: 0xFF7BD5, accent2: 0x7CE8FF, stars: 25)
        t.zenith = 0x0A0728; t.mid = 0x35186E; t.horizon = 0xD05CB0; t.below = 0x3A1C70
        t.sun = simd_normalize(V3(-0.6, 0.38, 0.5)); t.sunColor = 0xFFC8F0; t.sunDisc = 5; t.glow = 0.4; t.cloudLit = 0xFFB4E4; t.cloudShade = 0x5A3AA6; t.cloudCover = 0.3; t.starry = 1.5; t.nebula = 1
        t.light = 0xFFDDF5; t.lightPower = 1300; t.ambient = 1.7; t.exposure = 0.15; t.fog = 0.0010; t.night = true; t.hasGround = false
        t.road = .cosmic; t.roadA = 0x2A1E66; t.roadB = 0x46309A; t.kerbA = 0xFF7BD5; t.kerbB = 0x7CE8FF
        t.halfWidth = 10
        t.points = (0..<20).map { k in let a = Float.pi + Float(k) / 20 * 2 * .pi; return V3(180*sin(a), 18 + 18*cos(a) + 4*sin(a*3), 128*sin(a*2)) }
        t.rivalSkill = 1.1; t.tempo = 126; t.key = 4
        return t
    }()
}
