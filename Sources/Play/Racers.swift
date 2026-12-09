import SceneKit

enum Species { case kitten, bear, bunny, frog, fox, penguin }

struct Racer: Identifiable {
    let id: Int, name: String, blurb: String, species: Species
    let fur: Int, light: Int, mark: Int, trim: Int, paint: Int
    let speed: Float, accel: Float, handling: Float, price: Int
    static let all = [
        Racer(id: 0, name: "Clementine", blurb: "A balanced all-rounder.", species: .kitten, fur: 0xFFC79A, light: 0xFFF6EA, mark: 0xF5A876, trim: 0x9FDCD0, paint: 0, speed: 1, accel: 1, handling: 1, price: 0),
        Racer(id: 1, name: "Biscuit", blurb: "High top speed, slow pick-up.", species: .bear, fur: 0xD9B596, light: 0xFFF3E2, mark: 0xA88470, trim: 0xF5A3B0, paint: 1, speed: 1.03, accel: 0.84, handling: 0.94, price: 0),
        Racer(id: 2, name: "Juniper", blurb: "The quickest pick-up, with a lower top speed.", species: .bunny, fur: 0xD6C8F7, light: 0xFBF7FF, mark: 0xFFD3E2, trim: 0xFFD98F, paint: 2, speed: 0.985, accel: 1.35, handling: 1.02, price: 300),
        Racer(id: 3, name: "Pip", blurb: "The best handling.", species: .frog, fur: 0xAEE0AA, light: 0xF3FBDD, mark: 0x7DB884, trim: 0xFFB9A3, paint: 3, speed: 0.99, accel: 1.05, handling: 1.15, price: 500),
        Racer(id: 4, name: "Maple", blurb: "Above average at everything.", species: .fox, fur: 0xF7A88E, light: 0xFFF7EF, mark: 0xA8727C, trim: 0xAFC0FA, paint: 5, speed: 1.02, accel: 1.1, handling: 1.04, price: 900),
        Racer(id: 5, name: "Captain Plum", blurb: "The highest top speed.", species: .penguin, fur: 0xA193D2, light: 0xFFFFFF, mark: 0xFFC885, trim: 0xFFE6A3, paint: 6, speed: 1.045, accel: 1.0, handling: 1.02, price: 1400),
    ]
}
struct Paint: Identifiable {
    let id: Int, name: String, body: Int, accent: Int, metal: CGFloat, price: Int
    static let all = [
        Paint(id: 0, name: "Rose Pink", body: 0xFF7FAE, accent: 0xFFF4EA, metal: 0, price: 0), Paint(id: 1, name: "Amber", body: 0xFFC23E, accent: 0x7C4A2E, metal: 0, price: 0),
        Paint(id: 2, name: "Sky Blue", body: 0x4FB8F0, accent: 0xFFF4EA, metal: 0, price: 120), Paint(id: 3, name: "Lavender", body: 0xA98BFF, accent: 0xFFE27A, metal: 0, price: 120),
        Paint(id: 4, name: "Mint Chrome", body: 0x7FE8C8, accent: 0x2E5A66, metal: 0.85, price: 350), Paint(id: 5, name: "Vermilion", body: 0xF0563A, accent: 0x3A2A44, metal: 0.3, price: 250),
        Paint(id: 6, name: "Midnight Plum", body: 0x4A3A8C, accent: 0xFF9BD8, metal: 0.6, price: 450), Paint(id: 7, name: "Champagne Gold", body: 0xF2C46A, accent: 0xFFFFFF, metal: 1, price: 900),
    ]
}
struct Trail: Identifiable {
    let id: Int, name: String, symbol: String, colors: [Int], price: Int
    static let all = [
        Trail(id: 0, name: "Stardust", symbol: "star.fill", colors: [0xFFD25E,0xFFF3B8], price: 0), Trail(id: 1, name: "Hearts", symbol: "heart.fill", colors: [0xFF6F9C,0xFFC0D8], price: 200),
        Trail(id: 2, name: "Autumn Leaves", symbol: "leaf.fill", colors: [0xFF8A3D,0xFFC94F], price: 300), Trail(id: 3, name: "Snowfall", symbol: "snowflake", colors: [0xBDEBFF,0xFFFFFF], price: 400),
        Trail(id: 4, name: "Balloons", symbol: "balloon.fill", colors: [0xC9A0FF,0x7CE8FF], price: 700),
    ]
}

