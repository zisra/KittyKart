import SceneKit

/// Metal snippets. Each world bakes its own palette into them as constants.
struct Shaders {
    let t: Theme, length: Float
    private func v(_ c: V3) -> String { "float3(\(c.x),\(c.y),\(c.z))" }
    private func c(_ h: Int) -> String { v(lin(h)) }

    /// A world with an evening blends three skies, and every material that looks at the sky is told the time.
    private func blend(_ a: Int, _ m: Int, _ b: Int) -> String { "mix(mix(\(c(a)),\(c(m)),saturate(kev*2.)),\(c(b)),saturate(kev*2.-1.))" }
    private func clockwork(_ m: SCNMaterial) -> SCNMaterial {
        guard let k = t.dusk, var s = m.shaderModifiers else { return m }
        let low = simd_normalize(V3(t.sun.x, k.sunY.0, t.sun.z)), high = simd_normalize(V3(t.sun.x, k.sunY.1, t.sun.z)), sun = "normalize(mix(mix(\(v(low)),\(v(t.sun)),saturate(kev*2.)),\(v(high)),saturate(kev*2.-1.)))"
        for (e, code) in s { var q = code; if e == .geometry { continue }
            for (a, b) in [("kk_sky(float3 d)","kk_sky(float3 d,float kev)"),("kk_fog(float3 col,float3 wp,float3 cam)","kk_fog(float3 col,float3 wp,float3 cam,float kev)"),("kk_fog(_output.color.rgb,kwp,kcam)","kk_fog(_output.color.rgb,kwp,kcam,kev)"),("kk_fog(col,kwp,kcam)","kk_fog(col,kwp,kcam,kev)"),("kk_sky(normalize(d))","kk_sky(normalize(d),kev)"),("kk_sky(R)","kk_sky(R,kev)"),("kk_sky(d)","kk_sky(d,kev)"),("kk_sky(float3(0,.25,0))","kk_sky(float3(0,.25,0),kev)"),
                (v(t.sun), sun), (c(t.zenith), blend(k.zenith.0, t.zenith, k.zenith.1)), (c(t.mid), blend(k.mid.0, t.mid, k.mid.1)), (c(t.horizon), blend(k.horizon.0, t.horizon, k.horizon.1)), (c(t.sunColor), blend(k.sunColor.0, t.sunColor, k.sunColor.1)), (c(t.cloudLit), blend(k.lit.0, t.cloudLit, k.lit.1)), (c(t.cloudShade), blend(k.shade.0, t.cloudShade, k.shade.1))] { q = q.replacingOccurrences(of: a, with: b) }
            s[e] = q }
        let host: SCNShaderModifierEntryPoint = s[.surface] != nil ? .surface : .fragment; if s[host]!.contains("#pragma arguments\n") { s[host] = s[host]!.replacingOccurrences(of: "#pragma arguments\n", with: "#pragma arguments\nfloat kev;\n") } else { s[host] = "#pragma arguments\nfloat kev;\n" + s[host]! }
        m.shaderModifiers = s; m.setValue(NSNumber(value: Float(0.5)), forKey: "kev"); return m
    }

    private var noiseCode: String { """
    static float kk_h(float2 p){ float3 q=fract(float3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
    static float kk_n(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(kk_h(i),kk_h(i+float2(1,0)),f.x),mix(kk_h(i+float2(0,1)),kk_h(i+float2(1,1)),f.x),f.y); }
    static float kk_f(float2 p){ float s=0.,a=.5; for(int i=0;i<5;i++){ s+=a*kk_n(p); p=float2(1.6*p.x+1.2*p.y,1.6*p.y-1.2*p.x)+7.1; a*=.5; } return s; }
    static float3 kk_sky(float3 d){
      float h=d.y; float3 c=mix(\(c(t.horizon)),\(c(t.mid)),smoothstep(0.,.26,h)); c=mix(c,\(c(t.zenith)),smoothstep(.16,.8,h)); c=mix(c,\(c(t.below)),smoothstep(0.,-.22,h));
      float s=max(dot(d,\(v(t.sun))),0.); return c+\(c(t.sunColor))*(pow(s,5.)*.35+pow(s,48.)*.9)*\(t.glow);
    }
    static float3 kk_fog(float3 col,float3 wp,float3 cam){
      float3 d=wp-cam; float l=length(d); d/=max(l,.001); float f=1.-exp(-pow(l*\(t.fog),1.45)); d.y=max(d.y*.6,.015); return mix(col,kk_sky(normalize(d)),f);
    }
    """ }
    private let cam = "float3 kcam=scn_frame.inverseViewTransform[3].xyz; float3 kwp=(scn_frame.inverseViewTransform*float4(_surface.position,1.)).xyz;"

