import SceneKit

/// The game's one drawing style, shared by racers, karts, pickups and scenery so nothing looks out of place:
/// soft two-tone sunlight that keeps cast shadows, and soft outlines in a darker shade of each colour, which thin out
/// with distance. Near things get lines and far things don't, so detail always follows how big something is on screen.
enum Toon {
    /// How bright full sunlight is in the shaders, so the light can be split into lit and shaded.
    private(set) static var sun: Float = 1.5
    /// The look everything is drawn in. Its numbers are shader arguments, so a new look shows at once, with nothing to rebuild.
    private(set) static var look = Look.all[0]
    private static let lit = NSHashTable<SCNMaterial>.weakObjects(), inked = NSHashTable<SCNMaterial>.weakObjects(), lock = NSLock()
    static func register(_ m: SCNMaterial) -> SCNMaterial { lock.lock(); lit.add(m); lock.unlock(); m.setValue(NSNumber(value: sun), forKey: "ksun"); dress(m); return m }
    /// Outline materials: their width, fade and ink follow the look.
    static func registerInk(_ m: SCNMaterial) -> SCNMaterial { lock.lock(); inked.add(m); lock.unlock(); dressInk(m); return m }
    private static func dress(_ m: SCNMaterial) {
        let l = look; for (k, v) in [("kha", l.hard.x), ("khb", l.hard.y), ("kkeep", l.keep), ("kfelt", l.felt), ("krim", l.rim), ("kgloss", l.gloss)] { m.setValue(NSNumber(value: v), forKey: k) }
    }
    private static func dressInk(_ m: SCNMaterial) {
        let l = look; for (k, v) in [("kow", l.width), ("kof", l.fadeFrom), ("kot", l.fadeTo), ("kinkp", l.inkPower), ("kinkw", l.inkMix)] { m.setValue(NSNumber(value: v), forKey: k) }
        m.setValue(NSValue(scnVector3: SCNVector3(l.inkScale)), forKey: "kinkm"); m.setValue(NSValue(scnVector3: SCNVector3(l.inkBase)), forKey: "kinkc")
        m.colorBufferWriteMask = l.width > 0 ? .all : []; m.writesToDepthBuffer = l.width > 0
    }
    /// Switches every material to a new look at once.
    static func setLook(_ l: Look) {
        guard l != look else { return }; look = l
        lock.lock(); let all = lit.allObjects, ink = inked.allObjects, hulls = inks.objectEnumerator()?.allObjects as? [SCNMaterial] ?? [], keys = inks.keyEnumerator().allObjects as? [SCNMaterial] ?? []; lock.unlock()
        for m in all { dress(m) }; for m in ink { dressInk(m) }; for m in hulls { dressInk(m) }; for m in keys { refreshInk([m]) }
    }
    /// Called whenever the sun changes, including through an evening.
    static func setSun(color: NSColor, intensity: CGFloat) {
        let c = color.usingColorSpace(.sRGB) ?? color; func f(_ v: CGFloat) -> Float { let x = Float(v); return x <= 0.04045 ? x/12.92 : pow((x + 0.055)/1.055, 2.4) }
        let v = max(0.01, (0.2126*f(c.redComponent) + 0.7152*f(c.greenComponent) + 0.0722*f(c.blueComponent))*Float(intensity)/1000)
        guard abs(v - sun) > sun*0.01 else { return }; sun = v; let n = NSNumber(value: v)
        lock.lock(); let all = lit.allObjects; lock.unlock(); for m in all { m.setValue(n, forKey: "ksun") }
    }

