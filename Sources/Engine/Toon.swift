import SceneKit

/// The game's one drawing style, shared by racers, karts, pickups and scenery so nothing looks out of place:
/// soft two-tone sunlight that keeps cast shadows, and soft outlines in a darker shade of each colour, which thin out
/// with distance. Near things get lines and far things don't, so detail always follows how big something is on screen.
enum Toon {
    /// How bright full sunlight is in the shaders, so the light can be split into lit and shaded.
    private(set) static var sun: Float = 1.5
    private static let lit = NSHashTable<SCNMaterial>.weakObjects(), lock = NSLock()
    static func register(_ m: SCNMaterial) -> SCNMaterial { lock.lock(); lit.add(m); lock.unlock(); m.setValue(NSNumber(value: sun), forKey: "ksun"); return m }
    /// Called whenever the sun changes, including through an evening.
    static func setSun(color: NSColor, intensity: CGFloat) {
        let c = color.usingColorSpace(.sRGB) ?? color; func f(_ v: CGFloat) -> Float { let x = Float(v); return x <= 0.04045 ? x/12.92 : pow((x + 0.055)/1.055, 2.4) }
        let v = max(0.01, (0.2126*f(c.redComponent) + 0.7152*f(c.greenComponent) + 0.0722*f(c.blueComponent))*Float(intensity)/1000)
        guard abs(v - sun) > sun*0.01 else { return }; sun = v; let n = NSNumber(value: v)
        lock.lock(); let all = lit.allObjects; lock.unlock(); for m in all { m.setValue(n, forKey: "ksun") }
    }

    /// Fragment code. Keeps a quarter of the natural gradient so round things still look round, and the shaded side keeps the sky's soft fill.
    static let shade = "{ float3 kdl=_lightingContribution.diffuse; float kl=dot(kdl,float3(.2126,.7152,.0722))/max(ksun,.001); float kw=mix(smoothstep(.03,.3,kl),saturate(kl),.25); _output.color.rgb+=_surface.diffuse.rgb*(1.-_surface.metalness)*kdl*(kw/max(kl,.03)-1.); }"
    static let arguments = "float ksun;"
    /// A whole fragment modifier: toon light, then `after`.
    static func fragment(_ after: String = "", arguments extra: String = "") -> String { "#pragma arguments\n\(arguments)\n\(extra)\n#pragma body\n\(shade)\n\(after)" }

    // MARK: Felt

    /// Plush things are felt: a soft, fine grain, measured on the thing itself so it moves with it, and gone by the time it's small on screen.
    static let feltCode = """
    static float kk_h3(float3 p){ p=fract(p*.3183099+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
    static float kk_n3(float3 x){ float3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(mix(kk_h3(i),kk_h3(i+float3(1,0,0)),f.x),mix(kk_h3(i+float3(0,1,0)),kk_h3(i+float3(1,1,0)),f.x),f.y),mix(mix(kk_h3(i+float3(0,0,1)),kk_h3(i+float3(1,0,1)),f.x),mix(kk_h3(i+float3(0,1,1)),kk_h3(i+float3(1,1,1)),f.x),f.y),f.z); }
    static float kk_felt(float3 p,float dist){ float k=smoothstep(26.,9.,dist); if(k<=0.) return 1.; float n=kk_n3(p*26.)*.6+kk_n3(p*71.+9.)*.4; return 1.+(n-.5)*.13*k; }
    """
    /// Geometry and fragment modifiers for felt, with toon light and `after` (rim and so on).
    static func felt(_ after: String) -> [SCNShaderModifierEntryPoint: String] {
        [.geometry: "#pragma varyings\nfloat3 kobj;\n#pragma body\nout.kobj=_geometry.position.xyz;",
         .fragment: "#pragma arguments\n\(arguments)\n#pragma declaration\n\(feltCode)\n#pragma body\n\(shade)\n_output.color.rgb*=kk_felt(in.kobj,length(_surface.position));\n\(after)"]
    }

    // MARK: Outlines

    /// Pixels wide, roughly, and where lines fade out. The same everywhere.
    static let width: Float = 0.0026, fadeFrom: Float = 38, fadeTo: Float = 80
    /// Geometry code that grows the shape outwards by a steady on-screen width. Drawn inside out, it shows only round the edges.
    static let extrude = "{ float4 kvp=scn_node.modelViewTransform*float4(_geometry.position.xyz,1.); float kz=max(-kvp.z,.3); float ksc=length(scn_node.modelTransform[0].xyz); _geometry.position.xyz+=_geometry.normal*(\(width)*kz*smoothstep(\(fadeTo),\(fadeFrom),kz)/max(ksc,.001)); }"
    /// A darker, slightly plum version of a colour: soft, never black. Linear in, linear out.
    static func ink(_ c: V3) -> V3 { mix(c*V3(0.42,0.36,0.44), V3(0.09,0.05,0.12), 0.3) }

    private static let inks = NSMapTable<SCNMaterial, SCNMaterial>.weakToStrongObjects()
    private static func inkMaterial(for m: SCNMaterial) -> SCNMaterial {
        lock.lock(); defer { lock.unlock() }
        if let k = inks.object(forKey: m) { return k }
        let k = SCNMaterial(); k.lightingModel = .constant; k.cullMode = .front; k.shaderModifiers = [.geometry: "#pragma body\n" + extrude]; tint(k, from: m); inks.setObject(k, forKey: m); return k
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