    // MARK: Materials
    private func base(_ model: SCNMaterial.LightingModel, rough: CGFloat = 0.9) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = model
        m.diffuse.contents = Shaders.white           // a texture must be present for texcoords to reach the shader
        m.roughness.contents = NSNumber(value: Double(rough)); m.metalness.contents = NSNumber(value: 0)
        m.setValue(NSNumber(value: Float(0)), forKey: "gtime")
        return m
    }
    private static let white = drawImage(4, 4) { $0.setFillColor(.white); $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }

    private let wind = """
    #pragma arguments
    float gtime;
    float4 kcheer;
    float kstyle;
    #pragma body
    float kw=_geometry.texcoords[0].x; float3 kp=_geometry.position.xyz;
    if(kw>=10.){ float kn=kcheer.w>0.?max(kcheer.z,smoothstep(44.,14.,length(kp.xz-kcheer.xy))):.25; _geometry.position.y+=abs(sin(gtime*5.+(kw-10.)*6.3))*(.16+.86*kn); } // the crowd
    else if(kw<=-5.){ float z=kw<=-15.?.2:1.; float a=fract(-kw-5.+gtime*(z<1.?.3:.13)), r=sin(3.1416*min(a*1.02,1.))*(.3+a*.8); _geometry.position.xyz+=(_geometry.normal*r+float3(a*a*2.6+sin(gtime*.8+a*5.)*.3*a,a*6.2,a*.8))*z; } // chimney smoke
    else if(kw>0.){ float g=.6+.4*sin(gtime*.5+kp.x*.02); _geometry.position.x+=kw*g*(sin(gtime*1.7+kp.x*.13+kp.z*.1)*.22+sin(gtime*4.3+kp.x*.9+kp.y)*.06); _geometry.position.z+=kw*g*(cos(gtime*1.4+kp.z*.15)*.16+sin(gtime*3.7+kp.z*.8)*.05); }
    else if(kw<0.){ _geometry.position.y+=-kw*sin(gtime*.9+floor(kp.x*.04)*1.3+floor(kp.z*.04)*2.1); }
    \(Toon.snap)
    """

    // MARK: Focus
    /// Guides the eye with light: full sun by the road, then gentler colour and contrast further out. `kfocus` rises with speed.
    /// `kroad` is a small map of the distance to the road, so this costs one texture read.
    static let mapSize: Float = 760, mapReach: Float = 90
    private var calmArguments: String { t.calm > 0 ? "texture2d<float> kroad;\nfloat kfocus;" : "" }
    private var calmDeclaration: String { t.calm > 0 ? "static float kk_away(texture2d<float> m,float3 p){ constexpr sampler s(filter::linear,address::clamp_to_edge); return m.sample(s,p.xz/\(Shaders.mapSize)+.5).r*\(Shaders.mapReach); }" : "" }
    private var calm: String { t.calm > 0 ? """
        { constexpr float3 kinto=\(v(t.calmInto)); float kq1=smoothstep(\(t.halfWidth + 1.5),58.,kk_away(kroad,kwp)), kq2=kq1*(.55+.45*kfocus)*\(t.calm); float3 kc=_output.color.rgb; float kl=dot(kc,float3(.2126,.7152,.0722));
          \(t.night || t.road == .snow ? "" : "float kgr=smoothstep(1.1,1.7,kc.g/max(kc.r,.02)); kc*=mix(float3(1.),float3(.8,.83,1.12),kgr*(1.-kq1*.7));") // grass never outshines the road
          kc=mix(kc,float3(kl),.1*kq2); kc=mix(kc,kinto,.21*kq2); _output.color.rgb=kc; }
        """ : "" }

    /// Trees, houses, crowds: vertex colour, optional glow, a soft rim of sky light, then distance haze.
    func props(doubleSided: Bool = false) -> SCNMaterial {
        let m = base(.physicallyBased, rough: 0.82); m.isDoubleSided = doubleSided
        m.shaderModifiers = [.geometry: wind,
            .surface: t.lampsWait ? "#pragma arguments\nfloat klit;\n#pragma body\nfloat kgw=_surface.diffuseTexcoord.y; if(kgw>=99.){ float kbig=step(4999.,kgw), ks=kgw-(kbig>0.?5000.:100.); kgw=(ks>\(length - 80)?1.:smoothstep(0.,12.,klit-ks))*(kbig>0.?1.15:4.9)+.1; } _surface.emission.rgb+=_surface.diffuse.rgb*kgw;" : "#pragma body\n_surface.emission.rgb+=_surface.diffuse.rgb*_surface.diffuseTexcoord.y;",
            .fragment: "#pragma arguments\n\(Toon.arguments)\n\(calmArguments)\n#pragma declaration\n\(noiseCode)\n\(Toon.feltCode)\n\(calmDeclaration)\n#pragma body\n\(cam)\n\(Toon.shading("kwp", "scn_frame.inverseViewTransform"))\n_output.color.rgb*=kk_felt(kwp,length(_surface.position),kfelt);\nfloat kre=pow(1.-saturate(dot(_surface.normal,_surface.view)),3.); _output.color.rgb+=_surface.diffuse.rgb*kre*kk_sky(float3(0,.25,0))*.45*krim; \(calm) _output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        m.setValue(NSValue(scnVector4: SCNVector4(0, 0, 0, 0)), forKey: "kcheer"); if t.lampsWait { m.setValue(NSNumber(value: Float(1e6)), forKey: "klit") }
        return clockwork(Toon.register(m, .scenery))
    }
    /// Outlines for the scenery, in the same style as the karts': they sway with the wind, and fade into the haze.
    func outline() -> SCNMaterial {
        let m = base(.constant); m.cullMode = .front
        m.shaderModifiers = [.geometry: wind.replacingOccurrences(of: "float kstyle;\n", with: "").replacingOccurrences(of: "#pragma arguments\n", with: "#pragma arguments\n\(Toon.inkArguments)\n") + "\n" + Toon.extrude,
            .fragment: "#pragma arguments\n\(Toon.inkArguments)\n#pragma declaration\n\(noiseCode)\n#pragma body\n\(cam)\nfloat3 col=\(Toon.inkCode.replacingOccurrences(of: "KC", with: "_surface.diffuse.rgb")); _output.color.rgb=kk_fog(col,kwp,kcam);"]
        m.setValue(NSValue(scnVector4: SCNVector4(0, 0, 0, 0)), forKey: "kcheer")
        return clockwork(Toon.registerInk(m))
    }
    /// Drifts of tiny flowers, painted into nearby grass.
    private var petals: String { """
        if(kd<75.&&kg>.1){ float2 fq=kq.xz*1.5, fi=floor(fq); float fr=kk_h(fi+3.), bed=smoothstep(.5,.72,kk_n(kq.xz*.085+8.)); float2 fo=(float2(kk_h(fi+11.),kk_h(fi+23.))-.5)*.55;
            float fd=smoothstep(.17,.11,length(fract(fq)-.5-fo))*step(1.-bed*.6,fr)*smoothstep(75.,35.,kd)*kg\(t.calm > 0 ? "*smoothstep(\(t.halfWidth + 4),\(t.halfWidth + 13),kk_away(kroad,kq))" : ""); float fp=kk_h(fi+41.);
            _surface.diffuse.rgb=mix(_surface.diffuse.rgb,fp<.4?\(c(t.petals[0])):fp<.75?\(c(t.petals[1])):\(c(t.petals[2])),fd*.9); }
        """ }
    func terrain() -> SCNMaterial {
        let m = base(.physicallyBased, rough: t.road == .snow ? 0.82 : 0.95)
        let sparkle = t.road == .snow ? "float ks=kk_h(floor(kwp.xz*9.)); _output.color.rgb+=step(.9975,ks)*pow(.5+.5*sin(gtime*2.+ks*9000.+kcam.x),8.)*1.6;" : ""
        if t.lampsWait { m.setValue(NSNumber(value: Float(1e6)), forKey: "klit") }
        m.shaderModifiers = [.surface: """
            #pragma arguments
            float gtime;
            \(t.lampsWait ? "float klit;" : "")
            \(calmArguments)
            #pragma declaration
            \(noiseCode)
            \(calmDeclaration)
            #pragma body
            float3 kq=(scn_frame.inverseViewTransform*float4(_surface.position,1.)).xyz;
            float kd=length(_surface.position); float k1=kk_f(kq.xz*.11), k2=kk_n(kq.xz*float2(2.6,3.1)), k3=kk_n(kq.xz*9.);
            float kg=smoothstep(1.05,1.35,_surface.diffuse.g/max(_surface.diffuse.r,.02));
            \(t.road == .snow ? "_surface.diffuse.rgb*=mix(float3(.84,.91,1.02),float3(1.04,1.,1.),smoothstep(.28,.68,kk_n(kq.xz*.031+2.)*.65+k1*.45)); k1=.35+k1*.3;" : "") _surface.diffuse.rgb*=mix(.8,1.2,k1)*mix(1.,mix(.92,1.07,k2)*mix(.95,1.04,k3),exp(-kd*.02));
            \(t.petals.isEmpty ? "" : "_surface.diffuse.rgb*=mix(float3(1.),mix(float3(.86,1.,1.1),float3(1.22,1.06,.72),smoothstep(.3,.7,kk_n(kq.xz*.027+5.))),kg*.8); \(petals)")
            float kgl=_surface.diffuseTexcoord.y; \(t.lampsWait ? "if(kgl>0.) kgl*=_surface.diffuseTexcoord.x>\(length - 80)?1.:smoothstep(0.,12.,klit-_surface.diffuseTexcoord.x);" : "") _surface.emission.rgb+=_surface.diffuse.rgb*(kgl>0.?kgl*\(c(0xFFB066))*2.2:-kgl*float3(.72,.78,1.)); // lamplight, or moonlight on far snow
            """,
            .fragment: "#pragma body\n\(cam)\n\(sparkle)\n\(calm)\n_output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        return clockwork(m)
    }
    func road() -> SCNMaterial {
        let m = base(.physicallyBased, rough: t.road == .snow ? 0.8 : t.road == .cosmic ? 0.9 : 0.82) // matt enough that the sun never whites out the road
        let pattern: String
        switch t.road {
        case .tarmac, .beach: pattern = """
            kcol=mix(kA,kB,kk_f(float2(ku,kv)*.5)); kcol*=.9+.2*kk_n(float2(ku,kv)*11.); kcol*=1.-.13*exp(-pow((ka-3.)/1.2,2.));
            \(t.road == .beach ? "float sn=kk_f(float2(ku*.3,kv*.12)+4.)+smoothstep(4.,9.,ka)*.28; kcol=mix(kcol,\(c(t.low)),smoothstep(.62,.84,sn)*.55);" : "")
            """
        case .cobble: pattern = """
            float2 q=float2(ku*.95,kv*.8); q.x+=.5*fmod(floor(q.y),2.); float2 id=floor(q),f=fract(q)-.5; float e=max(abs(f.x),abs(f.y)); float r=kk_h(id);
            kcol=mix(kA,kB,r)*(.92+.14*r); float gap=smoothstep(.5,.4,e+.04*kk_n(q*6.)); kcol*=mix(.64,1.,gap); _surface.roughness=mix(.95,.5,gap*r);
            """
        case .snow: pattern = """
            kcol=mix(kA,kB,kk_f(float2(ku*.8,kv*.2))); float tr=exp(-pow((ka-3.)/.9,2.)); kcol*=1.-.2*tr*(.6+.4*kk_n(float2(ku*3.,kv*5.)));
            kcol=mix(kcol,\(c(0x8FD0F2)),smoothstep(.58,.72,kk_f(float2(ku,kv)*.16+9.))*.6); _surface.roughness=mix(.85,.6,smoothstep(.58,.72,kk_f(float2(ku,kv)*.16+9.)));
            """
        case .cosmic: pattern = """
            float w=ku/kH*.5+.5; float3 rain=.55+.45*cos(6.283*(w*.8+kv*.004-gtime*.05+float3(0.,.33,.67))); kcol=mix(kA,kB,kk_f(float2(ku,kv)*.15+gtime*.06));
            float lane=abs(fract(ku/kH*2.5+.5)-.5); kem+=rain*(.16+.9*smoothstep(.05,.0,lane)*.55);
            float flow=fract(kv*.03-gtime*.7); kem+=rain*smoothstep(.0,.06,flow)*smoothstep(.22,.06,flow)*.28;
            float2 sg=float2(ku*1.6,kv*.8); float sh=kk_h(floor(sg)); kem+=step(.986,sh)*smoothstep(.16,.0,length(fract(sg)-.5))*(.5+.5*sin(gtime*3.+sh*900.))*2.;
            """
        }
        let cosmic = t.road == .cosmic
        m.shaderModifiers = [
            .geometry: "#pragma varyings\nfloat4 kdat;\n#pragma body\nout.kdat=_geometry.color; _geometry.color=float4(1.);",
            .surface: """
            #pragma arguments
            float gtime;
            \(t.lampsWait ? "float klit;" : "")
            #pragma declaration
            \(noiseCode)
            #pragma body
            float ku=_surface.diffuseTexcoord.x, kv=_surface.diffuseTexcoord.y, ka=abs(ku), kH=\(t.halfWidth); float kaa=fwidth(ku)+.01, kab=fwidth(kv)+.01;
            float3 kA=\(c(t.roadA)), kB=\(c(t.roadB)), kcol, kem=float3(0.);
            \(pattern)
            float kbr=\(cosmic ? "0." : "smoothstep(.4,.6,in.kdat.r)");
            if(kbr>0.){ float pv=kv/1.15,id=floor(pv),f=fract(pv); float3 wd=\(c(0xB98A62))*(.72+.5*kk_h(float2(id,3.)))*(.84+.3*kk_n(float2(ku*.7+id*7.,kv*9.))); wd*=mix(.35,1.,smoothstep(0.,.05+kab,f)*smoothstep(1.,.95-kab,f)); kcol=mix(kcol,wd,kbr); _surface.roughness=mix(_surface.roughness,.82+.08*kk_h(float2(id,5.)),kbr); } // planks are matte wood, plank by plank: nothing of the stones beneath may shine through
            float3 kln=\(c(0xFFF6E6)); float kwear=.72+.28*kk_n(float2(ku,kv)*3.);
            \(cosmic ? "" : "float dash=smoothstep(.14+kaa,.14,ka)*smoothstep(4.6+kab,4.6,abs(fmod(kv,11.)-5.5)*2.); float edg=smoothstep(.13+kaa,.13,abs(ka-(kH-.75))); kcol=mix(kcol,kln,max(dash,edg)*.85*kwear*(1.-kbr));")
            float kk=smoothstep(kH-kaa,kH,ka); float3 kst=mix(\(c(t.kerbA)),\(c(t.kerbB)),smoothstep(.5-kab,.5+kab,abs(fract(kv/5.)-.5)*2.)); kcol=mix(kcol,kst,kk); kem+=kst*kk*\(cosmic ? ".85" : t.night ? "0.25" : "0.");
            float ksv=kv>\(length/2)?kv-\(length):kv; float kck=step(abs(ksv),2.4)*(1.-kk); float2 cq=floor(float2(ku,ksv+2.4)/1.2); kcol=mix(kcol,fmod(abs(cq.x+cq.y),2.)<.5?float3(.95):\(c(0x3B2E52)),kck); kem*=1.-kck*.8;
            _surface.diffuse.rgb=kcol\(t.calm > 0 ? "*float3(1.13,1.09,1.02)" : ""); _surface.emission.rgb+=kem+kcol*in.kdat.g*\(c(0xFFB066))*2.6\(t.lampsWait ? "*(kv>\(length - 80)?1.:smoothstep(0.,12.,klit-kv))" : "");
            \(t.road == .snow ? "_surface.diffuse.rgb*=1.-.42*in.kdat.b; _surface.emission.rgb+=kcol*in.kdat.b*float3(.16,.34,.5);" : "") // blue light in the ice cave
            """,
            .fragment: "#pragma body\n\(cam)\n_output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        if t.lampsWait { m.setValue(NSNumber(value: Float(1e6)), forKey: "klit") }
        return clockwork(m)
    }
    /// Boost pads: glowing chevrons that run forwards.
    func pad() -> SCNMaterial {
        let m = base(.constant)
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            #pragma transparent
            #pragma body
            float2 q=_surface.diffuseTexcoord; float x=abs(q.x-.5)*2.; float w=fract(q.y*2.6+x*.55-gtime*1.9); float a=smoothstep(.0,.08,w)*smoothstep(.5,.4,w);
            float e=smoothstep(1.,.9,x)*smoothstep(0.,.05,q.y)*smoothstep(1.,.95,q.y); float3 col=mix(\(c(t.accent2)),\(c(t.accent)),q.y); float al=e*(.34+.66*a);
            _output.color=float4(col*(.7+2.4*a)*al,al);
            """]
        m.blendMode = .alpha; m.writesToDepthBuffer = false
        return m
    }
    func water() -> SCNMaterial {
        let m = base(.constant)
        let lit = t.night ? 0.55 : 1.0
        m.shaderModifiers = [
            .geometry: "#pragma varyings\nfloat4 kdat;\n#pragma body\nout.kdat=_geometry.color; _geometry.color=float4(1.);",
            .fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            static float kk_w(float2 p,float t){ return kk_f(p*.11+float2(t*.10,t*.05))+.5*kk_n(p*.5-float2(t*.35,t*.2))+.22*kk_n(p*1.5+float2(t*.6,-t*.5)); }
            #pragma transparent
            #pragma body
            \(cam)
            float dep=in.kdat.r; float2 p=kwp.xz; float l=length(kwp-kcam); float e=.12+l*.004; float h=kk_w(p,gtime);
            float amp=.34/(1.+l*.006); float3 N=normalize(float3((h-kk_w(p+float2(e,0),gtime))/e*amp,1.,(h-kk_w(p+float2(0,e),gtime))/e*amp));
            float3 V=normalize(kwp-kcam), R=reflect(V,N); R.y=abs(R.y)+.02; R=normalize(R);
            float fr=.03+.97*pow(1.-max(dot(-V,N),0.),5.);
            float3 body=mix(\(c(t.shallow)),\(c(t.deep)),smoothstep(0.,.62,dep))*\(lit);
            float ca=pow(1.-abs(kk_n(p*.55+gtime*.3)-kk_n(p*.6-gtime*.25+5.)),9.); body+=\(c(t.shallow))*ca*.5*(1.-smoothstep(0.,.4,dep))*\(lit);
            float3 col=mix(body,kk_sky(R),saturate(fr*.92));
            float sp=max(dot(R,\(v(t.sun))),0.); col+=\(c(t.sunColor))*(pow(sp,260.)*\(t.night ? "1.3" : "7.")+pow(sp,28.)*\(t.night ? ".16" : ".35"));
            float band=sin(dep*62.-gtime*1.5+kk_n(p*.22)*5.); float foam=smoothstep(.075,.0,dep)+smoothstep(.2,.02,dep)*smoothstep(.55,.95,band)*.7; foam*=smoothstep(.25,.62,kk_f(p*.85+gtime*.12)); col=mix(col,float3(.97,.99,1.)*\(t.night ? 0.5 : 0.95),saturate(foam));
            float al=mix(.35,.98,smoothstep(0.,.2,dep)); al=max(al,max(saturate(foam),fr))*smoothstep(0.,.012,dep); col=kk_fog(col,kwp,kcam);
            _output.color=float4(col*al,al);
            """]
        m.blendMode = .alpha
        return clockwork(m)
    }
    /// Shallow rainwater that mirrors the sky.
    func puddle() -> SCNMaterial {
        let m = base(.constant)
        m.shaderModifiers = [.geometry: "#pragma varyings\nfloat4 kdat;\n#pragma body\nout.kdat=_geometry.color; _geometry.color=float4(1.);", .fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            #pragma transparent
            #pragma body
            \(cam)
            float2 q=_surface.diffuseTexcoord; float r=length(q)+(kk_n(q*2.6+in.kdat.r)-.5)*.5; float al=smoothstep(.86,.78,r); if(al<.004) discard_fragment();
            float2 w=kwp.xz*2.4; float3 N=normalize(float3((kk_n(w+gtime*.7)-.5)*.1,1.,(kk_n(w-gtime*.6+9.)-.5)*.1)), V=normalize(kwp-kcam), R=reflect(V,N); R.y=abs(R.y)+.05; R=normalize(R);
            float fr=.35+.65*pow(1.-max(dot(-V,N),0.),2.); float3 col=mix(\(c(t.roadA))*.5,kk_sky(R),fr); col+=float3(1.)*smoothstep(.7,.78,r)*.12; col=kk_fog(col,kwp,kcam); al*=.9; _output.color=float4(col*al,al);
            """]
        m.blendMode = .alpha; m.writesToDepthBuffer = false
        return clockwork(m)
    }
    /// The floor of drifting cloud under the Skyway.
    func cloudSea() -> SCNMaterial {
        let m = base(.constant)
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            static float kk_puff(float2 p){ float2 i=floor(p),f=fract(p); float s=0.; for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ float2 o=float2(x,y), c=i+o; float2 q=o+float2(kk_h(c),kk_h(c+17.))*.8-f; float k=max(0.,1.-dot(q,q)*.95); s+=k*k*k; } return min(1.,pow(s,.55)); } // round heaps, melted together
            #pragma body
            \(cam)
            float2 p=kwp.xz*.0125+gtime*.004; float2 w=float2(kk_n(p*1.3+4.),kk_n(p*1.3+9.))*.7; float2 S=\(v(t.sun)).xz*.2; float far=smoothstep(900.,250.,length(kwp-kcam));
            float b=kk_puff(p+w)+.42*kk_puff(p*2.3+w+5.)*far, sh=kk_puff(p+w+S)+.42*kk_puff(p*2.3+w+5.+S*1.6)*far; float lit=saturate(b*.62+(b-sh)*.9);
            float3 col=mix(\(c(0x5E54B4)),\(c(0xC79ADC)),smoothstep(.05,.95,lit)); col=mix(col,\(c(0x8AA0E4)),smoothstep(.45,.75,kk_n(p*.6+20.))*.45); _output.color=float4(kk_fog(col,kwp,kcam),1.);
            """]
        return m
    }
    /// Cloud cards: soft light from the sun's side, a cool underside, and a glowing edge when the sun is behind.
    func cloud() -> SCNMaterial {
        let m = base(.constant); m.setValue(SCNMaterialProperty(contents: CloudArt.texture as Any), forKey: "kcl")
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            texture2d<float> kcl;
            #pragma declaration
            \(noiseCode)
            #pragma transparent
            #pragma body
            \(cam)
            constexpr sampler ks(filter::linear,mip_filter::linear); float4 q=kcl.sample(ks,_surface.diffuseTexcoord); if(q.a<.004) discard_fragment();
            float3 F=normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0.)).xyz), R=normalize(cross(float3(0,1,0),F)), U=cross(F,R), S=\(v(t.sun));
            float2 nn=q.xy*2.-1.; float nz=sqrt(saturate(1.-dot(nn,nn))); float3 N=normalize(R*nn.x+U*nn.y+F*nz), d=normalize(kwp-kcam);
            float l=dot(N,S)*.5+.5; float lit=smoothstep(.22,.86,l*.5+q.b*.42+N.y*.14+.1); float3 col=mix(\(c(t.cloudShade)),\(c(t.cloudLit)),lit);
            col+=\(c(t.sunColor))*(pow(saturate(dot(d,S)),8.)*(1.-q.a*.75)*.8+pow(saturate(l),5.)*.07);
            float far=length(kwp-kcam); d.y=max(d.y,.02); col=mix(col,kk_sky(d),.06+.46*smoothstep(450.,1700.,far)); float al=q.a*\(t.cloudSolid); _output.color=float4(col*al,al);
            """]
        m.blendMode = .alpha; m.writesToDepthBuffer = false
        return clockwork(m)
    }
    func sky() -> SCNMaterial {
        let m = base(.constant); m.cullMode = .front; m.writesToDepthBuffer = false // drawn after the scenery, so hidden sky costs nothing
        let disc = t.moon ? """
            float3 sx=normalize(cross(S,float3(0,1,0))), sy=cross(sx,S); float2 mp=float2(dot(d,sx),dot(d,sy))/.085; float mr=length(mp);
            if(dot(d,S)>0.){ float body=smoothstep(1.,.97,mr); float cr=kk_f(mp*2.2+3.)*.5+kk_n(mp*5.)*.2; col=mix(col,\(c(0xFFF0D4))*(1.2-cr*.85)*(.75+.25*sqrt(max(0.,1.-mr*mr))),body); col+=\(c(t.sunColor))*exp(-max(mr-1.,0.)*1.5)*.35*(1.-body); }
            """ : "float sd=dot(d,S); col+=\(c(t.sunColor))*(smoothstep(.9989,.9995,sd)*\(t.sunDisc)+exp(-max(1.-sd,0.)*420.)*.55);"
        if t.aurora > 0 { m.setValue(NSNumber(value: Float(1)), forKey: "kshow") }
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            \(t.aurora > 0 ? "float kshow;" : "")
            #pragma declaration
            \(noiseCode)
            static float kk_stars(float3 d,float s,float t){ float2 p=float2(atan2(d.x,d.z)*s,asin(clamp(d.y,-1.,1.))*s*1.3); float2 i=floor(p),f=fract(p)-.5; float r=kk_h(i); float2 o=float2(kk_h(i+7.),kk_h(i+13.))-.5; return step(.82,r)*smoothstep(.09*fract(r*37.)+.02,0.,length(f-o*.7))*(.55+.45*sin(t*(1.+r*3.)+r*99.)); }
            #pragma body
            \(cam)
            float3 d=normalize(kwp-kcam), S=\(v(t.sun)); float3 col=kk_sky(d); float up=smoothstep(.02,.3,d.y);
            if(\(t.nebula)>0.){ float2 q=d.xz/(1.2+d.y*.6)*2.; float a=kk_f(q*1.3+3.), b=kk_f(q*2.1+a*2.4+gtime*.008); col+=(\(c(0xFF5FC0))*pow(b,2.2)*1.5+\(c(0x3FC8FF))*pow(kk_f(q*1.7-a*1.9+8.),3.)*1.9)*\(t.nebula)*smoothstep(-.2,.35,d.y); }
            if(\(t.starry)>0.) col+=(kk_stars(d,34.,gtime)*1.6+kk_stars(d,70.,gtime)*.8)*\(t.starry)*smoothstep(-.02,.3,d.y);
            if(\(t.aurora)>0.&&d.y>.03){ // curtains: one slow bend shared by every layer, so they hang straight and stay smooth
              float2 q0=d.xz/(d.y+.16); float w=kk_n(q0*.5+float2(gtime*.02,3.))+.5*kk_n(q0*1.1-float2(gtime*.015,0.)); float3 au=float3(0.);
              for(int i=0;i<9;i++){ float k=float(i)/8.; float2 q=q0*(.6+k*.5); float r=1.-abs(kk_n(q*float2(1.25,.6)+w*1.9+gtime*.035)-.5)*2.; r*=r; r*=r; au+=mix(\(c(0x46F5B4)),\(c(0xB47CFF)),k)*r*exp(-k*2.); }
              col+=au*.17*smoothstep(.03,.3,d.y)*\(t.aurora > 0 ? "kshow*mix(float3(1.),float3(1.25,.9,1.3),saturate(kshow-1.))" : "0."); }
            \(disc)
            if(up>0.){ float2 cp=d.xz/(d.y+.16)*.8+float2(gtime*.005,gtime*.0025); float kb=kk_n(cp*1.5)*.5, cf=kk_f(cp+kb), cov=\(1 - t.cloudCover); float ca=smoothstep(cov,cov+.42,cf)*up;
            float cl=saturate((cf-kk_n(cp+S.xz*.2+kb))*1.6+.6); col=mix(col,mix(\(c(t.cloudShade)),\(c(t.cloudLit)),cl)+\(c(t.sunColor))*pow(max(dot(d,S),0.),10.)*.5,ca*\(t.wisps)); }
            _output.color=float4(col,1.);
            """]
        return clockwork(m)
    }

    /// The sky again, on the CPU, for reflections and soft ambient light.
    func environment() -> CGImage {
        let w = 256, h = 128, z = lin(t.zenith), mi = lin(t.mid), ho = lin(t.horizon), be = t.hasGround ? mix(lin(t.roadA), lin(t.main), 0.2) * 0.6 : lin(t.below) * 0.6, /* karts stand on the road, so that is what chrome mirrors */ sc = lin(t.sunColor)
        var px = [UInt8](repeating: 255, count: w*h*4)
        func enc(_ v: Float) -> UInt8 { UInt8(clamp((v <= 0.0031308 ? v*12.92 : 1.055*pow(v, 1/2.4) - 0.055) * 255, 0, 255)) }
        for y in 0..<h { for x in 0..<w {
            let el = (0.5 - (Float(y)+0.5)/Float(h)) * .pi, az = (Float(x)+0.5)/Float(w) * 2 * .pi
            let d = V3(cos(el)*sin(az), sin(el), -cos(el)*cos(az))
            var c = mix(mix(ho, mi, smooth(0, 0.26, d.y)), z, smooth(0.16, 0.8, d.y)); c = mix(c, be, smooth(0.02, -0.12, d.y))
            let s = max(0, simd_dot(d, t.sun)); c += sc * (pow(s, 5)*0.35 + pow(s, 48)) * t.glow + sc * smooth(0.985, 0.995, s)
            if d.y > 0.1 { c += V3(repeating: smooth(0.55, 0.75, noise(d.x/(d.y+0.2)*2+9, d.z/(d.y+0.2)*2+4)) * (t.night ? 0.05 : 0.3)) }
            let o = (y*w + x)*4; px[o] = enc(c.x); px[o+1] = enc(c.y); px[o+2] = enc(c.z)
        } }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }
}