    /// Fragment code. Keeps a quarter of the natural gradient so round things still look round, and the shaded side keeps the sky's soft fill.
    /// The light is split at `kha`..`khb` (wide is soft, narrow is a crisp two-tone edge) and `kkeep` of the real gradient is mixed back in.
    /// `kgloss` adds a rounded studio highlight, as on a vinyl toy.
    static let shade = "{ float3 kdl=_lightingContribution.diffuse; float kl=dot(kdl,float3(.2126,.7152,.0722))/max(ksun,.001); float kw=mix(smoothstep(kha,khb,kl),saturate(kl),kkeep); _output.color.rgb+=_surface.diffuse.rgb*(1.-_surface.metalness)*kdl*(kw/max(kl,.03)-1.); if(kgloss>0.){ float3 kn=normalize(_surface.normal); float kg=pow(saturate(dot(kn,normalize(float3(-.38,.62,.69)))),10.), kb=pow(saturate(dot(kn,normalize(float3(-.3,.5,.81)))),5.); _output.color.rgb=mix(_output.color.rgb,float3(1.,.99,.97),smoothstep(.3,.5,kg)*.85*kgloss*min(ksun,1.)); _output.color.rgb+=float3(1.,.97,.95)*kb*.16*kgloss*min(ksun,1.); } }"
    static let arguments = "float ksun;\nfloat kha;\nfloat khb;\nfloat kkeep;\nfloat kfelt;\nfloat krim;\nfloat kgloss;"
    /// A whole fragment modifier: toon light, then `after`.
    static func fragment(_ after: String = "", arguments extra: String = "") -> String { "#pragma arguments\n\(arguments)\n\(extra)\n#pragma body\n\(shade)\n\(after)" }

    // MARK: Felt

    /// Plush things are felt: a soft, fine grain, measured on the thing itself so it moves with it, and gone by the time it's small on screen.
    static let feltCode = """
    static float kk_h3(float3 p){ p=fract(p*.3183099+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
    static float kk_n3(float3 x){ float3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(mix(kk_h3(i),kk_h3(i+float3(1,0,0)),f.x),mix(kk_h3(i+float3(0,1,0)),kk_h3(i+float3(1,1,0)),f.x),f.y),mix(mix(kk_h3(i+float3(0,0,1)),kk_h3(i+float3(1,0,1)),f.x),mix(kk_h3(i+float3(0,1,1)),kk_h3(i+float3(1,1,1)),f.x),f.y),f.z); }
    static float kk_felt(float3 p,float dist,float amt){ float k=smoothstep(26.,9.,dist)*amt; if(k<=0.) return 1.; float n=kk_n3(p*26.)*.6+kk_n3(p*71.+9.)*.4; return 1.+(n-.5)*k; }
    """
    /// Geometry and fragment modifiers for felt, with toon light and `after` (rim and so on).
    static func felt(_ after: String) -> [SCNShaderModifierEntryPoint: String] {
        [.geometry: "#pragma varyings\nfloat3 kobj;\n#pragma body\nout.kobj=_geometry.position.xyz;",
         .fragment: "#pragma arguments\n\(arguments)\n#pragma declaration\n\(feltCode)\n#pragma body\n\(shade)\n_output.color.rgb*=kk_felt(in.kobj,length(_surface.position),kfelt);\n\(after)"]
    }

    // MARK: Outlines

    /// Outline arguments: width (`kow`, about pixels), where lines fade (`kof` to `kot` metres), and the ink: `pow(colour, kinkp)*kinkm`, mixed `kinkw` toward `kinkc`.
    static let inkArguments = "float kow;\nfloat kof;\nfloat kot;\nfloat kinkp;\nfloat kinkw;\nfloat3 kinkm;\nfloat3 kinkc;"
    /// Geometry code that grows the shape outwards by a steady on-screen width. Drawn inside out, it shows only round the edges.
    static let extrude = "{ float4 kvp=scn_node.modelViewTransform*float4(_geometry.position.xyz,1.); float kz=max(-kvp.z,.3); float ksc=length(scn_node.modelTransform[0].xyz); _geometry.position.xyz+=_geometry.normal*(kow*kz*smoothstep(kot,kof,kz)/max(ksc,.001)); }"
    /// The ink for a colour in shader code, as in `ink(_:)`.
    static let inkCode = "mix(pow(max(KC,0.),float3(kinkp))*kinkm,kinkc,kinkw)"
    /// A darker shade of a colour, in the look's ink: soft plum, near-black, warm brown or a deeper shade of the colour itself. Linear in, linear out.
    static func ink(_ c: V3) -> V3 { let l = look; let q = simd_max(c, .zero), p = V3(pow(q.x, l.inkPower), pow(q.y, l.inkPower), pow(q.z, l.inkPower)); return mix(p*l.inkScale, l.inkBase, l.inkMix) }

