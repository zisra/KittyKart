import SceneKit

/// Camera and sun, graded to suit each world.
final class Rig {
    let camera = SCNNode(), sun = SCNNode()
    var lens: SCNCamera { camera.camera! }
    init() {
        let c = SCNCamera(); c.zNear = 0.5; c.zFar = 2600; c.fieldOfView = 62
        c.wantsHDR = true; c.wantsExposureAdaptation = false
        c.bloomIntensity = 0.75; c.bloomThreshold = 0.85; c.bloomBlurRadius = 14
        // No ambient occlusion: it took 4 ms of an 8 ms frame, hardly showed, and drew faint hatching on far hills. Tried again at its subtlest: still 5 to 7 ms.
        c.vignettingIntensity = 0.22; c.vignettingPower = 0.9; c.saturation = 1.18; c.contrast = 0.08
        camera.camera = c
        let l = SCNLight(); l.type = .directional; l.castsShadow = true; l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowCascadeCount = 3; l.shadowCascadeSplittingFactor = 0.25; l.maximumShadowDistance = 170
        l.automaticallyAdjustsShadowProjection = true; l.shadowRadius = 3.5; l.shadowSampleCount = 8; l.shadowBias = 0.6
        sun.light = l
    }
    /// Sunlight through the race: `e` is 0 at the start and 1 at the end.
    func evening(_ t: Theme, _ e: Float) {
        defer { Toon.setSun(color: sun.light!.color as! NSColor, intensity: sun.light!.intensity) }
        guard let k = t.dusk else { sun.light!.color = rgb(t.light); sun.light!.intensity = CGFloat(t.lightPower); return }
        func part(_ h: Int, _ s: Int) -> Float { Float((h >> s) & 255)/255 }; let a = e < 0.5 ? k.light.0 : t.light, b = e < 0.5 ? t.light : k.light.1, u = e < 0.5 ? e*2 : e*2 - 1, p = e < 0.5 ? mix(k.power.0, t.lightPower, u) : mix(t.lightPower, k.power.1, u)
        sun.light!.color = NSColor(srgbRed: CGFloat(mix(part(a,16), part(b,16), u)), green: CGFloat(mix(part(a,8), part(b,8), u)), blue: CGFloat(mix(part(a,0), part(b,0), u)), alpha: 1); sun.light!.intensity = CGFloat(p)
    }
    func apply(_ t: Theme) {
        let l = sun.light!; l.shadowColor = NSColor(white: 0, alpha: t.night ? 0.5 : 0.64)
        // Low suns still light the scene from a little higher, so shadows stay readable.
        let d = simd_normalize(V3(t.sun.x, max(t.sun.y, 0.42), t.sun.z)); sun.simdLook(at: sun.simdPosition - d, up: V3(0,1,0), localFront: V3(0,0,-1)); Toon.setSunward(d); Post.world(t)
        evening(t, 0.5); lens.exposureOffset = CGFloat(t.exposure); dress(t)
    }
    /// The world's grade and glow, with the look's on top.
    func dress(_ t: Theme) {
        let l = Toon.look; lens.bloomIntensity = CGFloat((t.night ? 1.15 : 0.6)*l.bloom); lens.bloomThreshold = t.night ? 0.7 : 1
        lens.saturation = CGFloat(1.18*l.saturation); lens.contrast = CGFloat(0.08 + l.contrast); lens.vignettingIntensity = CGFloat(l.vignette); lens.colorGrading.contents = Rig.grade(t, l)
        let retro = l.style == .retro; sun.light!.shadowRadius = retro ? 0 : 3.5; sun.light!.shadowSampleCount = retro ? 1 : 8 // Retro 64: hard-edged shadows, as consoles of the time drew them
    }
    private static var grades: [Int: CGImage] = [:]
    /// The world's colour grade as a lookup table: 32 slices of red by green, side by side from no blue to full blue.
    static func grade(_ t: Theme, _ look: Look = Toon.look) -> CGImage {
        let key = t.id*16 + look.id; if let g = grades[key] { return g }; let n = 32;
        let g = drawImage(n*n, n) { c in for b in 0..<n { for gr in 0..<n { for r in 0..<n {
            let v = V3(Float(r), Float(gr), Float(b))/Float(n - 1), l = simd_dot(v, V3(0.2126, 0.7152, 0.0722)), o = simd_clamp((V3(repeating: l) + (v - V3(repeating: l))*t.gradeSat)*t.grade*look.tint, .zero, V3(repeating: 1))
            c.setFillColor(CGColor(srgbRed: CGFloat(o.x), green: CGFloat(o.y), blue: CGFloat(o.z), alpha: 1)); c.fill(CGRect(x: b*n + r, y: n - 1 - gr, width: 1, height: 1)) } } } }
        grades[key] = g; return g
    }
}
