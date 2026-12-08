import SceneKit

enum Species { case kitten, bear, bunny, frog, fox, penguin }

struct Racer: Identifiable {
    let id: Int, name: String, blurb: String, species: Species
    let fur: Int, light: Int, mark: Int, trim: Int, paint: Int
    let speed: Float, accel: Float, handling: Float, price: Int
    static let all = [
        Racer(id: 0, name: "Clementine", blurb: "Ginger daredevil in aviator goggles. Good at everything.", species: .kitten, fur: 0xF59A48, light: 0xFFEBD2, mark: 0xD06A28, trim: 0x2FB5A8, paint: 0, speed: 1, accel: 1, handling: 1, price: 0),
        Racer(id: 1, name: "Biscuit", blurb: "Big, cuddly and very hard to overtake.", species: .bear, fur: 0xA9714C, light: 0xF3D9BC, mark: 0x5A3B33, trim: 0xE0506A, paint: 1, speed: 1.03, accel: 0.84, handling: 0.94, price: 0),
        Racer(id: 2, name: "Juniper", blurb: "Off the line before you can blink.", species: .bunny, fur: 0xB7A2EA, light: 0xF4EEFF, mark: 0xFFC4DA, trim: 0xFFB43E, paint: 2, speed: 0.985, accel: 1.35, handling: 1.02, price: 300),
        Racer(id: 3, name: "Pip", blurb: "Corners like he's on rails. He isn't.", species: .frog, fur: 0x74C568, light: 0xE9F8C9, mark: 0x4C8F4A, trim: 0xFF7E5E, paint: 3, speed: 0.99, accel: 1.05, handling: 1.15, price: 500),
        Racer(id: 4, name: "Maple", blurb: "Knows every shortcut. Denies it.", species: .fox, fur: 0xE8683C, light: 0xFFF4E8, mark: 0x4A2E38, trim: 0x5C7CFA, paint: 5, speed: 1.02, accel: 1.1, handling: 1.04, price: 900),
        Racer(id: 5, name: "Captain Plum", blurb: "Retired sea captain. Never retired from speed.", species: .penguin, fur: 0x4E4B86, light: 0xFFFFFF, mark: 0xFFA63E, trim: 0xFFD25E, paint: 6, speed: 1.045, accel: 1.0, handling: 1.02, price: 1400),
    ]
}
struct Paint: Identifiable {
    let id: Int, name: String, body: Int, accent: Int, metal: CGFloat, price: Int
    static let all = [
        Paint(id: 0, name: "Strawberry Milk", body: 0xFF7FAE, accent: 0xFFF4EA, metal: 0, price: 0), Paint(id: 1, name: "Honeycomb", body: 0xFFC23E, accent: 0x7C4A2E, metal: 0, price: 0),
        Paint(id: 2, name: "Blue Raspberry", body: 0x4FB8F0, accent: 0xFFF4EA, metal: 0, price: 120), Paint(id: 3, name: "Lavender Fizz", body: 0xA98BFF, accent: 0xFFE27A, metal: 0, price: 120),
        Paint(id: 4, name: "Mint Chrome", body: 0x7FE8C8, accent: 0x2E5A66, metal: 0.85, price: 350), Paint(id: 5, name: "Campfire", body: 0xF0563A, accent: 0x3A2A44, metal: 0.3, price: 250),
        Paint(id: 6, name: "Midnight Plum", body: 0x4A3A8C, accent: 0xFF9BD8, metal: 0.6, price: 450), Paint(id: 7, name: "Champagne Gold", body: 0xF2C46A, accent: 0xFFFFFF, metal: 1, price: 900),
    ]
}
struct Trail: Identifiable {
    let id: Int, name: String, symbol: String, colors: [Int], price: Int
    static let all = [
        Trail(id: 0, name: "Stardust", symbol: "star.fill", colors: [0xFFD25E,0xFFF3B8], price: 0), Trail(id: 1, name: "Sweethearts", symbol: "heart.fill", colors: [0xFF6F9C,0xFFC0D8], price: 200),
        Trail(id: 2, name: "Autumn Leaves", symbol: "leaf.fill", colors: [0xFF8A3D,0xFFC94F], price: 300), Trail(id: 3, name: "Snowfall", symbol: "snowflake", colors: [0xBDEBFF,0xFFFFFF], price: 400),
        Trail(id: 4, name: "Paw Parade", symbol: "pawprint.fill", colors: [0xC9A0FF,0x7CE8FF], price: 700),
    ]
}

