import SceneKit

/// Camera and sun, graded to suit each world.
final class Rig {
    let camera = SCNNode(), sun = SCNNode()
    var lens: SCNCamera { camera.camera! }
    init() {
        let c = SCNCamera(); c.zNear = 0.5; c.zFar = 2600; c.fieldOfView = 62
        c.wantsHDR = true; c.wantsExposureAdaptation = false
        c.bloomIntensity = 0.75; c.bloomThreshold = 0.85; c.bloomBlurRadius = 14
        // No ambient occlusion: it took 4 ms of an 8 ms frame, hardly showed, and drew faint hatching on far hills.
        c.vignettingIntensity = 0.22; c.vignettingPower = 0.9; c.saturation = 1.18; c.contrast = 0.08
        camera.camera = c
        let l = SCNLight(); l.type = .directional; l.castsShadow = true; l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowCascadeCount = 3; l.shadowCascadeSplittingFactor = 0.25; l.maximumShadowDistance = 170
        l.automaticallyAdjustsShadowProjection = true; l.shadowRadius = 3.5; l.shadowSampleCount = 8; l.shadowBias = 0.6
        sun.light = l
    }
    /// Sunlight through the race: `e` is 0 at the start and 1 at the end.
    func evening(_ t: Theme, _ e: Float) {
        guard let k = t.dusk else { sun.light!.color = rgb(t.light); sun.light!.intensity = CGFloat(t.lightPower); return }
        func part(_ h: Int, _ s: Int) -> Float { Float((h >> s) & 255)/255 }; let a = e < 0.5 ? k.light.0 : t.light, b = e < 0.5 ? t.light : k.light.1, u = e < 0.5 ? e*2 : e*2 - 1, p = e < 0.5 ? mix(k.power.0, t.lightPower, u) : mix(t.lightPower, k.power.1, u)
        sun.light!.color = NSColor(srgbRed: CGFloat(mix(part(a,16), part(b,16), u)), green: CGFloat(mix(part(a,8), part(b,8), u)), blue: CGFloat(mix(part(a,0), part(b,0), u)), alpha: 1); sun.light!.intensity = CGFloat(p)
    }
    func apply(_ t: Theme) {
        let l = sun.light!; l.shadowColor = NSColor(white: 0, alpha: t.night ? 0.5 : 0.64)
        // Low suns still light the scene from a little higher, so shadows stay readable.
        let d = simd_normalize(V3(t.sun.x, max(t.sun.y, 0.42), t.sun.z)); sun.simdLook(at: sun.simdPosition - d, up: V3(0,1,0), localFront: V3(0,0,-1))
        evening(t, 0.5); lens.exposureOffset = CGFloat(t.exposure); lens.bloomIntensity = t.night ? 1.15 : 0.6; lens.bloomThreshold = t.night ? 0.7 : 1
    }
}
