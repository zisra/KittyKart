import SceneKit

enum Species { case kitty, purin, melody, keroppi, kuromi, sam }

struct Racer: Identifiable {
    let id: Int, name: String, blurb: String, species: Species
    let fur: Int, light: Int, mark: Int, trim: Int, paint: Int
    let price: Int   // every racer drives exactly the same: who you pick is only about who you like
    let tint: Int, tint2: Int   // the logo and menus, while this racer is chosen
    static let all = [
        Racer(id: 0, name: "Hello Kitty", blurb: "Cheerful, kind and always waving to the crowd.", species: .kitty, fur: 0xFFFDF8, light: 0xFFFFFF, mark: 0xFF7DBA, trim: 0xFF7DBA, paint: 0, price: 0, tint: 0xFF6F9C, tint2: 0xFFC36B),
        Racer(id: 1, name: "Pompompurin", blurb: "A sleepy golden pup who loves pudding.", species: .purin, fur: 0xFFE07D, light: 0xFFF6D6, mark: 0x7A4B3A, trim: 0x7A4B3A, paint: 1, price: 0, tint: 0xF0982E, tint2: 0xFFE07D),
        Racer(id: 2, name: "My Melody", blurb: "Sweet and polite, with her pink hood up.", species: .melody, fur: 0xFF9AC6, light: 0xFFFFFF, mark: 0xFFD452, trim: 0xFFC7DF, paint: 3, price: 300, tint: 0xFF86C8, tint2: 0xFFE08A),
        Racer(id: 3, name: "Keroppi", blurb: "A frog from Donut Pond who never sits still.", species: .keroppi, fur: 0x9BE068, light: 0xFFFDF5, mark: 0xF24B64, trim: 0xF24B64, paint: 4, price: 500, tint: 0x45B86A, tint2: 0xC4F07A),
        Racer(id: 4, name: "Kuromi", blurb: "A mischievous rival with a skull on her hood.", species: .kuromi, fur: 0x342E46, light: 0xFFFDFB, mark: 0xFF7EB6, trim: 0xC79CFF, paint: 6, price: 900, tint: 0xA97BF5, tint2: 0xFF9BD0),
        Racer(id: 5, name: "Tuxedosam", blurb: "A dapper penguin in a bow tie.", species: .sam, fur: 0x7CC4F2, light: 0xFFFFFF, mark: 0xFFC44D, trim: 0xFF6B8B, paint: 2, price: 1400, tint: 0x3FA9F0, tint2: 0x9CEBFF),
    ]
}
struct Paint: Identifiable {
    let id: Int, name: String, body: Int, accent: Int, metal: CGFloat, price: Int
    static let all = [
        Paint(id: 0, name: "Rose Pink", body: 0xFF7DBA, accent: 0xFFF6FA, metal: 0, price: 0), Paint(id: 1, name: "Amber", body: 0xFFC442, accent: 0x7A4B3A, metal: 0, price: 0),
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
        Trail(id: 4, name: "Balloons", symbol: "balloon.fill", colors: [0xC9A0FF,0x7CE8FF], price: 700), Trail(id: 5, name: "Ribbons", symbol: "bow", colors: [0xFF7DBA,0xFFD0E8], price: 500),
    ]
}

// MARK: Materials and shape helpers for the karts

enum Finish { case fur, paint(CGFloat), plain, rubber, glow(CGFloat), chrome }
func material(_ h: Int, _ f: Finish) -> SCNMaterial {
    let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = rgb(h); m.metalness.contents = NSNumber(value: 0)
    func rough(_ v: Double) { m.roughness.contents = NSNumber(value: v) }
    switch f {
    case .fur: rough(0.92)  // a velvety edge, so the cast looks like plush toys
        m.shaderModifiers = Toon.felt("float kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.4); _output.color.rgb+=(_surface.diffuse.rgb*.8+.2)*float3(1.,.96,.9)*kr*.42*krim;"); _ = Toon.register(m, .plush)
    case .paint(let metal): rough(metal > 0 ? 0.28 : 0.36); m.metalness.contents = NSNumber(value: Double(metal)); m.clearCoat.contents = NSNumber(value: 1); m.clearCoatRoughness.contents = NSNumber(value: 0.05); edgeLight(m, 0.3)
    case .plain: rough(0.55); edgeLight(m, 0.22)
    case .rubber: rough(0.8); m.shaderModifiers = Toon.modifiers(); _ = Toon.register(m, .rubber)
    case .chrome: rough(0.12); m.metalness.contents = NSNumber(value: 1)
    case .glow(let k): m.emission.contents = rgb(h); m.emission.intensity = k
    }
    return m
}
/// A soft edge of warm light, so karts, coins and gifts stand out from any background.
func edgeLight(_ m: SCNMaterial, _ k: Float, _ s: Toon.Surface = .hard) { m.shaderModifiers = Toon.modifiers("float kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.6); _output.color.rgb+=(_surface.diffuse.rgb*.6+.4)*float3(1.,.95,.86)*kr*\(k)*krim;"); _ = Toon.register(m, s) }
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
/// A soft tube through points, made of round pieces so it melts into one shape with whatever it touches (see `Blend`).
func limb(_ parent: SCNNode, _ m: SCNMaterial, _ pts: [V3], _ radii: [Float]) {
    for (k, p) in pts.enumerated() { put(parent, orb(CGFloat(radii[k])), m, p) }
    for k in 0..<(pts.count - 1) { let ra = radii[k], rb = radii[k+1], big = ra >= rb ? pts[k] : pts[k+1], small = ra >= rb ? pts[k+1] : pts[k], d = small - big, L = simd_length(d)
        guard L > 0.01, abs(ra - rb) < L else { continue }
        put(parent, spike(CGFloat(min(ra, rb)), CGFloat(max(ra, rb)), CGFloat(L)), m, (pts[k] + pts[k+1])/2).simdOrientation = simd_quatf(from: V3(0,1,0), to: d/L) }
}