// MARK: Materials and shape helpers for the karts

enum Finish { case fur, paint(CGFloat), plain, rubber, glow(CGFloat), chrome }
func material(_ h: Int, _ f: Finish) -> SCNMaterial {
    let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = rgb(h); m.metalness.contents = NSNumber(value: 0)
    func rough(_ v: Double) { m.roughness.contents = NSNumber(value: v) }
    switch f {
    case .fur: rough(0.92)  // a velvety edge, so the cast looks like plush toys
        m.shaderModifiers = [.fragment: "#pragma body\nfloat kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.4); _output.color.rgb+=_surface.diffuse.rgb*kr*.55;"]
    case .paint(let metal): rough(metal > 0 ? 0.28 : 0.36); m.metalness.contents = NSNumber(value: Double(metal)); m.clearCoat.contents = NSNumber(value: 1); m.clearCoatRoughness.contents = NSNumber(value: 0.05)
    case .plain: rough(0.55)
    case .rubber: rough(0.8)
    case .chrome: rough(0.12); m.metalness.contents = NSNumber(value: 1)
    case .glow(let k): m.emission.contents = rgb(h); m.emission.intensity = k
    }
    return m
}
@discardableResult
func put(_ parent: SCNNode, _ g: SCNGeometry, _ m: SCNMaterial, _ p: V3, scale: V3 = V3(1,1,1), rot: V3 = .zero) -> SCNNode {
    g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = p; n.simdScale = scale; n.simdEulerAngles = rot; parent.addChildNode(n); return n
}
func orb(_ r: CGFloat, _ seg: Int = 32) -> SCNSphere { let s = SCNSphere(radius: r); s.segmentCount = seg; return s }
func rod(_ r: CGFloat, _ h: CGFloat, _ seg: Int = 28) -> SCNCylinder { let c = SCNCylinder(radius: r, height: h); c.radialSegmentCount = seg; return c }
func spike(_ a: CGFloat, _ b: CGFloat, _ h: CGFloat) -> SCNCone { let c = SCNCone(topRadius: a, bottomRadius: b, height: h); c.radialSegmentCount = 28; return c }
func hoop(_ r: CGFloat, _ p: CGFloat) -> SCNTorus { let t = SCNTorus(ringRadius: r, pipeRadius: p); t.ringSegmentCount = 40; t.pipeSegmentCount = 16; return t }
func block(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: CGFloat) -> SCNBox { let b = SCNBox(width: w, height: h, length: l, chamferRadius: c); b.chamferSegmentCount = 6; return b }
func pill(_ r: CGFloat, _ h: CGFloat) -> SCNCapsule { SCNCapsule(capRadius: r, height: h) }

/// The kart and its driver. Models face +Z.
final class KartModel {
    let root = SCNNode(), body = SCNNode(), head = SCNNode(), bubble: SCNNode, halo: SCNNode
    private let tail = SCNNode(), eyes = SCNNode(), arms = [SCNNode(), SCNNode()]
    private var spinners: [SCNNode] = [], steerers: [SCNNode] = [], scarf: [SCNNode] = [], flames: [SCNNode] = []
    private var bodyPaint: [SCNMaterial] = [], accentPaint: [SCNMaterial] = []
    let sparks = SCNParticleSystem(), trail = SCNParticleSystem(), dust = SCNParticleSystem()
    private var spin: Float = 0
    let racer: Racer

