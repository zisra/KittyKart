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
    /// What a material is, so each look only does what suits it: pearl and glass suit a kart's shell and a racer's body, not a tyre.
    enum Surface: Float { case plush = 0, hard = 1, rubber = 2, metal = 3, scenery = 4 }
    static func register(_ m: SCNMaterial, _ s: Surface = .hard) -> SCNMaterial {
        lock.lock(); lit.add(m); lock.unlock(); m.setValue(NSNumber(value: sun), forKey: "ksun"); m.setValue(NSNumber(value: s.rawValue), forKey: "kfin"); m.setValue(NSValue(scnVector3: SCNVector3(sunward)), forKey: "ksdir"); dress(m); return m }
    /// Outline materials: their width, fade and ink follow the look.
    static func registerInk(_ m: SCNMaterial) -> SCNMaterial { lock.lock(); inked.add(m); lock.unlock(); dressInk(m); return m }
    private static func dress(_ m: SCNMaterial) {
        let l = look; for (k, v) in [("kha", l.hard.x), ("khb", l.hard.y), ("kkeep", l.keep), ("kfelt", l.felt), ("krim", l.rim), ("kgloss", l.gloss), ("kstyle", l.style.rawValue)] { m.setValue(NSNumber(value: v), forKey: k) }
        // Sugar glass is see-through: racers and kart shells show their own far side and what's behind them. Tyres and scenery stay solid.
        let f = (m.value(forKey: "kfin") as? NSNumber)?.floatValue ?? 1, see = l.style == .glass && f <= Surface.hard.rawValue
        m.transparent.contents = see ? NSColor(white: 0, alpha: 0.72) : nil; m.transparencyMode = see ? .singleLayer : .default // `transparency` alone is ignored by these materials; the transparent slot is not
    }
    private static func dressInk(_ m: SCNMaterial) {
        let l = look; for (k, v) in [("kow", l.width), ("kof", l.fadeFrom), ("kot", l.fadeTo), ("kinkp", l.inkPower), ("kinkw", l.inkMix), ("kinkj", l.jitter), ("kstyle", l.style.rawValue)] { m.setValue(NSNumber(value: v), forKey: k) }
        m.setValue(NSValue(scnVector3: SCNVector3(l.inkScale)), forKey: "kinkm"); m.setValue(NSValue(scnVector3: SCNVector3(l.inkBase)), forKey: "kinkc")
        m.colorBufferWriteMask = l.width > 0 ? .all : []; m.writesToDepthBuffer = l.width > 0
    }
    /// Switches every material to a new look at once.
    static func setLook(_ l: Look) {
        guard l != look else { return }; look = l
          lock.lock(); let all = lit.allObjects, ink = inked.allObjects, hulls = inks.objectEnumerator()?.allObjects as? [SCNMaterial] ?? [], keys = inks.keyEnumerator().allObjects as? [SCNMaterial] ?? []; lock.unlock()
        for m in all { dress(m) }; for m in ink { dressInk(m) }; for m in hulls { dressInk(m) }; for m in keys { refreshInk([m]) }
        Post.refresh()
    }
    /// Which way the sun is, in the world: sugar glass glows where the sun shines through it.
    private(set) static var sunward = simd_normalize(V3(-0.4, 0.7, 0.5))
    static func setSunward(_ d: V3) {
        guard simd_distance(d, sunward) > 0.001 else { return }; sunward = d; let v = NSValue(scnVector3: SCNVector3(d))
        lock.lock(); let all = lit.allObjects; lock.unlock(); for m in all { m.setValue(v, forKey: "ksdir") }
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
    /// `kgloss` adds a rounded studio highlight, as on a vinyl toy. Then the look's own surface (`kstyle`), weighed by what the material is (`kfin`).
    /// `p` is where the fragment is in a space that moves with the thing, and `toP` turns a view-space direction into that space.
    static func shading(_ p: String = "in.kobj", _ toP: String = "scn_node.inverseModelViewTransform") -> String {
        "{ float3 kdl=_lightingContribution.diffuse; float kl=dot(kdl,float3(.2126,.7152,.0722))/max(ksun,.001); float kw=mix(smoothstep(kha,khb,kl),saturate(kl),kkeep); if(kstyle>2.5&&kstyle<3.5) kw=floor(kw*3.+.5)/3.; _output.color.rgb+=_surface.diffuse.rgb*(1.-_surface.metalness)*kdl*(kw/max(kl,.03)-1.); if(kgloss>0.){ float3 kn=normalize(_surface.normal); float kg=pow(saturate(dot(kn,normalize(float3(-.38,.62,.69)))),10.), kb=pow(saturate(dot(kn,normalize(float3(-.3,.5,.81)))),5.); _output.color.rgb=mix(_output.color.rgb,float3(1.,.99,.97),smoothstep(.3,.5,kg)*.85*kgloss*min(ksun,1.)); _output.color.rgb+=float3(1.,.97,.95)*kb*.16*kgloss*min(ksun,1.); }\n"
        + "if(kstyle>.5){ float3 kP=\(p); float3x3 kToP=float3x3(\(toP)[0].xyz,\(toP)[1].xyz,\(toP)[2].xyz);\n" + styles + "\n} }"
    }
    /// Kept for code that only wants the light.
    static let shade = shading()
    /// Each look's surface. Pearl and glass are strongest on hard shells, gentler on plush and scenery, and leave tyres alone.
    private static let styles = """
    float3 kN=normalize(_surface.normal), kV=normalize(_surface.view), kL=normalize((scn_frame.viewTransform*float4(ksdir,0.)).xyz), kH=normalize(kL+kV); float kNV=saturate(dot(kN,kV)), ksn=min(ksun,1.); float3 kd=saturate(_surface.diffuse.rgb);
    float kplu=step(kfin,.5), khar=step(.5,kfin)*step(kfin,1.5), kmet=step(2.5,kfin)*step(kfin,3.5), ksce=step(3.5,kfin);
    if(kstyle<1.5){ // Pearlescent: a milky glaze whose tint drifts through pale pink, mint and lilac with the angle, and a broad soft sheen
      float ka=khar+kmet*.3+kplu*.7+ksce*.45, kf=1.-kNV, kph=kf*1.25+dot(kN,kL)*.22+kN.y*.12+.05; float3 kpa=.8+.2*cos(6.2832*(kph+float3(0.,.33,.67)));
      float3 kc=_output.color.rgb; kc=kc/(1.+.35*kc); // a glaze: bright colours keep room for the tint instead of clipping to white
      float ksp=pow(saturate(dot(kN,kH)),7.); _output.color.rgb=mix(_output.color.rgb,kc*kpa*1.12+kpa*(ksp*.42+kf*kf*.34)*ksn*(.45+.55*saturate(kl*1.5)),ka); }
    else if(kstyle<2.5){ // Watercolor: pigment settles unevenly, and pools along the edge of a shadow
      float kg=kk_n3(kP*1.2)*.65+kk_n3(kP*3.7+3.)*.35; float kb=saturate(1.-abs(kw-.4)*5.); _output.color.rgb*=(.95+.1*kg)*(1.-.14*kb*(1.-ksce*.4)); }
    else if(kstyle<3.5){ // Retro 64: small blocky textures, read without smoothing
      float kt=kk_h3(floor(kP*(ksce>.5?1.1:6.5))); _output.color.rgb*=.95+.1*kt*(1.-kmet); }
    else if(kstyle>4.5){ // Sugar Glass: deeper colour through thick middles, light passing right through thin edges and from behind, clouds suspended inside, frost on top
      float ka=khar+kplu*.9+ksce*.8+kmet*.25; float3 kVo=normalize(kToP*kV); float kin=ksce>.5?.5:kk_n3((kP-kVo*.7)*3.), kfr=kk_h3(floor(kP*40.)); // scenery is mostly far away: no clouds inside, which saves most of the cost
      float kwh=min(kd.r,min(kd.g,kd.b)); float3 ksat=saturate(mix(float3(dot(kd,float3(.2126,.7152,.0722))),kd,1.6)), kdeep=ksat*ksat*ksat*ksat*mix(float3(1.),float3(.42,.6,.86),kwh); // clear sugar looks faintly blue where it's thick
      float3 kbody=mix(mix(ksat,float3(1.),.3),kdeep,saturate(pow(kNV,1.4)*(.35+.9*kin))); float kwr=saturate((kl+.6)/1.6), ktr=pow(saturate(dot(-kV,kL)),3.)*(1.-kNV*.6), kfs=pow(1.-kNV,3.);
      float3 kbq=(kP-kVo*.35)*9.; float kbb=step(.965,kk_h3(floor(kbq)))*smoothstep(.36,.12,length(fract(kbq)-.5))*smoothstep(.2,.8,kNV); // round bubbles, deep inside
      float3 kg=kbody*(.2+.85*kwr*kwr)*clamp(ksun,.35,1.)+ksat*(.08+.75*(1.-kNV)*(1.-kNV)+.12*kin+ktr*2.2*(1.-.6*kwh))*max(ksn,.45)+mix(ksat,float3(1.),.5)*kbb*.6*max(ksn,.4);
      kg*=mix(1.,.6,kwh*kwh); kg+=mix(ksat,float3(1.),.4)*kfs*.75*max(ksn,.35)+float3(1.,.98,.95)*(pow(saturate(dot(kN,kH)),8.)*.16+pow(saturate(dot(kN,kH)),70.)*(.4+2.*kfr*kfr))*ksn*saturate(kl*2.);
      _output.color.rgb=mix(_output.color.rgb,kg,ka); }
    """
    /// The arguments every lit material takes.
    static let arguments = "float ksun;\nfloat kha;\nfloat khb;\nfloat kkeep;\nfloat kfelt;\nfloat krim;\nfloat kgloss;\nfloat kstyle;\nfloat kfin;\nfloat3 ksdir;"
    /// Geometry code for Retro 64: corners snap to a coarse grid on screen, so shapes swim a little as they move, as on a late-90s console.
    static let snap = "if(kstyle>2.5&&kstyle<3.5){ float4 ksv=scn_node.modelViewTransform*float4(_geometry.position.xyz,1.); float ksg=max(-ksv.z,.5)*.0045; ksv.xy=floor(ksv.xy/ksg+.5)*ksg; _geometry.position.xyz=(scn_node.inverseModelViewTransform*ksv).xyz; }"
    /// Geometry modifier: where each point is on the thing itself, for grain that moves with it, then the snap.
    static let place = "#pragma arguments\nfloat kstyle;\n#pragma varyings\nfloat3 kobj;\n#pragma body\nout.kobj=_geometry.position.xyz;\n\(snap)"
    /// Whole modifiers: toon light and the look's surface, then `after`.
    static func modifiers(_ after: String = "") -> [SCNShaderModifierEntryPoint: String] {
        [.geometry: place, .fragment: "#pragma arguments\n\(arguments)\n#pragma declaration\n\(feltCode)\n#pragma body\n\(shade)\n\(after)"]
    }

    // MARK: Felt

    /// Plush things are felt: a soft, fine grain, measured on the thing itself so it moves with it, and gone by the time it's small on screen.
    static let feltCode = """
    static float kk_h3(float3 p){ p=fract(p*.3183099+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
    static float kk_n3(float3 x){ float3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(mix(kk_h3(i),kk_h3(i+float3(1,0,0)),f.x),mix(kk_h3(i+float3(0,1,0)),kk_h3(i+float3(1,1,0)),f.x),f.y),mix(mix(kk_h3(i+float3(0,0,1)),kk_h3(i+float3(1,0,1)),f.x),mix(kk_h3(i+float3(0,1,1)),kk_h3(i+float3(1,1,1)),f.x),f.y),f.z); }
    static float kk_felt(float3 p,float dist,float amt){ float k=smoothstep(26.,9.,dist)*amt; if(k<=0.) return 1.; float n=kk_n3(p*26.)*.6+kk_n3(p*71.+9.)*.4; return 1.+(n-.5)*k; }
    """
    /// Geometry and fragment modifiers for felt, with toon light and `after` (rim and so on).
    static func felt(_ after: String) -> [SCNShaderModifierEntryPoint: String] {
        [.geometry: place,
         .fragment: "#pragma arguments\n\(arguments)\n#pragma declaration\n\(feltCode)\n#pragma body\n\(shade)\n_output.color.rgb*=kk_felt(in.kobj,length(_surface.position),kfelt);\n\(after)"]
    }

    // MARK: Outlines

    /// Outline arguments: width (`kow`, about pixels), where lines fade (`kof` to `kot` metres), and the ink: `pow(colour, kinkp)*kinkm`, mixed `kinkw` toward `kinkc`.
    static let inkArguments = "float kow;\nfloat kof;\nfloat kot;\nfloat kinkp;\nfloat kinkw;\nfloat3 kinkm;\nfloat3 kinkc;\nfloat kinkj;\nfloat kstyle;"
    /// Geometry code that grows the shape outwards by a steady on-screen width. Drawn inside out, it shows only round the edges.
    /// `kinkj` makes the line wander, thick and thin and sometimes gone, as a brush would leave it.
    static let extrude = "{ float4 kvp=scn_node.modelViewTransform*float4(_geometry.position.xyz,1.); float kz=max(-kvp.z,.3); float ksc=length(scn_node.modelTransform[0].xyz); float3 kq=_geometry.position.xyz*ksc; float kj=kinkj>0.?mix(1.,saturate(.35+.8*sin(kq.x*4.7+sin(kq.y*3.9+kq.z*5.3)*2.1+kq.z*2.3))*1.8,kinkj):1.; _geometry.position.xyz+=_geometry.normal*(kow*kj*kz*smoothstep(kot,kof,kz)/max(ksc,.001)); }"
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
                guard m.lightingModel != .constant, m.blendMode != .add, m.transparency > 0.99 || registered(m), !glows(m), m.name != Toon.bare else { continue }; keep.append((e, inkMaterial(for: m))) }
            guard !keep.isEmpty else { continue }
            // SceneKit's own shapes hand out a default-sized mesh until they are first drawn, so the hull is a copy of the shape itself
            let shape = g is SCNSphere || g is SCNCapsule || g is SCNCylinder || g is SCNBox || g is SCNCone || g is SCNTorus || g is SCNTube || g is SCNPyramid
            let h = shape && keep.count == g.elements.count ? g.copy() as! SCNGeometry : SCNGeometry(sources: g.sources, elements: keep.map(\.0)); h.materials = keep.map(\.1)
            let o = SCNNode(geometry: h); o.name = "outline"; o.castsShadow = false; q.addChildNode(o)
        }
    }
    private static func registered(_ m: SCNMaterial) -> Bool { lock.lock(); defer { lock.unlock() }; return lit.contains(m) }
    private static func glows(_ m: SCNMaterial) -> Bool { guard m.emission.intensity >= 1, let c = (m.emission.contents as? NSColor)?.usingColorSpace(.sRGB) else { return false }; return c.redComponent + c.greenComponent + c.blueComponent > 0.05 }
    /// Name a material this to keep it free of outlines: eyes, mouths and whiskers are lines already.
    static let bare = "no outline"
}