    private static let inks = NSMapTable<SCNMaterial, SCNMaterial>.weakToStrongObjects()
    private static func inkMaterial(for m: SCNMaterial) -> SCNMaterial {
        lock.lock(); defer { lock.unlock() }
        if let k = inks.object(forKey: m) { return k }
        let k = SCNMaterial(); k.lightingModel = .constant; k.cullMode = .front; k.shaderModifiers = [.geometry: "#pragma arguments\n\(inkArguments)\n#pragma body\n" + extrude]; tint(k, from: m); dressInk(k); inks.setObject(k, forKey: m); return k
    }
    private static func tint(_ k: SCNMaterial, from m: SCNMaterial) {
        guard let c = (m.diffuse.contents as? NSColor)?.usingColorSpace(.sRGB) else { k.diffuse.contents = NSColor(srgbRed: 0.3, green: 0.22, blue: 0.34, alpha: 1); return }
        func f(_ v: CGFloat) -> Float { let x = Float(v); return x <= 0.04045 ? x/12.92 : pow((x + 0.055)/1.055, 2.4) }
        func g(_ v: Float) -> CGFloat { CGFloat(v <= 0.0031308 ? v*12.92 : 1.055*pow(v, 1/2.4) - 0.055) }
        let i = ink(V3(f(c.redComponent), f(c.greenComponent), f(c.blueComponent))); k.diffuse.contents = NSColor(srgbRed: g(i.x), green: g(i.y), blue: g(i.z), alpha: 1)
    }
    /// After a repaint.
    static func refreshInk(_ ms: [SCNMaterial]) { for m in ms { lock.lock(); let k = inks.object(forKey: m); lock.unlock(); if let k { tint(k, from: m) } } }

    /// Gives every solid, lit part under `n` an outline, except glowing ones and anything marked `bare`.
    static func outline(_ n: SCNNode) {
        var parts: [SCNNode] = []; n.enumerateHierarchy { q, _ in if q.geometry != nil && q.name != "outline" { parts.append(q) } }
        for q in parts {
            guard let g = q.geometry, q.castsShadow, !g.sources(for: .normal).isEmpty else { continue }
            var keep: [(SCNGeometryElement, SCNMaterial)] = []
            for (k, e) in g.elements.enumerated() { let m = g.materials[min(k, g.materials.count - 1)]
                guard m.lightingModel != .constant, m.blendMode != .add, m.transparency > 0.99, !glows(m), m.name != Toon.bare else { continue }; keep.append((e, inkMaterial(for: m))) }
            guard !keep.isEmpty else { continue }
            // SceneKit's own shapes hand out a default-sized mesh until they are first drawn, so the hull is a copy of the shape itself
            let shape = g is SCNSphere || g is SCNCapsule || g is SCNCylinder || g is SCNBox || g is SCNCone || g is SCNTorus || g is SCNTube || g is SCNPyramid
            let h = shape && keep.count == g.elements.count ? g.copy() as! SCNGeometry : SCNGeometry(sources: g.sources, elements: keep.map(\.0)); h.materials = keep.map(\.1)
            let o = SCNNode(geometry: h); o.name = "outline"; o.castsShadow = false; q.addChildNode(o)
        }
    }
    private static func glows(_ m: SCNMaterial) -> Bool { guard m.emission.intensity >= 1, let c = (m.emission.contents as? NSColor)?.usingColorSpace(.sRGB) else { return false }; return c.redComponent + c.greenComponent + c.blueComponent > 0.05 }
    /// Name a material this to keep it free of outlines: eyes, mouths and whiskers are lines already.
    static let bare = "no outline"
}