    init(_ r: Racer, paint: Paint? = nil, trail t: Trail = Trail.all[0]) {
        racer = r; bubble = SCNNode(geometry: orb(2.7, 48)); halo = SCNNode(); root.addChildNode(body)
        buildKart(r, paint ?? Paint.all[r.paint]); buildDriver(r)
        let m = SCNMaterial(); m.lightingModel = .constant; m.blendMode = .add; m.writesToDepthBuffer = false; m.diffuse.contents = NSColor.black
        m.shaderModifiers = [.fragment: "#pragma body\nfloat kf=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.2); float3 kc=.6+.4*cos(6.28*(kf*1.1+float3(0.,.33,.67))); _output.color=float4(kc*kf*1.1+.03,1.);"]
        bubble.geometry!.materials = [m]; bubble.simdPosition.y = 1.6; bubble.isHidden = true; bubble.castsShadow = false; root.addChildNode(bubble)
        for k in 0..<2 { put(halo, hoop(2.5, 0.05), material(0xFFD25E, .glow(3)), .zero, rot: V3(Float(k)*0.5, 0, 0.3 - Float(k)*0.6)).castsShadow = false }
        halo.simdPosition.y = 1.4; halo.isHidden = true; root.addChildNode(halo)
        func emitter(_ p: SCNParticleSystem, size: CGFloat, life: CGFloat, speed: CGFloat, at q: V3, width: CGFloat) {
            p.birthRate = 0; p.particleLifeSpan = life; p.particleLifeSpanVariation = life*0.4; p.particleSize = size; p.particleSizeVariation = size*0.5; p.particleVelocity = speed; p.particleVelocityVariation = speed*0.5
            p.spreadingAngle = 40; p.emittingDirection = SCNVector3(0, 0.6, -1); p.particleAngleVariation = 180; p.particleAngularVelocity = 160; p.isLightingEnabled = false; p.blendMode = .alpha
            p.emitterShape = SCNBox(width: width, height: 0.1, length: 0.1, chamferRadius: 0)
            let fade = CAKeyframeAnimation(); fade.values = [1, 1, 0]; p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
            let n = SCNNode(); n.simdPosition = q; n.addParticleSystem(p); root.addChildNode(n)
        }
        emitter(sparks, size: 0.13, life: 0.4, speed: 7, at: V3(0,0.25,-1.5), width: 2.6); sparks.particleImage = KartModel.dot; sparks.blendMode = .additive
        emitter(trail, size: 0.3, life: 0.75, speed: 3, at: V3(0,1,-2.2), width: 1.8); setTrail(t)
        emitter(dust, size: 0.5, life: 0.7, speed: 2, at: V3(0,0.25,-1.6), width: 2.6); dust.particleImage = KartModel.dot; dust.particleIntensity = 0.5
    }
    static let dot = drawImage(64, 64) { c in c.drawRadialGradient(CGGradient(colorsSpace: nil, colors: [NSColor.white.cgColor, NSColor(white: 1, alpha: 0).cgColor] as CFArray, locations: nil)!, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 31, options: []) }
    func setTrail(_ t: Trail) {
        let img = NSImage(systemSymbolName: t.symbol, accessibilityDescription: nil)!.withSymbolConfiguration(.init(pointSize: 60, weight: .bold).applying(.init(paletteColors: [.white])))!
        trail.particleImage = img; trail.particleColor = rgb(t.colors[0]); trail.particleColorVariation = SCNVector4(0.05, 0.25, 0, 0)
    }
    func setPaint(_ p: Paint) {
        for m in bodyPaint { m.diffuse.contents = rgb(p.body); m.metalness.contents = NSNumber(value: Double(p.metal)); m.roughness.contents = NSNumber(value: p.metal > 0 ? 0.28 : 0.36) }
        for m in accentPaint { m.diffuse.contents = rgb(p.accent) }
    }
    func setGhost() { root.opacity = 0.32; root.castsShadow = false; root.enumerateHierarchy { n, _ in n.castsShadow = false } }