/// A drawing style for the whole game. Each has one thing you'd spot at a glance, even in a small picture.
struct Look: Equatable {
    let id: Int, name: String
    /// Shading: where the light splits into lit and shaded, how much of the real gradient is kept, felt grain, rim light and gloss.
    var hard: SIMD2<Float>, keep: Float, felt: Float, rim: Float, gloss: Float
    /// Outlines: width (0 for none), where they fade, and their ink, as in `Toon.ink`.
    var width: Float, fadeFrom: Float, fadeTo: Float, inkPower: Float, inkScale: V3, inkBase: V3, inkMix: Float
    /// The picture as a whole: saturation and contrast on top of each world's, glow, vignette, a tint, and paper grain.
    var saturation: Float, contrast: Float, bloom: Float, vignette: Float, tint: V3, paper: Float
    /// The look's own surface in the shaders, and any drawing over the finished picture (see `Post`). Looks with a screen pass keep `bloom` at 0:
    /// SceneKit's glow and a technique together cost about 1.7 ms a frame, far more than either alone.
    var style: Style = .plain
    /// How much outlines wander, from 0 (steady) to 1 (a brush line that thins out and breaks).
    var jitter: Float = 0
    enum Style: Float { case plain = 0, pearl, wash, retro, riso, glass
        /// The pass drawn over the finished picture, if any.
        var post: String? { switch self { case .wash: "kk_wash"; case .retro: "kk_retro"; case .riso: "kk_riso"; default: nil } }
    }
    /// The look a save asks for. A look that isn't offered, or one from a newer game, opens in Soft Plush.
    static func saved(_ id: Int?) -> Look { all.first { $0.id == id } ?? all[0] }
    /// Every look the game can draw, offered or not. The dev tools render and test all of them.
    static let every = all + extra