/// The kart and its driver. Models face +Z.
final class KartModel {
    let root = SCNNode(), body = SCNNode(), driver = SCNNode(), head = SCNNode(), bubble: SCNNode, halo: SCNNode
    private let tail = SCNNode(), eyes = SCNNode(), arms = [SCNNode(), SCNNode()]
    private var scarf: [SCNNode] = []
    var spinners: [(node: SCNNode, radius: Float, pitch: Float)] = [], steerers: [SCNNode] = [], flames: [SCNNode] = []
    var bodyPaint: [SCNMaterial] = [], accentPaint: [SCNMaterial] = [], glowPaint: [SCNMaterial] = [], under: SCNMaterial?
    /// The kart's own moving part: time, speed, boosting, seconds since last time.
    var quirk: (Float, Float, Bool, Float) -> Void = { _, _, _, _ in }
    let sparks = SCNParticleSystem(), trail = SCNParticleSystem(), dust = SCNParticleSystem(), wake = SCNParticleSystem(), splash = SCNParticleSystem()
    private let smiling = SCNNode(), frowning = SCNNode(), open = SCNNode(), glad = SCNNode()
    private var turned: [Float] = []
    var sway: Float = 0   // a kart's own roll, such as a boat's, added to the lean into a turn
    /// How long a drawn frame lasts. The game sets it every frame; physics may take several steps within one.
    static var frame: Float = 1/60
    /// Springy parts: floppy ears, a bow, the charm. Each swings about the way it was built, pushed by speeding up, turning and bumps.
    private struct Wobble { let node: SCNNode, rest: simd_quatf, gain: Float; var a = V2.zero, v = V2.zero }
    private var wobbles: [Wobble] = [], lastSpeed: Float = 0, lastLift: Float = 0
    private let charm = SCNNode()
    private func wobble(_ n: SCNNode, gain: Float = 1) { wobbles.append(Wobble(node: n, rest: n.simdOrientation, gain: gain)) }
    private func hinge(_ parent: SCNNode, at p: V3, gain: Float, _ f: (SCNNode) -> Void) { let n = SCNNode(); n.simdPosition = p; parent.addChildNode(n); f(n); wobble(n, gain: gain) }
    /// How each racer celebrates: arms out and up, how they swing, hops, and a sway. Index 0 is the left arm.
    private struct Party { var out: (Float, Float), up: (Float, Float), swing: (Float, Float), rate: Float = 9, flap: Float = 0, hop: Float = 0.3, hopRate: Float = 7, sway: Float = 0 }
    private var party: Party {
        switch racer.species {
        case .kitty: return Party(out: (0.95, 0.95), up: (1.15, 1.15), swing: (0.3, 0.3)) // both paws waving
        case .purin: return Party(out: (0.6, 0.6), up: (1, 1), swing: (0.15, 0.15), rate: 6, hop: 0.42, hopRate: 6) // big happy bounces, ears flopping
        case .melody: return Party(out: (-0.3, -0.3), up: (0.95, 0.95), swing: (0.05, 0.05), rate: 3, hop: 0.12, hopRate: 3.5, sway: 0.16) // paws to her cheeks, swaying
        case .keroppi: return Party(out: (1.35, 1.35), up: (0.55, 0.55), swing: (0.2, 0.2), hop: 0.55, hopRate: 4.6) // a frog leap, arms wide
        case .kuromi: return Party(out: (0.35, 0.8), up: (0.15, 1.55), swing: (0, 0.35), rate: 10, hop: 0.1, hopRate: 10) // one fist pumping, the other on her hip
        case .sam: return Party(out: (1.1, 1.1), up: (0.3, 0.3), swing: (0, 0), flap: 0.35, hop: 0.15, sway: 0.12) // flapping flippers, a little dance
        }
    }
    let racer: Racer, chassis: Chassis