// MARK: Materials and shape helpers for the karts

enum Finish { case fur, paint(CGFloat), plain, rubber, glow(CGFloat), chrome }
func material(_ h: Int, _ f: Finish) -> SCNMaterial {
    let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = rgb(h); m.metalness.contents = NSNumber(value: 0)
    func rough(_ v: Double) { m.roughness.contents = NSNumber(value: v) }
    switch f {
    case .fur: rough(0.92)  // a velvety edge, so the cast looks like plush toys
        m.shaderModifiers = [.fragment: "#pragma body\nfloat kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.4); _output.color.rgb+=(_surface.diffuse.rgb*.8+.2)*float3(1.,.96,.9)*kr*.42;"]
    case .paint(let metal): rough(metal > 0 ? 0.28 : 0.36); m.metalness.contents = NSNumber(value: Double(metal)); m.clearCoat.contents = NSNumber(value: 1); m.clearCoatRoughness.contents = NSNumber(value: 0.05); edgeLight(m, 0.3)
    case .plain: rough(0.55); edgeLight(m, 0.22)
    case .rubber: rough(0.8)
    case .chrome: rough(0.12); m.metalness.contents = NSNumber(value: 1)
    case .glow(let k): m.emission.contents = rgb(h); m.emission.intensity = k
    }
    return m
}
/// A soft edge of warm light, so karts, coins and gifts stand out from any background.
func edgeLight(_ m: SCNMaterial, _ k: Float) { m.shaderModifiers = [.fragment: "#pragma body\nfloat kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.6); _output.color.rgb+=(_surface.diffuse.rgb*.6+.4)*float3(1.,.95,.86)*kr*\(k);"] }
private func makeMaterial(_ h: Int, _ f: Finish) -> SCNMaterial { material(h, f) }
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
    let root = SCNNode(), body = SCNNode(), driver = SCNNode(), head = SCNNode(), bubble: SCNNode, halo: SCNNode
    private let tail = SCNNode(), eyes = SCNNode(), arms = [SCNNode(), SCNNode()]
    private var scarf: [SCNNode] = []
    var spinners: [(node: SCNNode, radius: Float)] = [], steerers: [SCNNode] = [], flames: [SCNNode] = []
    var bodyPaint: [SCNMaterial] = [], accentPaint: [SCNMaterial] = [], glowPaint: [SCNMaterial] = [], under: SCNMaterial?
    /// The kart's own moving part: time, speed, boosting, seconds since last time.
    var quirk: (Float, Float, Bool, Float) -> Void = { _, _, _, _ in }
    let sparks = SCNParticleSystem(), trail = SCNParticleSystem(), dust = SCNParticleSystem(), wake = SCNParticleSystem(), splash = SCNParticleSystem()
    private let smiling = SCNNode(), frowning = SCNNode(), open = SCNNode(), glad = SCNNode()
    private var spin: Float = 0
    let racer: Racer, chassis: Chassis

    init(_ r: Racer, paint: Paint? = nil, trail t: Trail = Trail.all[0], chassis c: Chassis = Chassis.all[0]) {
        racer = r; chassis = c; bubble = SCNNode(geometry: orb(2.7, 48)); halo = SCNNode(); root.addChildNode(body); body.addChildNode(driver)
        buildKart(r, paint ?? Paint.all[r.paint], c); buildDriver(r); fuse(root)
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
        emitter(wake, size: 0.15, life: 1.3, speed: 2.6, at: V3(0,0.2,-1.7), width: 2.8); wake.spreadingAngle = 75; wake.emittingDirection = SCNVector3(0,1,-0.5); wake.acceleration = SCNVector3(0,-1.6,0)
        emitter(splash, size: 0.16, life: 0.6, speed: 7.5, at: V3(0,0.15,0.2), width: 3); splash.particleImage = KartModel.dot; splash.spreadingAngle = 58; splash.emittingDirection = SCNVector3(0,1,0.25); splash.acceleration = SCNVector3(0,-19,0); splash.particleColor = rgb(0xFFF1EA)
    }
    static let petal = drawImage(32, 32) { c in c.setFillColor(.white); c.addEllipse(in: CGRect(x: 8, y: 2, width: 16, height: 28)); c.fillPath() }
    func setWake(_ t: Theme) {
        wake.particleImage = t.id == 0 || t.id == 2 ? KartModel.petal : KartModel.dot; wake.particleColor = rgb([0xFFC4D8, 0xFFFFFF, 0xF2B8E2, 0xFFFFFF, t.accent2][t.id]); wake.particleColorVariation = SCNVector4(0.02, 0.2, 0, 0)
        wake.particleSize = [0.13, 0.1, 0.13, 0.2, 0.1][t.id]; wake.blendMode = t.id == 4 ? .additive : .alpha; wake.particleIntensity = t.id == 2 ? 0.75 : 1
    }
    static let dot = drawImage(64, 64) { c in c.drawRadialGradient(CGGradient(colorsSpace: nil, colors: [NSColor.white.cgColor, NSColor(white: 1, alpha: 0).cgColor] as CFArray, locations: nil)!, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 31, options: []) }
    func setTrail(_ t: Trail) {
        let img = NSImage(systemSymbolName: t.symbol, accessibilityDescription: nil)!.withSymbolConfiguration(.init(pointSize: 60, weight: .bold).applying(.init(paletteColors: [.white])))!
        trail.particleImage = img; trail.particleColor = rgb(t.colors[0]); trail.particleColorVariation = SCNVector4(0.05, 0.25, 0, 0)
    }
    func setPaint(_ p: Paint) {
        for m in bodyPaint { m.diffuse.contents = rgb(p.body); m.metalness.contents = NSNumber(value: Double(p.metal)); m.roughness.contents = NSNumber(value: p.metal > 0 ? 0.28 : 0.36) }
        for m in accentPaint { m.diffuse.contents = rgb(p.accent) }; for m in glowPaint { m.diffuse.contents = rgb(p.accent); m.emission.contents = rgb(p.accent) }; under?.multiply.contents = rgb(p.accent)
    }
    /// One material per colour and finish, so everything that looks the same can be drawn together.
    private var made: [String: SCNMaterial] = [:]
    func material(_ h: Int, _ f: Finish) -> SCNMaterial { let k = "\(h) \(f)"; if let m = made[k] { return m }; let m = makeMaterial(h, f); made[k] = m; return m }
    /// One shape with one piece per material. SceneKit's own merge copies the materials, and then a kart can't be repainted.
    private func merged(_ parts: [SCNNode]) -> SCNNode {
        var m = Mesh(), lists: [(SCNMaterial, [UInt32])] = []
        for q in parts { let g = q.geometry!, from = m.i.count, p0 = m.p.count; m.add(g); let t = q.simdTransform, it = simd_float3x3(V3(t.columns.0.x, t.columns.0.y, t.columns.0.z), V3(t.columns.1.x, t.columns.1.y, t.columns.1.z), V3(t.columns.2.x, t.columns.2.y, t.columns.2.z)).inverse.transpose
            for k in p0..<m.p.count { let w = t*V4(m.p[k], 1); m.p[k] = V3(w.x, w.y, w.z); m.n[k] = simd_normalize(it*m.n[k]) }
            let mat = g.materials[0], tri = Array(m.i[from...]); if let i = lists.firstIndex(where: { $0.0 === mat }) { lists[i].1 += tri } else { lists.append((mat, tri)) } }
        func source(_ a: [V3], _ s: SCNGeometrySource.Semantic) -> SCNGeometrySource { SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: s, vectorCount: a.count, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<V3>.stride) }
        let g = SCNGeometry(sources: [source(m.p, .vertex), source(m.n, .normal)], elements: lists.map { SCNGeometryElement(indices: $0.1, primitiveType: .triangles) }); g.materials = lists.map(\.0); return SCNNode(geometry: g)
    }
    /// Melts the fixed parts under each moving node into one shape. Six karts are on screen at once, and each part used to be drawn on its own, twice.
    private func fuse(_ n: SCNNode) {
        let fixed = n.childNodes.filter { $0.geometry != nil && $0.childNodes.isEmpty && $0.castsShadow }, moving = n.childNodes.filter { c in !fixed.contains { $0 === c } }
        moving.forEach(fuse); guard fixed.count > 1 else { return }
        n.addChildNode(merged(fixed)); fixed.forEach { $0.removeFromParentNode() }
    }
    private var dissolving: [SCNMaterial] = []
    /// Lets this kart break up into nothing. Only rivals need it, for when they sit right in front of the camera.
    func dissolvable() {
        var seen = Set<ObjectIdentifier>(); root.enumerateHierarchy { n, _ in for m in n.geometry?.materials ?? [] where m.blendMode != .add && n !== self.bubble && seen.insert(ObjectIdentifier(m)).inserted { self.dissolving.append(m) } }
        for m in dissolving { let old = (m.shaderModifiers?[.fragment] ?? "").replacingOccurrences(of: "#pragma body\n", with: ""); var s = m.shaderModifiers ?? [:]
            s[.fragment] = "#pragma arguments\nfloat kfade;\n#pragma body\nif (kfade < .999) { float kn = fract(52.9829189*fract(dot(floor(in.fragmentPosition.xy), float2(.06711056, .00583715)))); if (kn > kfade) discard_fragment(); }\n" + old; m.shaderModifiers = s; m.setValue(Float(1), forKey: "kfade") }
    }
    func dissolve(_ k: Float) { root.isHidden = k < 0.02; bubble.opacity = CGFloat(k); for m in dissolving { m.setValue(k, forKey: "kfade") } }
    func setGhost() { root.opacity = 0.32; root.castsShadow = false; root.enumerateHierarchy { n, _ in n.castsShadow = false } }

    private func buildDriver(_ r: Racer) {
        let f = material(r.fur, .fur), l = material(r.light, .fur), mk = material(r.mark, .fur), tr = material(r.trim, .fur), white = material(0xFFFFFF, .plain), dark = material(0x4A3852, .plain), soft = material(0xFFE3A8, .plain)
        put(driver, orb(0.72), f, V3(0,1.35,-0.3), scale: V3(1,1.1,0.9)); put(driver, orb(0.5), l, V3(0,1.35,0.09), scale: V3(1,1.1,0.8))
        for (k, x) in [Float(-1), 1].enumerated() { let a = arms[k]; a.simdPosition = V3(x*0.58,1.68,-0.12); driver.addChildNode(a); put(a, pill(0.19, 1.05), f, V3(-x*0.06,-0.14,0.42), rot: V3(1.25,0,x*0.22)); put(a, orb(0.23), r.species == .penguin ? f : l, V3(-x*0.18,-0.26,0.9)) }
        put(driver, hoop(0.5, 0.17), tr, V3(0,2.02,-0.25))
        for x: Float in [-0.16, 0.2] { let n = SCNNode(); n.simdPosition = V3(x,2.0,-0.72); driver.addChildNode(n); scarf.append(n); put(n, block(0.28,0.08,1.1,0.04), tr, V3(0,0,-0.55)) }
        head.simdPosition = V3(0,2.85,-0.2); driver.addChildNode(head); head.addChildNode(eyes); put(head, orb(1, 56), f, .zero, scale: V3(1.12,0.95,1))
        let frog = r.species == .frog
        for x: Float in [-1, 1] {
            let e = frog ? V3(x*0.52,0.84,0.6) : V3(x*0.5,-0.02,0.86); if frog { put(head, orb(0.42), f, V3(x*0.5,0.8,0.25)) }
            if r.species == .penguin { put(head, orb(0.5), l, V3(x*0.36,-0.02,0.6), scale: V3(1,1.15,0.72)) }
            let g = SCNNode(); g.simdPosition = e + (r.species == .penguin ? V3(-x*0.05,0,0.09) : .zero); eyes.addChildNode(g)
            put(g, orb(0.125), dark, V3(0,0,0.04), scale: V3(1,1.25,0.5)) // one soft dot
            var h = Mesh(); h.rope((0...8).map { let a = Float($0)/4 - 1; return V3(a*0.15, 0.08 - a*a*0.15, 0.07 - a*a*0.03) }, [0.036], V3(1,1,1), seg: 7); put(glad, h.geometry([dark]), dark, g.simdPosition) // and a happy, closed one
            put(head, orb(0.17), material(0xFFB3BE, .fur), V3(x*0.8,-0.3,0.62), scale: V3(1,0.68,0.35))
        }
        // A small smile that follows the curve of the face
        for n in [smiling, frowning, open, glad] { head.addChildNode(n) }; frowning.isHidden = true; open.isHidden = true; glad.isHidden = true
        func smile(_ half: Float, _ y: Float, _ dip: Float, out: Float = 0.01) {
            curve(smiling, half, y, dip, out); curve(frowning, half*0.85, y - dip*1.1, -dip*0.8, out)
            let v = y - dip*0.7, z = sqrt(max(0.01, 1 - pow(v/0.95, 2))) + out; put(open, orb(1), material(0x9C3F5C, .plain), V3(0, v, z - 0.02), scale: V3(half*0.72, half*0.72, 0.05)); put(open, orb(1), material(0xFF9AA8, .plain), V3(0, v - half*0.3, z + 0.008), scale: V3(half*0.45, half*0.3, 0.04))
        }
        func curve(_ n: SCNNode, _ half: Float, _ y: Float, _ dip: Float, _ out: Float) {
            var m = Mesh(); m.rope((0...12).map { let a = Float($0)/6 - 1, x = a*half, v = y - (1 - a*a)*dip; return V3(x, v, sqrt(max(0.01, 1 - pow(x/1.12, 2) - pow(v/0.95, 2))) + out) }, [0.028], V3(1,1,1), seg: 8)
            put(n, m.geometry([dark]), dark, .zero)
        }
        if frog { smile(0.34, -0.12, 0.13) }
        else if r.species == .penguin { put(head, orb(0.2), mk, V3(0,-0.2,1.0), scale: V3(1.15,0.62,0.95)) }
        else { put(head, orb(0.4), l, V3(0,-0.36,0.72), scale: V3(1.05,0.66,0.72)); put(head, orb(0.075), r.species == .bear || r.species == .fox ? dark : material(0xF08C9C, .plain), V3(0,-0.21,0.99), scale: V3(1.3,0.85,0.7)); smile(0.13, -0.36, 0.06, out: 0.125) }
        tail.simdPosition = KartModel.tailRoom[chassis.id].0; tail.simdScale = KartModel.tailRoom[chassis.id].1; driver.addChildNode(tail)
        switch r.species {
        case .kitten:
            for x: Float in [-1, 1] { put(head, spike(0.06,0.42,0.8), f, V3(x*0.66,0.92,0), scale: V3(1,1,0.6), rot: V3(0,0,-x*0.4)); put(head, spike(0.03,0.26,0.55), material(0xFFDCD0, .fur), V3(x*0.66,0.89,0.13), scale: V3(1,1,0.6), rot: V3(0,0,-x*0.4)) }
            put(head, hoop(0.97,0.07), l, V3(0,0.4,-0.02), scale: V3(1.08,1,1), rot: V3(-0.22,0,0))
            for x: Float in [-0.32, 0.32] { put(head, hoop(0.25,0.075), soft, V3(x,0.6,0.86), rot: V3(.pi/2 - 0.5,0,0)); put(head, orb(0.24), material(0xB8E8F0, .paint(0)), V3(x,0.6,0.85), scale: V3(1,1,0.45), rot: V3(-0.5,0,0)) }
            for i in 0..<9 { let t = Float(i)/8; put(tail, orb(0.23), i == 8 ? l : f, V3(sin(t*3.4)*0.45,t*1.5,-0.5 - sin(t*2.6)*0.5)) }
        case .fox:
            for x: Float in [-1, 1] { put(head, spike(0.04,0.46,1.05), f, V3(x*0.64,1.0,-0.02), scale: V3(1,1,0.55), rot: V3(0,0,-x*0.32)); put(head, spike(0.02,0.2,0.42), mk, V3(x*0.75,1.33,-0.01), scale: V3(1,1,0.62), rot: V3(0,0,-x*0.32)); put(head, spike(0.02,0.26,0.6), l, V3(x*0.63,0.92,0.14), scale: V3(1,1,0.5), rot: V3(0,0,-x*0.32)); put(head, orb(0.48), l, V3(x*0.6,-0.34,0.45), scale: V3(1,0.75,0.9)) }
            for i in 0..<9 { let t = Float(i)/8, s = CGFloat(0.2 + sin(t * .pi*0.86)*0.36); put(tail, orb(s), i > 6 ? l : f, V3(sin(t*2)*0.3,t*1.7,-0.5 - sin(t*2.3)*0.75)) }
        case .bear:
            for x: Float in [-1, 1] { put(head, orb(0.36), f, V3(x*0.78,0.72,0), scale: V3(1,1,0.6)); put(head, orb(0.22), l, V3(x*0.78,0.72,0.14), scale: V3(1,1,0.5)) }
            put(head, spike(0.25,0.6,0.5), tr, V3(0,1.05,-0.05)); put(head, hoop(0.58,0.13), l, V3(0,0.84,-0.05)); put(head, orb(0.26), l, V3(0,1.42,-0.05)); put(tail, orb(0.3), f, V3(0,0.2,-0.3))
        case .bunny:
            for x: Float in [-1, 1] { put(head, pill(0.25,1.6), f, V3(x*0.42,1.45,-0.1), scale: V3(1,1,0.6), rot: V3(-0.2,0,-x*0.18)); put(head, pill(0.14,1.2), mk, V3(x*0.42,1.45,0.02), scale: V3(1,1,0.5), rot: V3(-0.2,0,-x*0.18)) }
            for a in 0..<5 { let t = Float(a)*1.257; put(head, orb(0.15), white, V3(0.75 + cos(t)*0.2,0.68 + sin(t)*0.2,0.42), scale: V3(1,1,0.6)) }; put(head, orb(0.13), tr, V3(0.75,0.68,0.5)); put(tail, orb(0.4), white, V3(0,0.2,-0.4))
        case .frog:
            put(head, rod(0.05,0.4), mk, V3(0,1.1,-0.1)); for x: Float in [-1, 1] { put(head, orb(0.28), material(0xD2EFA6, .fur), V3(x*0.26,1.35,-0.1), scale: V3(1,0.32,0.65), rot: V3(0,0,x*0.4)) }
        case .penguin:
            put(head, rod(0.82,0.32), white, V3(0,0.82,-0.05), rot: V3(-0.08,0,0)); put(head, orb(0.92), white, V3(0,1.0,-0.08), scale: V3(1,0.36,1)); put(head, block(1.15,0.07,0.5,0.035), material(0x7D6FB0, .plain), V3(0,0.7,0.82), rot: V3(0.28,0,0)); put(head, hoop(0.83,0.05), soft, V3(0,0.74,-0.03)); put(head, orb(0.15), soft, V3(0,0.88,0.78), scale: V3(1,1,0.5)); put(tail, orb(0.28), f, V3(0,-0.1,-0.35), scale: V3(1,0.5,1.4))
        }
    }

    func animate(speed: Float, steer: Float, time: Float, dt: Float, boosting: Bool, cheer: Float, sulk: Float = 0, gaze: Float = 0, shock: Bool = false) {
        let joy = cheer > 0.45 && sulk < 0.3, sad = sulk > 0.4; glad.isHidden = !joy; eyes.isHidden = joy; open.isHidden = !(joy || shock); frowning.isHidden = !sad || shock; smiling.isHidden = joy || shock || sad
        spin += speed*dt; for s in spinners { s.node.simdEulerAngles.x = (spin/s.radius).truncatingRemainder(dividingBy: 2 * .pi) }; for s in steerers { s.simdEulerAngles.y = steer*0.42 }
        head.simdEulerAngles = V3(sin(time*3)*0.03 - (boosting ? 0.1 : 0) - cheer*0.12 + sulk*0.34, steer*0.25 + gaze*(1 - sulk) + sulk*sin(time*1.1)*0.16, sin(time*2.3)*0.04 - steer*0.1 + cheer*sin(time*8)*0.12)
        tail.simdEulerAngles.z = sin(time*4)*0.22
        let blink = (time*0.31).truncatingRemainder(dividingBy: 1); eyes.simdScale.y = 1; for e in eyes.childNodes { e.simdScale.y = blink > 0.965 || (blink > 0.9 && blink < 0.925) ? 0.12 : shock ? 1.25 : 1 - sulk*0.45 }
        for (k, a) in arms.enumerated() { a.simdOrientation = simd_quatf(angle: (k == 0 ? 1 : -1)*cheer*0.95, axis: V3(0,0,1))*simd_quatf(angle: steer*0.18, axis: V3(0,1,0))*simd_quatf(angle: -cheer*(1.15 + sin(time*9 + Float(k)*2)*0.3), axis: V3(1,0,0)) } // up and out, clear of the head
        let k = min(1, abs(speed)/30)
        for (i, s) in scarf.enumerated() { s.simdEulerAngles = V3(-(1-k)*1.2 + sin(time*(6 + 10*k) + Float(i))*0.16, sin(time*8 + Float(i)*2)*0.14, 0) }
        body.simdPosition.y = sin(time*22)*0.015*(0.4 + k) + cheer*abs(sin(time*7))*0.3 - sulk*0.05
        quirk(time, speed, boosting, dt)
        for (i, f) in flames.enumerated() { f.isHidden = !boosting; f.simdScale = V3(1, 1, 0.8 + sin(time*47 + Float(i)*2)*0.22) }
        halo.simdEulerAngles = V3(time*1.3, time*2.4, 0); bubble.simdScale = V3(repeating: 1 + sin(time*5)*0.025)
    }
}