    /// The looks offered in Settings.
    static let all = [
        // Fuzzy felt on everything plush, soft light, thin plum lines that fade with distance
        Look(id: 0, name: "Soft Plush", hard: SIMD2(0.03, 0.3), keep: 0.25, felt: 0.2, rim: 1, gloss: 0,
             width: 0.0026, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1, contrast: 0, bloom: 1, vignette: 0.22, tint: V3(1,1,1), paper: 0),
        // A crisp two-tone shadow edge and bold dark lines
        Look(id: 1, name: "Cel Anime", hard: SIMD2(0.15, 0.175), keep: 0.02, felt: 0, rim: 0.45, gloss: 0,
             width: 0.0048, fadeFrom: 60, fadeTo: 130, inkPower: 1, inkScale: V3(0.16,0.14,0.2), inkBase: V3(0.03,0.02,0.06), inkMix: 0.5,
             saturation: 1.14, contrast: 0.1, bloom: 0.8, vignette: 0.08, tint: V3(1,1,1), paper: 0),
        // An illustrated page: paper grain, a soft vignette, very soft light, warm brown lines and quiet pastels
        Look(id: 2, name: "Storybook", hard: SIMD2(-0.25, 0.65), keep: 0.6, felt: 0, rim: 0.3, gloss: 0,
             width: 0.0017, fadeFrom: 30, fadeTo: 70, inkPower: 1, inkScale: V3(0.34,0.24,0.17), inkBase: V3(0.2,0.1,0.05), inkMix: 0.65,
             saturation: 0.86, contrast: -0.03, bloom: 0.6, vignette: 0.45, tint: V3(1.04,1.0,0.92), paper: 0.6),
        // No lines at all; smooth shading and round glossy highlights
        Look(id: 3, name: "Clay Toy", hard: SIMD2(-0.1, 0.8), keep: 0.9, felt: 0, rim: 0.4, gloss: 1,
             width: 0, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1.12, contrast: 0.1, bloom: 1.1, vignette: 0.12, tint: V3(1.01,1,1.01), paper: 0),
        // Strong colour, a glowing rim and bold lines in a deeper shade of each colour
        Look(id: 4, name: "Candy Pop", hard: SIMD2(0.05, 0.22), keep: 0.2, felt: 0, rim: 3.4, gloss: 0,
             width: 0.0038, fadeFrom: 45, fadeTo: 95, inkPower: 1.9, inkScale: V3(0.7,0.55,0.75), inkBase: V3(0.12,0,0.14), inkMix: 0.1,
             saturation: 1.5, contrast: 0.1, bloom: 1.25, vignette: 0.14, tint: V3(1.02,0.98,1.03), paper: 0),
    ]