    private func buildKart(_ r: Racer, _ p: Paint) {
        let paint = material(p.body, .paint(p.metal)), accent = material(p.accent, .paint(0)), dark = material(0x3A3350, .plain), chrome = material(0xE8E6F2, .chrome)
        bodyPaint = [paint]; accentPaint = [accent]
        put(body, block(1.9, 0.42, 3.7, 0.2), paint, V3(0,0.55,0)); put(body, block(1.5, 0.2, 3.9, 0.1), dark, V3(0,0.34,0))
        put(body, orb(1, 48), paint, V3(0,0.74,1.35), scale: V3(0.86,0.46,1.12)); put(body, orb(1, 48), accent, V3(0,0.79,1.38), scale: V3(0.24,0.455,1.1))
        put(body, pill(0.17, 2.4), accent, V3(0,0.46,2.4), rot: V3(0,0,.pi/2)); put(body, pill(0.19, 2.3), dark, V3(0,0.5,-1.95), rot: V3(0,0,.pi/2))
        for x: Float in [-1, 1] {
            put(body, orb(1, 40), paint, V3(x*1.02,0.66,-0.1), scale: V3(0.34,0.36,1.2)); put(body, pill(0.06, 1.8), accent, V3(x*1.33,0.72,-0.1), rot: V3(.pi/2,0,0))
            put(body, orb(0.2), material(0xFFF6D8, .glow(1.6)), V3(x*0.52,0.86,2.17), scale: V3(1,1,0.6)); put(body, hoop(0.2, 0.045), chrome, V3(x*0.52,0.86,2.2), rot: V3(.pi/2,0,0))
            put(body, block(0.42, 0.14, 0.1, 0.05), material(0xFF4A5E, .glow(1.2)), V3(x*0.65,0.8,-1.92))
            put(body, rod(0.17, 0.7), chrome, V3(x*0.45,0.9,-2.05), rot: V3(.pi/2 + 0.25,0,0)); put(body, rod(0.14, 0.03), dark, V3(x*0.45,0.987,-2.39), rot: V3(.pi/2 + 0.25,0,0))
            let f = SCNNode(); f.simdPosition = V3(x*0.45,1.0,-2.4); f.simdEulerAngles.x = 0.25; body.addChildNode(f); for (q, c, z) in [(Float(0.2),0xFF6A2A,Float(1.2)),(0.14,0xFFB04A,0.85),(0.07,0xFFF6D0,0.5)] { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = rgb(c); m.blendMode = .add; m.transparency = 0.75; m.writesToDepthBuffer = false; put(f, orb(1, 24), m, V3(0,0,-z*0.8), scale: V3(q,q,z)).castsShadow = false }; f.isHidden = true; flames.append(f)
            put(body, pill(0.06, 0.9), dark, V3(x*0.7,1.35,-1.75), rot: V3(0.25,0,0)); put(body, block(0.08, 0.5, 0.75, 0.04), accent, V3(x*1.16,1.82,-1.9))
        }
        put(body, block(2.3, 0.09, 0.65, 0.045), paint, V3(0,1.8,-1.9), rot: V3(0.12,0,0))          // spoiler
        put(body, block(1.35, 1.25, 0.34, 0.17), accent, V3(0,1.25,-1.12), rot: V3(-0.16,0,0)); put(body, block(1.05, 0.95, 0.36, 0.17), material(r.trim, .plain), V3(0,1.28,-1.08), rot: V3(-0.16,0,0))
        put(body, hoop(0.34, 0.065), dark, V3(0,1.42,0.78), rot: V3(0.5,0,0)); put(body, rod(0.05, 0.7), chrome, V3(0,1.2,1.02), rot: V3(1.0,0,0))
        for (x, z, w) in [(-1.18,1.3,0.48),(1.18,1.3,0.48),(-1.24,-1.28,0.58),(1.24,-1.28,0.58)] as [(Float, Float, Float)] {
            let st = SCNNode(), sp = SCNNode(), W = CGFloat(w); st.simdPosition = V3(x,w,z); body.addChildNode(st); st.addChildNode(sp)
            put(sp, hoop(W*0.7, W*0.3), material(0x2E2940, .rubber), .zero, scale: V3(1,1.45,1), rot: V3(0,0,.pi/2)); put(sp, rod(W*0.62, 0.36), accent, .zero, rot: V3(0,0,.pi/2)); put(sp, rod(W*0.2, 0.46), chrome, .zero, rot: V3(0,0,.pi/2))
            for a in 0..<5 { let t = Float(a)*1.2566; put(sp, rod(0.065, 0.4, 14), dark, V3(0,cos(t)*w*0.4,sin(t)*w*0.4), rot: V3(0,0,.pi/2)) }
            spinners.append(sp); if z > 0 { steerers.append(st) }
        }
    }