extension Mesh {
    /// The same shape as one of SceneKit's built-in ones, as plain triangles. SceneKit only works out its own when it draws them.
    mutating func add(_ g: SCNGeometry) {
        let w = V3(1,1,1), arc = 7
        switch g {
        case let s as SCNSphere: ball(.zero, Float(s.radius), w, seg: s.segmentCount)
        case let c as SCNCylinder: let r = Float(c.radius), h = Float(c.height)/2; spin([(0,-h),(r,-h),(r,h),(0,h)], w, seg: c.radialSegmentCount)
        case let c as SCNCone: let a = Float(c.topRadius), b = Float(c.bottomRadius), h = Float(c.height)/2; spin([(0,-h),(b,-h),(a,h),(0,h)], w, seg: c.radialSegmentCount)
        case let c as SCNCapsule: let r = Float(c.capRadius), h = Float(c.height)/2 - r; spin((0...arc).map { let a = (Float($0)/Float(arc) - 1) * .pi/2; return (cos(a)*r, sin(a)*r - h) } + (0...arc).map { let a = Float($0)/Float(arc) * .pi/2; return (cos(a)*r, sin(a)*r + h) }, w, seg: 24, smoothRings: true)
        case let t as SCNTorus: let R = Float(t.ringRadius), r = Float(t.pipeRadius), n = t.ringSegmentCount, k = t.pipeSegmentCount, b0 = UInt32(p.count)
            for a in 0...n { let u = Float(a % n)/Float(n)*2 * .pi, d = V3(sin(u),0,cos(u)); for b in 0...k { let v = Float(b % k)/Float(k)*2 * .pi, o = d*cos(v) + V3(0,sin(v),0); vertex(d*R + o*r, o, w) } }
            for a in 0..<UInt32(n) { for b in 0..<UInt32(k) { let x = b0 + a*UInt32(k+1) + b, y = x + UInt32(k+1); i += [x,y,x+1,x+1,y,y+1] } }
        case let b as SCNBox: box(.zero, V3(Float(b.width), Float(b.height), Float(b.length)), w, round: Float(b.chamferRadius))
        default: // one of our own meshes, which always has 32-bit triangles and a full set of points
            let base = UInt32(p.count); for (s, normal) in [(g.sources(for: .vertex)[0], false), (g.sources(for: .normal)[0], true)] { s.data.withUnsafeBytes { b in for k in 0..<s.vectorCount { let v = b.loadUnaligned(fromByteOffset: s.dataOffset + k*s.dataStride, as: V3.self); if normal { n.append(v) } else { p.append(v); c.append(V4(1,1,1,1)); t.append(.zero) } } } }
            g.elements[0].data.withUnsafeBytes { b in i += (0..<g.elements[0].primitiveCount*3).map { base + b.loadUnaligned(fromByteOffset: $0*4, as: UInt32.self) } }
        }
    }
}