/// A drawing style for the whole game. Each has one thing you'd spot at a glance, even in a small picture.
struct Look: Equatable {
    let id: Int, name: String, note: String
    /// Shading: where the light splits into lit and shaded, how much of the real gradient is kept, felt grain, rim light and gloss.
    var hard: SIMD2<Float>, keep: Float, felt: Float, rim: Float, gloss: Float
    /// Outlines: width (0 for none), where they fade, and their ink, as in `Toon.ink`.
    var width: Float, fadeFrom: Float, fadeTo: Float, inkPower: Float, inkScale: V3, inkBase: V3, inkMix: Float
    /// The picture as a whole: saturation and contrast on top of each world's, glow, vignette, a tint, and paper grain.
    var saturation: Float, contrast: Float, bloom: Float, vignette: Float, tint: V3, paper: Float

    static let all = [
        // Fuzzy felt on everything plush, soft light, thin plum lines that fade with distance
        Look(id: 0, name: "Soft Plush", note: "Felt and soft light", hard: SIMD2(0.03, 0.3), keep: 0.25, felt: 0.2, rim: 1, gloss: 0,
             width: 0.0026, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1, contrast: 0, bloom: 1, vignette: 0.22, tint: V3(1,1,1), paper: 0),
        // A crisp two-tone shadow edge and bold dark lines
        Look(id: 1, name: "Cel Anime", note: "Crisp shadows, bold lines", hard: SIMD2(0.15, 0.175), keep: 0.02, felt: 0, rim: 0.45, gloss: 0,
             width: 0.0048, fadeFrom: 60, fadeTo: 130, inkPower: 1, inkScale: V3(0.16,0.14,0.2), inkBase: V3(0.03,0.02,0.06), inkMix: 0.5,
             saturation: 1.14, contrast: 0.1, bloom: 0.8, vignette: 0.08, tint: V3(1,1,1), paper: 0),
        // An illustrated page: paper grain, a soft vignette, very soft light, warm brown lines and quiet pastels
        Look(id: 2, name: "Storybook", note: "Paper, pencil and pastels", hard: SIMD2(-0.25, 0.65), keep: 0.6, felt: 0, rim: 0.3, gloss: 0,
             width: 0.0017, fadeFrom: 30, fadeTo: 70, inkPower: 1, inkScale: V3(0.34,0.24,0.17), inkBase: V3(0.2,0.1,0.05), inkMix: 0.65,
             saturation: 0.86, contrast: -0.03, bloom: 0.6, vignette: 0.45, tint: V3(1.04,1.0,0.92), paper: 0.6),
        // No lines at all; smooth shading and round glossy highlights
        Look(id: 3, name: "Clay Toy", note: "Glossy, smooth, no lines", hard: SIMD2(-0.1, 0.8), keep: 0.9, felt: 0, rim: 0.4, gloss: 1,
             width: 0, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1.12, contrast: 0.1, bloom: 1.1, vignette: 0.12, tint: V3(1.01,1,1.01), paper: 0),
        // Strong colour, a glowing rim and bold lines in a deeper shade of each colour
        Look(id: 4, name: "Candy Pop", note: "Bright, glowing edges", hard: SIMD2(0.05, 0.22), keep: 0.2, felt: 0, rim: 3.4, gloss: 0,
             width: 0.0038, fadeFrom: 45, fadeTo: 95, inkPower: 1.9, inkScale: V3(0.7,0.55,0.75), inkBase: V3(0.12,0,0.14), inkMix: 0.1,
             saturation: 1.5, contrast: 0.1, bloom: 1.25, vignette: 0.14, tint: V3(1.02,0.98,1.03), paper: 0),
    ]
}