    init(_ r: Racer, paint: Paint? = nil, trail t: Trail = Trail.all[0], chassis c: Chassis = Chassis.all[0]) {
        racer = r; chassis = c; bubble = SCNNode(geometry: orb(2.7, 48)); halo = SCNNode(); root.addChildNode(body); body.addChildNode(driver)
        buildKart(r, paint ?? Paint.all[r.paint], c); buildDriver(r); fuse(root); Toon.outline(root)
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
    static let bowParticle = drawImage(96, 96) { c in
        c.translateBy(x: 48, y: 48); c.scaleBy(x: 82, y: 82); c.setFillColor(.white); c.addPath(Motif.bowIcon); c.fillPath()
    }
    #if os(iOS)
    /// SceneKit on iOS wants a bitmap for a particle, so the symbol is drawn into one, white, as on the Mac.
    static func symbolParticle(_ name: String) -> UIImage {
        let s = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 60, weight: .bold))!.withTintColor(.white, renderingMode: .alwaysOriginal)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: s.size, format: f).image { _ in s.draw(at: .zero) }
    }
    #endif
    func setTrail(_ t: Trail) {
        #if os(macOS)
        let img: Any = t.symbol == "bow" ? KartModel.bowParticle : NSImage(systemSymbolName: t.symbol, accessibilityDescription: nil)!.withSymbolConfiguration(.init(pointSize: 60, weight: .bold).applying(.init(paletteColors: [.white])))!
        #else
        let img: Any = t.symbol == "bow" ? KartModel.bowParticle : KartModel.symbolParticle(t.symbol)
        #endif
        trail.particleImage = img; trail.particleColor = rgb(t.colors[0]); trail.particleColorVariation = SCNVector4(0.05, 0.25, 0, 0)
    }
    /// A parked kart leaves its trail in a heap, so in the garage it's blown back in a stream, the way it looks at speed.
    func stream(_ on: Bool) { let v: CGFloat = on ? 10 : 3; guard trail.particleVelocity != v else { return }; trail.particleVelocity = v; trail.particleVelocityVariation = on ? 3 : 1.5; trail.spreadingAngle = on ? 16 : 40; trail.emittingDirection = SCNVector3(0, on ? 0.08 : 0.6, -1) }
    func setPaint(_ p: Paint) {
        for m in bodyPaint { m.diffuse.contents = rgb(p.body); m.metalness.contents = NSNumber(value: Double(p.metal)); m.roughness.contents = NSNumber(value: p.metal > 0 ? 0.28 : 0.36) }
        for m in accentPaint { m.diffuse.contents = rgb(p.accent) }; for m in glowPaint { m.diffuse.contents = rgb(p.accent); m.emission.contents = rgb(p.accent) }; under?.multiply.contents = rgb(p.accent); Toon.refreshInk(bodyPaint + accentPaint)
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
        var fixed = n.childNodes.filter { $0.geometry != nil && $0.childNodes.isEmpty && $0.castsShadow }; let moving = n.childNodes.filter { c in !fixed.contains { $0 === c } }
        moving.forEach(fuse); fixed = Blend.melt(fixed); guard fixed.count > 1 else { return }
        n.addChildNode(merged(fixed)); fixed.forEach { $0.removeFromParentNode() }
    }
    private var dissolving: [SCNMaterial] = []
    /// Lets this kart break up into nothing. Only rivals need it, for when they sit right in front of the camera.
    func dissolvable() {
        var seen = Set<ObjectIdentifier>(); root.enumerateHierarchy { n, _ in for m in n.geometry?.materials ?? [] where m.blendMode != .add && n !== self.bubble && seen.insert(ObjectIdentifier(m)).inserted { self.dissolving.append(m) } }
        for m in dissolving { let old = m.shaderModifiers?[.fragment] ?? "", cut = "if (kfade < .999) { float kn = fract(52.9829189*fract(dot(floor(in.fragmentPosition.xy), float2(.06711056, .00583715)))); if (kn > kfade) discard_fragment(); }\n"; var s = m.shaderModifiers ?? [:]
            s[.fragment] = old.contains("#pragma body\n") ? old.replacingOccurrences(of: "#pragma arguments\n", with: "#pragma arguments\nfloat kfade;\n").replacingOccurrences(of: "#pragma body\n", with: "#pragma body\n" + cut) : "#pragma arguments\nfloat kfade;\n#pragma body\n" + cut + old
            if !old.contains("#pragma arguments\n") && old.contains("#pragma body\n") { s[.fragment] = "#pragma arguments\nfloat kfade;\n" + s[.fragment]! }; m.shaderModifiers = s; m.setValue(Float(1), forKey: "kfade") }
    }
    func dissolve(_ k: Float) { root.isHidden = k < 0.02; bubble.opacity = CGFloat(k); for m in dissolving { m.setValue(k, forKey: "kfade") } }
    func setGhost() { root.opacity = 0.32; root.castsShadow = false; root.enumerateHierarchy { n, _ in n.castsShadow = false; if n.name == "outline" { n.isHidden = true } } }

    private func buildDriver(_ r: Racer) {
        let f = material(r.fur, .fur), l = material(r.light, .fur), mk = material(r.mark, .fur), tr = material(r.trim, .fur), white = material(0xFFFFFF, .plain), dark = material(0x3A2D46, .plain), yellow = material(0xFFD43B, .plain), blush = material(0xFFB0C4, .fur)
        for m in [dark, blush, material(0x9C3F5C, .plain), material(0xFF9AA8, .plain)] { m.name = Toon.bare } // the face is drawn already
        let hooded = r.species == .melody || r.species == .kuromi, frog = r.species == .keroppi, sam = r.species == .sam
        func bow3D(_ parent: SCNNode, _ mat: SCNMaterial, _ knot: SCNMaterial, at p: V3, scale s: Float = 1, rot: V3 = .zero) {
            let n = SCNNode(); n.simdPosition = p; n.simdScale = V3(repeating: s); n.simdEulerAngles = rot; parent.addChildNode(n)
            put(n, orb(0.18), knot, .zero, scale: V3(0.95, 1.05, 0.85))
            for side: Float in [-1, 1] {
                put(n, orb(0.32), mat, V3(side*0.32, 0, 0), scale: V3(1.12, 0.88, 0.56), rot: V3(0, 0, side*0.14))
                put(n, spike(0.11, 0.27, 0.36), mat, V3(side*0.2, 0, 0), scale: V3(1, 1, 0.58), rot: V3(0, 0, side * .pi/2))
            }
        }
        // Torso & clothes
        if r.species == .kitty {
            let blue = material(0x4688EA, .fur)
            put(driver, orb(0.72), blue, V3(0,1.35,-0.3), scale: V3(1,1.1,0.9)); put(driver, orb(0.46), yellow, V3(0,1.52,0.02), scale: V3(0.95,0.95,0.75))
            put(driver, block(0.76, 0.58, 0.44, 0.16), blue, V3(0,1.24,0.24)); for x: Float in [-1, 1] { put(driver, pill(0.095, 0.62), blue, V3(x*0.28,1.62,0.12), rot: V3(0.28,0,0)); put(driver, orb(0.075), yellow, V3(x*0.24,1.44,0.46), scale: V3(1,1,0.5)) }
        } else if frog { // his red-and-white striped shirt: the stripes are drawn by the shader, so they stay crisp on the soft shape
            let shirt = makeMaterial(0xFFFFFF, .fur); shirt.shaderModifiers = Toon.felt("float kr=pow(1.-saturate(dot(_surface.normal,_surface.view)),2.4); _output.color.rgb+=(_surface.diffuse.rgb*.8+.2)*float3(1.,.96,.9)*kr*.42*krim; float ku=in.kobj.x*4.4, kd=abs(fract(ku)-.5), kw=fwidth(ku)*.8; _output.color.rgb*=mix(float3(1.), float3(.93,.17,.24), smoothstep(.25-kw,.25+kw,kd));")
            put(driver, orb(0.72), shirt, V3(0,1.35,-0.3), scale: V3(1,1.1,0.9)); put(driver, orb(0.5), shirt, V3(0,1.35,0.09), scale: V3(1,1.1,0.8))
            bow3D(driver, material(0x2B2430, .plain), material(0x2B2430, .plain), at: V3(0, 1.88, 0.4), scale: 0.5) // a black bow tie
        } else {
            put(driver, orb(0.72), f, V3(0,1.35,-0.3), scale: V3(1,1.1,0.9)); put(driver, orb(0.5), l, V3(0,1.35,0.09), scale: V3(1,1.1,0.8))
        }
        if sam {
            bow3D(driver, tr, tr, at: V3(0, 1.9, 0.42), scale: 0.62)
        } else if r.species == .kuromi {
            for k in 0..<8 { let a = Float(k)/8*2 * .pi; put(driver, spike(0.04, 0.2, 0.3), f, V3(sin(a)*0.5, 1.9, cos(a)*0.48 - 0.22), scale: V3(1, 1, 0.55), rot: V3(cos(a)*1.9, 0, -sin(a)*1.9)); put(driver, orb(0.075), mk, V3(sin(a)*0.66, 1.8, cos(a)*0.64 - 0.22)) } // her black jester ruff, a pink ball on each point
        }
        for (k, x) in [Float(-1), 1].enumerated() {
            let a = arms[k]; a.simdPosition = V3(x*0.58,1.68,-0.12); driver.addChildNode(a)
            put(a, pill(0.19, 1.05), r.species == .kitty ? yellow : f, V3(-x*0.06,-0.14,0.42), rot: V3(1.25,0,x*0.22))
            put(a, orb(0.23), sam || frog ? f : l, V3(-x*0.18,-0.26,0.9))
        }
        put(driver, hoop(0.5, 0.17), r.species == .kuromi ? f : tr, V3(0,2.02,-0.25)) // Kuromi's collar is part of her black ruff
        for x: Float in [-0.16, 0.2] { let n = SCNNode(); n.simdPosition = V3(x,2.0,-0.72); driver.addChildNode(n); scarf.append(n); put(n, block(0.28,0.08,1.1,0.04), tr, V3(0,0,-0.55)) }

        // Head & face geometry
        head.simdPosition = V3(0,2.85,-0.2); driver.addChildNode(head); head.addChildNode(eyes)
        let hs = r.species == .kitty ? V3(1.18,0.92,0.98) : frog ? V3(1.18,0.86,0.96) : r.species == .purin ? V3(1.15,0.94,0.98) : V3(1.12,0.95,1.0)
        if hooded {
            put(head, orb(1, 56), f, V3(0,0.02,-0.04), scale: V3(1.15,0.98,0.98))
            put(head, orb(1, 48), l, V3(0,-0.09,0.22), scale: V3(0.91,0.75,0.8))
        } else {
            put(head, orb(1, 56), f, .zero, scale: hs)
        }
        let faceCenter = hooded ? V3(0,-0.09,0.22) : .zero, faceSize = hooded ? V3(0.91,0.75,0.8) : hs
        func faceZ(_ x: Float, _ y: Float) -> Float {
            let qx = x/faceSize.x, qy = (y - faceCenter.y)/faceSize.y
            return faceCenter.z + faceSize.z * sqrt(max(0.01, 1 - qx*qx - qy*qy))
        }

        for x: Float in [-1, 1] {
            if frog { put(head, orb(0.45), white, V3(x*0.48,0.82,0.24)); put(head, orb(0.49), f, V3(x*0.48,0.78,0.18), scale: V3(1,0.94,0.88)) }
            let ex = frog ? x*0.48 : hooded ? x*0.38 : sam ? x*0.30 : x*0.46, ey = frog ? Float(0.84) : hooded ? -0.04 : -0.02
            let ez = frog ? Float(0.65) : faceZ(ex, ey) - 0.01 // Tuxedosam's eyes sit straight on the blue, as Sanrio draws him
            let g = SCNNode(); g.simdPosition = V3(ex, ey, ez); eyes.addChildNode(g)
            let ew: Float = frog ? 1.25 : 0.95, eh: Float = r.species == .kitty ? 1.32 : frog ? 1.35 : 1.2
            put(g, orb(0.12), dark, V3(0,0,0.03), scale: V3(ew, eh, 0.45))
            if r.species == .kuromi { put(g, block(0.12,0.035,0.04,0.01), dark, V3(x*0.09,0.13,0.02), rot: V3(0,0,x*0.45)) }
            var h = Mesh(); h.rope((0...8).map { let a = Float($0)/4 - 1; return V3(a*0.14, 0.07 - a*a*0.14, 0.06 - a*a*0.025) }, [0.034], V3(1,1,1), seg: 7); put(glad, h.geometry([dark]), dark, g.simdPosition)
        }
        // Smile / frown / cheer mouth hugging the face surface
        for n in [smiling, frowning, open, glad] { head.addChildNode(n) }; frowning.isHidden = true; open.isHidden = true; glad.isHidden = true
        func curve(_ n: SCNNode, _ half: Float, _ y: Float, _ dip: Float, _ out: Float) {
            var m = Mesh(); m.rope((0...12).map { let a = Float($0)/6 - 1, x = a*half, v = y - (1 - a*a)*dip; return V3(x, v, faceZ(x, v) + out) }, [0.026], V3(1,1,1), seg: 8)
            put(n, m.geometry([dark]), dark, .zero)
        }
        func smile(_ half: Float, _ y: Float, _ dip: Float, out: Float = 0.015, showRest: Bool = true) {
            if showRest { curve(smiling, half, y, dip, out); curve(frowning, half*0.85, y - dip*1.1, -dip*0.8, out) }
            let v = y - dip*0.7, z = faceZ(0, v) + out; put(open, orb(1), material(0x9C3F5C, .plain), V3(0, v, z - 0.02), scale: V3(half*0.72, half*0.72, 0.05)); put(open, orb(1), material(0xFF9AA8, .plain), V3(0, v - half*0.3, z + 0.008), scale: V3(half*0.45, half*0.3, 0.04))
        }
        if frog { smile(0.32, -0.08, 0.14) }
        else if sam { put(head, orb(0.2), mk, V3(0,-0.2,0.99), scale: V3(1.15,0.62,0.95)); smile(0.1, -0.34, 0.04, out: 0.06, showRest: false) }
        else {
            let ny: Float = hooded ? -0.19 : -0.17, nCol = r.species == .kitty || r.species == .melody ? yellow : mk
            put(head, orb(0.08), nCol, V3(0, ny, faceZ(0, ny) + 0.02), scale: V3(1.35, 0.88, 0.65))
            if r.species != .kitty { smile(0.13, hooded ? -0.35 : -0.33, 0.055) } // Hello Kitty has no mouth; her eyes, ears and body show how she feels
        }

        // Signature ears, hats, bows, whiskers and tails
        tail.simdPosition = KartModel.tailRoom[chassis.id].0; tail.simdScale = KartModel.tailRoom[chassis.id].1; driver.addChildNode(tail)
        switch r.species {
        case .kitty:
            for x: Float in [-1, 1] {
                put(head, spike(0.11,0.45,0.56), f, V3(x*0.7,0.82,0), scale: V3(1,1,0.6), rot: V3(0,0,-x*0.42))
                put(head, orb(0.11), f, V3(x*0.81,1.06,0), scale: V3(1,0.85,0.6))
                put(head, spike(0.05,0.24,0.38), blush, V3(x*0.7,0.8,0.13), scale: V3(1,1,0.5), rot: V3(0,0,-x*0.42))
                for (dy0, dy1) in [(0.16,0.23), (0.04,0.03), (-0.08,-0.17)] as [(Float, Float)] {
                    let y0 = -0.16 + dy0, y1 = -0.16 + dy1; var wm = Mesh()
                    wm.rope([V3(x*0.86, y0, 0.62), V3(x*1.1, (y0+y1)*0.5, 0.4), V3(x*1.34, y1, 0.2)], [0.027], V3(1,1,1), seg: 8)
                    put(head, wm.geometry([dark]), dark, .zero)
                }
            }
            let pinkBow = material(0xFF7DBA, .paint(0)), ice = material(0xF0F7FF, .plain), iceRim = material(0xA8D4FF, .plain), gem = material(0x6C88FF, .paint(0.15)), gemTop = material(0x9EC2FF, .glow(0.35))
            let b = SCNNode(); b.simdPosition = V3(0.62, 0.78, 0.5); b.simdScale = V3(repeating: 1.05); b.simdEulerAngles = V3(-0.24, 0.36, -0.42); head.addChildNode(b); wobble(b, gain: 0.5) // the bow bobs
            put(b, orb(0.18), pinkBow, .zero, scale: V3(0.95, 1.05, 0.78))
            for s: Float in [-1, 1] {
                put(b, orb(0.33), pinkBow, V3(s*0.33, 0, 0), scale: V3(1.12, 0.9, 0.56), rot: V3(0, 0, s*0.14))
                put(b, spike(0.11, 0.27, 0.36), pinkBow, V3(s*0.2, 0, 0), scale: V3(1, 1, 0.58), rot: V3(0, 0, s * .pi/2))
                for (px, py, sx, sy) in [(Float(0), s*0.23, Float(0.62), Float(1.42)), (s*0.21, Float(0), Float(1.32), Float(0.62))] {
                    put(b, orb(0.145), iceRim, V3(px, py, 0.145), scale: V3(sx*1.12, sy*1.12, 0.28))
                    put(b, orb(0.145), ice, V3(px, py, 0.165), scale: V3(sx, sy, 0.32))
                }
            }
            put(b, block(0.24, 0.24, 0.09, 0.03), gem, V3(0, 0, 0.195)); put(b, block(0.14, 0.14, 0.06, 0.02), gemTop, V3(0, 0, 0.225))
            for i in 0..<8 { let t = Float(i)/7; put(tail, orb(0.22), f, V3(sin(t*3.2)*0.35, t*1.4, -0.45 - sin(t*2.4)*0.45)) }
        case .purin:
            for x: Float in [-1, 1] { let top = V3(x*0.8, 0.5, 0.04); hinge(head, at: top, gain: 1.2) { put($0, pill(0.26, 1.0), f, V3(x*1.02, 0.06, 0.04) - top, scale: V3(0.86, 1, 0.62), rot: V3(0.08, 0, x*0.46)) } } // floppy, so they bounce
            put(head, orb(0.72), mk, V3(0, 0.88, -0.02), scale: V3(1.06, 0.3, 1.06), rot: V3(-0.08, 0, 0.05))
            put(head, rod(0.055, 0.2), mk, V3(-0.01, 1.06, -0.04), rot: V3(0, 0, 0.05)); put(head, orb(0.065), mk, V3(-0.02, 1.15, -0.04))
            put(tail, orb(0.26), f, V3(0, 0.2, -0.32))
        case .melody:
            // Both ears sway on soft hinges. As Sanrio draws her, the one on her right (the viewer's left) flops over, with her flower at its foot
            let l0 = V3(0.36, 0.76, -0.08), r0 = V3(-0.42, 0.8, -0.08)
            hinge(head, at: l0, gain: 0.55) { put($0, pill(0.26, 1.54), f, V3(0.44, 1.44, -0.08) - l0, scale: V3(1, 1, 0.65), rot: V3(-0.14, 0, -0.14)) }
            hinge(head, at: r0, gain: 0.9) { limb($0, f, [V3(-0.42,0.82,-0.08), V3(-0.47,1.15,-0.07), V3(-0.51,1.42,-0.02), V3(-0.54,1.60,0.12), V3(-0.58,1.62,0.3)].map { $0 - r0 }, [0.22, 0.225, 0.215, 0.19, 0.14]) }
            let fl = SCNNode(); fl.simdPosition = V3(-0.75, 0.64, 0.44); fl.simdEulerAngles = V3(-0.38, -0.48, 0.25); head.addChildNode(fl)
            for a in 0..<5 { let t = Float(a)*1.257; put(fl, orb(0.155), white, V3(cos(t)*0.21, sin(t)*0.21, 0), scale: V3(1, 1, 0.55)) }
            put(fl, orb(0.13), yellow, V3(0, 0, 0.07)); put(tail, orb(0.4), l, V3(0, 0.2, -0.4))
        case .keroppi:
            put(tail, orb(0.16), f, V3(0, 0.12, -0.22))
        case .kuromi:
            for x: Float in [-1, 1] {
                put(head, spike(0.06, 0.36, 1.06), f, V3(x*0.6, 1.16, -0.08), scale: V3(1, 1, 0.65), rot: V3(-0.1, 0, -x*0.4))
                put(head, orb(0.16), f, V3(x*0.83, 1.62, -0.13)) // the hood's points end in small black balls
            }
            let sk = SCNNode(); sk.simdPosition = V3(0, 0.64, 0.73); sk.simdEulerAngles = V3(-0.65, 0, 0); head.addChildNode(sk)
            put(sk, orb(0.18), mk, .zero, scale: V3(1.12, 0.9, 0.42)); put(sk, block(0.16, 0.1, 0.08, 0.03), mk, V3(0, -0.12, 0.01))
            for x: Float in [-1, 1] {
                put(sk, orb(0.054), dark, V3(x*0.075, -0.01, 0.068), scale: V3(1, 1.1, 0.5))
                put(sk, block(0.018, 0.06, 0.03, 0.006), dark, V3(x*0.032, -0.135, 0.048))
            }
            for i in 0..<8 { let t = Float(i)/7; put(tail, orb(0.095), f, V3(sin(t*3.2)*0.3, t*1.3, -0.45 - sin(t*2.4)*0.45)) }
            put(tail, spike(0.02, 0.22, 0.34), f, V3(0, 1.42, -0.58), scale: V3(1.1, 1, 0.45), rot: V3(0.3, 0, 0))
        case .sam:
            let hat = SCNNode(); hat.simdPosition = V3(0.3, 0.84, 0.02); hat.simdEulerAngles = V3(-0.1, 0, -0.32); head.addChildNode(hat) // a small sailor hat, tipped to his left
            put(hat, rod(0.62, 0.05), white, V3(0, 0, 0)); put(hat, rod(0.42, 0.3), white, V3(0, 0.17, 0)); put(hat, orb(0.42), white, V3(0, 0.32, 0), scale: V3(1, 0.22, 1))
            put(hat, rod(0.425, 0.1), material(0xE8455E, .plain), V3(0, 0.1, 0))
            put(tail, orb(0.28), f, V3(0, -0.1, -0.35), scale: V3(1, 0.5, 1.4))
        }

        // A keepsake on the steering wheel, a different one for each racer, swinging as the kart moves
        charm.simdPosition = V3(0.19, 1.28, 1.03); driver.addChildNode(charm); wobble(charm, gain: -1.6) // hanging down, so it swings the other way
        put(charm, rod(0.012, 0.16, 8), dark, V3(0,-0.08,0)); let c = SCNNode(); c.simdPosition = V3(0,-0.2,0); charm.addChildNode(c)
        func shiny(_ h: Int) -> SCNMaterial { material(h, .paint(0)) }
        switch r.species {
        case .kitty: put(c, orb(0.1), shiny(0xF0384E), .zero, scale: V3(1.05,0.95,1)); put(c, rod(0.014, 0.07, 8), material(0x7A4B3A, .plain), V3(0,0.1,0)); put(c, orb(0.045), material(0x6FCF5A, .plain), V3(0.04,0.11,0), scale: V3(1,0.45,0.6), rot: V3(0,0,-0.5)) // an apple
        case .purin: put(c, spike(0.075, 0.1, 0.12), material(0xFFE08A, .plain), .zero); put(c, rod(0.077, 0.03), shiny(0x9A5A2E), V3(0,0.07,0)) // a pudding, caramel on top
        case .melody: put(c, block(0.16, 0.1, 0.1, 0.02), material(0xFFE2A8, .plain), .zero); put(c, block(0.17, 0.03, 0.11, 0.012), material(0xFF9AC6, .plain), V3(0,0.06,0)); put(c, orb(0.025), shiny(0xFF4A6A), V3(0.03,0.09,0)) // a slice of pound cake
        case .keroppi: put(c, rod(0.1, 0.02), material(0x6FCF5A, .plain), .zero, rot: V3(.pi/2,0,0)); for a in 0..<5 { let t = Float(a)*1.2566; put(c, orb(0.028), material(0xFFB0D0, .plain), V3(cos(t)*0.03, sin(t)*0.03, 0.02)) }; put(c, orb(0.02), material(0xFFE27A, .plain), V3(0,0,0.035)) // a lily pad from Donut Pond
        case .kuromi: put(c, orb(0.085), shiny(0xFF7EB6), .zero, scale: V3(1,0.9,0.7)); put(c, block(0.09, 0.05, 0.06, 0.02), shiny(0xFF7EB6), V3(0,-0.07,0)); for x: Float in [-1,1] { put(c, orb(0.022), dark, V3(x*0.033,0,0.058)) } // her skull
        case .sam: let red = shiny(0xE8455E); put(c, orb(0.03), red, .zero); for x: Float in [-1,1] { put(c, spike(0.03, 0.07, 0.1), red, V3(x*0.06,0,0), rot: V3(0,0,x * .pi/2)) } // one from his bow tie collection
        }
    }

    func animate(speed: Float, steer: Float, time: Float, dt: Float, boosting: Bool, cheer: Float, sulk: Float = 0, gaze: Float = 0, shock: Bool = false, wave: Float = 0, pout: Float = 0) {
        let joy = (cheer > 0.45 || wave > 0.35) && sulk < 0.3, sad = sulk > 0.4 || pout > 0.35; glad.isHidden = !joy; eyes.isHidden = joy; open.isHidden = !(joy || shock); frowning.isHidden = !sad || shock; smiling.isHidden = joy || shock || sad
        // A wheel turning nearly a whole knob or spoke between frames looks frozen, or as if it rolls backwards. So in one drawn frame it turns
        // at most 40% of the way to the next one: always plainly forwards, and still a blur of tread at speed. The game says how long a frame is.
        if turned.count != spinners.count { turned = spinners.map { _ in 0 } }
        for (i, s) in spinners.enumerated() { let most = 0.4*s.pitch*dt/max(KartModel.frame, dt); turned[i] = (turned[i] + clamp(speed*dt/s.radius, -most, most)).truncatingRemainder(dividingBy: 2 * .pi); s.node.simdEulerAngles.x = turned[i] }; for s in steerers { s.simdEulerAngles.y = steer*0.42 }
        head.simdEulerAngles = V3(sin(time*3)*0.03 - (boosting ? 0.1 : 0) - cheer*0.12 + sulk*0.34, steer*0.25 + gaze*(1 - sulk) + sulk*sin(time*1.1)*0.16 + pout*sin(time*11)*0.2, sin(time*2.3)*0.04 - steer*0.1 + cheer*sin(time*8)*0.12)
        tail.simdEulerAngles.z = sin(time*4)*0.22
        let blink = (time*0.31).truncatingRemainder(dividingBy: 1); eyes.simdScale.y = 1; for e in eyes.childNodes { e.simdScale.y = blink > 0.965 || (blink > 0.9 && blink < 0.925) ? 0.12 : shock ? 1.25 : 1 - sulk*0.45 }
        let pt = party, w = min(1, wave*2.5)
        for (k, a) in arms.enumerated() { let side: Float = k == 0 ? 1 : -1, o = k == 0 ? pt.out.0 : pt.out.1, u = k == 0 ? pt.up.0 : pt.up.1, sw = k == 0 ? pt.swing.0 : pt.swing.1
            var out = cheer*(o + sin(time*14 + Float(k))*pt.flap), up = cheer*(u + sin(time*pt.rate + Float(k)*2)*sw)
            if k == 1 && w > 0 { out = mix(out, 1.05 + sin(time*13)*0.35, w); up = mix(up, 1.35, w) } // a wave goodbye to whoever was just passed
            a.simdOrientation = simd_quatf(angle: side*out, axis: V3(0,0,1))*simd_quatf(angle: steer*0.18, axis: V3(0,1,0))*simd_quatf(angle: -up, axis: V3(1,0,0)) }
        let k = min(1, abs(speed)/30)
        for (i, s) in scarf.enumerated() { s.simdEulerAngles = V3(-(1-k)*1.2 + sin(time*(6 + 10*k) + Float(i))*0.16, sin(time*8 + Float(i)*2)*0.14, 0) }
        body.simdPosition.y = sin(time*22)*0.015*(0.4 + k) + cheer*abs(sin(time*pt.hopRate))*pt.hop - sulk*0.05
        driver.simdEulerAngles.z = -steer*0.12*k + cheer*sin(time*4)*pt.sway // lean into the bend
        quirk(time, speed, boosting, dt)
        for (i, f) in flames.enumerated() { f.isHidden = !boosting; f.simdScale = V3(1, 1, 0.8 + sin(time*47 + Float(i)*2)*0.22) }
        halo.simdEulerAngles = V3(time*1.3, time*2.4, 0); bubble.simdScale = V3(repeating: 1 + sin(time*5)*0.025)
        if dt > 0 { // springs
            let acc = clamp((speed - lastSpeed)/dt, -60, 60), lift = body.simdPosition.y, rise = clamp((lift - lastLift)/dt, -6, 6); lastSpeed = speed; lastLift = lift
            let push = V2(-acc*0.02 - rise*0.3 + sin(time*13)*0.06*k, steer*1.1*k + sin(time*9.3)*0.05*k); var left = min(dt, 0.1)
            while left > 1e-5 { let h = min(left, 1/120); left -= h; for i in wobbles.indices { var q = wobbles[i]; q.v += (push*q.gain*40 - q.a*70 - q.v*7)*h; q.a = simd_clamp(q.a + q.v*h, V2(repeating: -0.7), V2(repeating: 0.7)); wobbles[i] = q } }
            for q in wobbles { q.node.simdOrientation = q.rest*simd_quatf(angle: q.a.x, axis: V3(1,0,0))*simd_quatf(angle: q.a.y, axis: V3(0,0,1)) }
        }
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