    /// Looks that are built and still compile, but aren't offered in Settings for now. Add one to `all` to offer it again.
    static let extra = [
        // Painted on rough paper: washes that pool at edges and shadows, brush lines that wander and break
        Look(id: 5, name: "Watercolor", hard: SIMD2(-0.2, 0.7), keep: 0.5, felt: 0, rim: 0.15, gloss: 0,
             width: 0.0024, fadeFrom: 30, fadeTo: 72, inkPower: 1.5, inkScale: V3(0.55,0.48,0.6), inkBase: V3(0.1,0.12,0.22), inkMix: 0.3,
             saturation: 0.96, contrast: 0, bloom: 0, vignette: 0.16, tint: V3(1.02,1,0.96), paper: 0, style: .wash, jitter: 1),
        // A late-90s console: a small picture blown up with square pixels, few colours with a fine dither, stepped light, swimming corners and thick fog
        Look(id: 6, name: "Retro 64", hard: SIMD2(0.1, 0.35), keep: 0.1, felt: 0, rim: 0, gloss: 0,
             width: 0, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1.3, contrast: 0.12, bloom: 0, vignette: 0, tint: V3(1,1,1), paper: 0, style: .retro),
        // A two-drum print: three inks in halftone dots, slightly out of register, overprinting into dark shadows on warm paper
        Look(id: 7, name: "Risograph", hard: SIMD2(0.05, 0.35), keep: 0.25, felt: 0, rim: 0.2, gloss: 0,
             width: 0.0016, fadeFrom: 30, fadeTo: 70, inkPower: 1, inkScale: V3(0.2,0.2,0.3), inkBase: V3(0.02,0.03,0.1), inkMix: 0.4,
             saturation: 1.1, contrast: 0.08, bloom: 0, vignette: 0, tint: V3(1,1,1), paper: 0, style: .riso),
        // Sculpted candy: frosted coloured glass, glowing from inside, deeper in the middle and bright at the edges
        Look(id: 8, name: "Sugar Glass", hard: SIMD2(-0.3, 0.9), keep: 0.7, felt: 0, rim: 0.5, gloss: 0,
             width: 0, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1.12, contrast: 0.08, bloom: 1.0, vignette: 0.14, tint: V3(1,1,1.03), paper: 0, style: .glass),
        // Clay Toy's smooth round shading and no lines, glazed like porcelain: a milky sheen that drifts through pastel tints as things turn
        Look(id: 9, name: "Pearlescent", hard: SIMD2(-0.1, 0.8), keep: 0.9, felt: 0, rim: 0.3, gloss: 0.45,
             width: 0, fadeFrom: 38, fadeTo: 80, inkPower: 1, inkScale: V3(0.42,0.36,0.44), inkBase: V3(0.09,0.05,0.12), inkMix: 0.3,
             saturation: 1.0, contrast: 0.05, bloom: 1.15, vignette: 0.1, tint: V3(1.02,1,1.03), paper: 0, style: .pearl),
    ]
}
