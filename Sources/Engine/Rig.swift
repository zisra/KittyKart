import SceneKit

/// Camera and sun, graded to suit each world.
final class Rig {
    let camera = SCNNode(), sun = SCNNode()
    var lens: SCNCamera { camera.camera! }
    init() {
        let c = SCNCamera(); c.zNear = 0.5; c.zFar = 2600; c.fieldOfView = 62
        c.wantsHDR = true; c.wantsExposureAdaptation = false
        c.bloomIntensity = 0.75; c.bloomThreshold = 0.85; c.bloomBlurRadius = 14
        c.screenSpaceAmbientOcclusionIntensity = 0.7; c.screenSpaceAmbientOcclusionBias = 0.12; c.screenSpaceAmbientOcclusionRadius = 1.2; c.screenSpaceAmbientOcclusionNormalThreshold = 0.2
        c.vignettingIntensity = 0.45; c.vignettingPower = 0.9; c.saturation = 1.18; c.contrast = 0.08
        camera.camera = c
        let l = SCNLight(); l.type = .directional; l.castsShadow = true; l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowCascadeCount = 3; l.shadowCascadeSplittingFactor = 0.25; l.maximumShadowDistance = 170
        l.automaticallyAdjustsShadowProjection = true; l.shadowRadius = 2.5; l.shadowSampleCount = 8; l.shadowBias = 0.6
        sun.light = l
    }
    func apply(_ t: Theme) {
        let l = sun.light!; l.color = rgb(t.light); l.intensity = CGFloat(t.lightPower); l.shadowColor = NSColor(white: 0, alpha: t.night ? 0.55 : 0.75)
        // Low suns still light the scene from a little higher, so shadows stay readable.
        let d = simd_normalize(V3(t.sun.x, max(t.sun.y, 0.42), t.sun.z)); sun.simdLook(at: sun.simdPosition - d, up: V3(0,1,0), localFront: V3(0,0,-1))
        lens.exposureOffset = CGFloat(t.exposure); lens.bloomIntensity = t.night ? 1.15 : 0.6; lens.bloomThreshold = t.night ? 0.7 : 1
    }
}