    private func buildDriver(_ r: Racer) {
        let f = material(r.fur, .fur), l = material(r.light, .fur), mk = material(r.mark, .fur), tr = material(r.trim, .fur), white = material(0xFFFFFF, .plain), dark = material(0x241C36, .paint(0))
        put(body, orb(0.72), f, V3(0,1.35,-0.3), scale: V3(1,1.1,0.9)); put(body, orb(0.5), l, V3(0,1.35,0.09), scale: V3(1,1.1,0.8))
        for (k, x) in [Float(-1), 1].enumerated() { let a = arms[k]; a.simdPosition = V3(x*0.58,1.68,-0.12); body.addChildNode(a); put(a, pill(0.19, 1.05), f, V3(-x*0.06,-0.14,0.42), rot: V3(1.25,0,x*0.22)); put(a, orb(0.23), r.species == .penguin ? f : l, V3(-x*0.18,-0.26,0.9)) }
        put(body, hoop(0.5, 0.17), tr, V3(0,2.02,-0.25))
        for x: Float in [-0.16, 0.2] { let n = SCNNode(); n.simdPosition = V3(x,2.0,-0.72); body.addChildNode(n); scarf.append(n); put(n, block(0.28,0.08,1.1,0.04), tr, V3(0,0,-0.55)); put(n, block(0.29,0.085,0.14,0.04), l, V3(0,0,-0.95)) }
        head.simdPosition = V3(0,2.85,-0.2); body.addChildNode(head); head.addChildNode(eyes); put(head, orb(1, 56), f, .zero, scale: V3(1.12,0.95,1))
        let frog = r.species == .frog, iris = material([0x2F9C74,0x6B4226,0x5B3A9C,0x2E5A2C,0xB0662A,0x2E3A8C][r.id], .paint(0))
        for x: Float in [-1, 1] {
            let e = frog ? V3(x*0.5,0.84,0.6) : V3(x*0.43,0.08,0.88); if frog { put(head, orb(0.42), f, V3(x*0.5,0.8,0.25)) }
            if r.species == .penguin { put(head, orb(0.5), l, V3(x*0.36,-0.02,0.6), scale: V3(1,1.15,0.72)) }
            let g = SCNNode(); g.simdPosition = e + (r.species == .penguin ? V3(-x*0.05,0,0.09) : .zero); eyes.addChildNode(g)
            put(g, orb(0.21), white, .zero, scale: V3(1,1.22,0.5)); put(g, orb(0.165), iris, V3(0,0,0.05), scale: V3(1,1.2,0.5)); put(g, orb(0.105), dark, V3(0,0,0.1), scale: V3(1,1.25,0.5)); put(g, orb(0.052), material(0xFFFFFF, .glow(0.8)), V3(0.05,0.08,0.15))
            put(head, orb(0.17), material(0xFF8FA4, .fur), V3(x*0.76,-0.24,0.64), scale: V3(1,0.65,0.45))
        }
        if frog { for k in 0...12 { let a = Float(k)/12*1.7 - 0.85; let y = -0.16 - cos(a)*0.2, x = sin(a)*0.62; let z = sqrt(max(0.01, 1 - pow(x/1.12,2) - pow(y/0.95,2))); put(head, orb(0.045, 12), material(r.mark, .plain), V3(x,y,z)) } }
        else if r.species == .penguin { put(head, spike(0.02,0.26,0.6), mk, V3(0,-0.2,1.16), scale: V3(1.15,1,0.6), rot: V3(.pi/2,0,0)) }
        else {
            for x: Float in [-0.17, 0.17] { put(head, orb(0.27), l, V3(x,-0.3,0.82), scale: V3(1,0.8,0.8)) }; put(head, orb(0.1), material(r.species == .bear || r.species == .fox ? 0x3A2630 : 0xE0607A, .paint(0)), V3(0,-0.14,1.04), scale: V3(1.2,0.8,0.7)); put(head, orb(0.12), material(0xC9405A, .plain), V3(0,-0.5,0.92), scale: V3(1,0.8,0.5))
        }
        tail.simdPosition = V3(0,1.2,-1.45); body.addChildNode(tail)
        switch r.species {
        case .kitten:
            for x: Float in [-1, 1] { put(head, spike(0.06,0.42,0.8), f, V3(x*0.66,0.92,0), scale: V3(1,1,0.6), rot: V3(0,0,-x*0.4)); put(head, spike(0.03,0.26,0.55), material(0xFFB9A8, .fur), V3(x*0.66,0.89,0.13), scale: V3(1,1,0.6), rot: V3(0,0,-x*0.4))
                for k in 0..<2 { put(head, pill(0.06,0.42), mk, V3(x*1.04,0.1 - Float(k)*0.24,0.3), rot: V3(.pi/2 - 0.2,x*0.35,0)) } }
            for k in -1...1 { put(head, pill(0.09,0.8 - CGFloat(abs(k))*0.2), mk, V3(Float(k)*0.32,0.42,-0.84 + abs(Float(k))*0.06), rot: V3(0.45,0,0)) }
            put(head, hoop(0.97,0.08), material(0x6B4632, .plain), V3(0,0.4,-0.02), scale: V3(1.08,1,1), rot: V3(-0.22,0,0))
            for x: Float in [-0.32, 0.32] { put(head, hoop(0.26,0.08), material(0xF2C46A, .chrome), V3(x,0.6,0.86), rot: V3(.pi/2 - 0.5,0,0)); put(head, orb(0.25), material(0x6FD8F0, .paint(0.4)), V3(x,0.6,0.85), scale: V3(1,1,0.45), rot: V3(-0.5,0,0)) }
            for i in 0..<9 { let t = Float(i)/8; put(tail, orb(0.23), i == 8 ? l : (i % 2 == 0 ? f : mk), V3(sin(t*3.4)*0.45,t*1.5,-0.5 - sin(t*2.6)*0.5)) }
        case .fox:
            for x: Float in [-1, 1] { put(head, spike(0.04,0.46,1.05), f, V3(x*0.64,1.0,-0.02), scale: V3(1,1,0.55), rot: V3(0,0,-x*0.32)); put(head, spike(0.02,0.2,0.42), mk, V3(x*0.75,1.33,-0.01), scale: V3(1,1,0.62), rot: V3(0,0,-x*0.32)); put(head, spike(0.02,0.26,0.6), l, V3(x*0.63,0.92,0.14), scale: V3(1,1,0.5), rot: V3(0,0,-x*0.32)); put(head, orb(0.48), l, V3(x*0.6,-0.34,0.45), scale: V3(1,0.75,0.9)) }
            for i in 0..<9 { let t = Float(i)/8, s = CGFloat(0.2 + sin(t * .pi*0.86)*0.36); put(tail, orb(s), i > 6 ? l : f, V3(sin(t*2)*0.3,t*1.7,-0.5 - sin(t*2.3)*0.75)) }
            put(head, orb(0.2), material(0xE0506A, .fur), V3(0.72,0.6,0.5), scale: V3(1,1,0.5)); put(head, orb(0.2), material(0x5C7CFA, .fur), V3(0.95,0.38,0.42), scale: V3(1,1,0.5))
        case .bear:
            for x: Float in [-1, 1] { put(head, orb(0.36), f, V3(x*0.78,0.72,0), scale: V3(1,1,0.6)); put(head, orb(0.22), l, V3(x*0.78,0.72,0.14), scale: V3(1,1,0.5)) }
            put(head, spike(0.25,0.6,0.5), tr, V3(0,1.05,-0.05)); put(head, hoop(0.58,0.13), l, V3(0,0.84,-0.05)); put(head, orb(0.26), l, V3(0,1.42,-0.05)); put(tail, orb(0.3), f, V3(0,0.2,-0.3))
        case .bunny:
            for x: Float in [-1, 1] { put(head, pill(0.25,1.6), f, V3(x*0.42,1.45,-0.1), scale: V3(1,1,0.6), rot: V3(-0.2,0,-x*0.18)); put(head, pill(0.14,1.2), mk, V3(x*0.42,1.45,0.02), scale: V3(1,1,0.5), rot: V3(-0.2,0,-x*0.18)) }
            for a in 0..<5 { let t = Float(a)*1.257; put(head, orb(0.15), white, V3(0.75 + cos(t)*0.2,0.68 + sin(t)*0.2,0.42), scale: V3(1,1,0.6)) }; put(head, orb(0.13), tr, V3(0.75,0.68,0.5)); put(tail, orb(0.4), white, V3(0,0.2,-0.4))
        case .frog:
            put(head, rod(0.05,0.4), mk, V3(0,1.1,-0.1)); for x: Float in [-1, 1] { put(head, orb(0.28), material(0xB7E36B, .fur), V3(x*0.26,1.35,-0.1), scale: V3(1,0.32,0.65), rot: V3(0,0,x*0.4)) }
        case .penguin:
            put(head, rod(0.82,0.32), white, V3(0,0.82,-0.05), rot: V3(-0.08,0,0)); put(head, orb(0.92), white, V3(0,1.0,-0.08), scale: V3(1,0.36,1)); put(head, block(1.15,0.07,0.5,0.035), dark, V3(0,0.7,0.82), rot: V3(0.28,0,0)); put(head, hoop(0.83,0.05), material(0xF2C46A, .chrome), V3(0,0.74,-0.03)); put(head, orb(0.15), material(0xF2C46A, .chrome), V3(0,0.88,0.78), scale: V3(1,1,0.5)); put(tail, orb(0.28), f, V3(0,-0.1,-0.35), scale: V3(1,0.5,1.4))
        }
    }

    func animate(speed: Float, steer: Float, time: Float, dt: Float, boosting: Bool, cheer: Float) {
        spin += speed*dt/0.55; for s in spinners { s.simdEulerAngles.x = spin }; for s in steerers { s.simdEulerAngles.y = steer*0.42 }
        head.simdEulerAngles = V3(sin(time*3)*0.03 - (boosting ? 0.1 : 0) - cheer*0.12, steer*0.25, sin(time*2.3)*0.04 - steer*0.1 + cheer*sin(time*8)*0.12)
        tail.simdEulerAngles.z = sin(time*4)*0.22
        let blink = (time*0.31).truncatingRemainder(dividingBy: 1); eyes.simdScale.y = 1; for e in eyes.childNodes { e.simdScale.y = blink > 0.965 ? 0.12 : 1 }
        for (k, a) in arms.enumerated() { a.simdEulerAngles = V3(-cheer*(1.9 + sin(time*9 + Float(k)*2)*0.35), steer*0.18, 0) }
        let k = min(1, abs(speed)/30)
        for (i, s) in scarf.enumerated() { s.simdEulerAngles = V3(-(1-k)*1.2 + sin(time*(6 + 10*k) + Float(i))*0.16, sin(time*8 + Float(i)*2)*0.14, 0) }
        body.simdPosition.y = sin(time*22)*0.015*(0.4 + k) + cheer*abs(sin(time*7))*0.3
        for (i, f) in flames.enumerated() { f.isHidden = !boosting; f.simdScale = V3(1, 1, 0.8 + sin(time*47 + Float(i)*2)*0.22) }
        halo.simdEulerAngles = V3(time*1.3, time*2.4, 0); bubble.simdScale = V3(repeating: 1 + sin(time*5)*0.025)
    }
}
