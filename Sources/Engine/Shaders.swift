import SceneKit

/// Metal snippets. Each world bakes its own palette into them as constants.
struct Shaders {
    let t: Theme, length: Float
    private func v(_ c: V3) -> String { "float3(\(c.x),\(c.y),\(c.z))" }
    private func c(_ h: Int) -> String { v(lin(h)) }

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
    #pragma body
    float kw=_geometry.texcoords[0].x; float3 kp=_geometry.position.xyz;
    if(kw>=10.){ _geometry.position.y+=abs(sin(gtime*4.2+(kw-10.)*6.3))*.55; }
    else if(kw>0.){ float g=.6+.4*sin(gtime*.5+kp.x*.02); _geometry.position.x+=kw*g*(sin(gtime*1.7+kp.x*.13+kp.z*.1)*.22+sin(gtime*4.3+kp.x*.9+kp.y)*.06); _geometry.position.z+=kw*g*(cos(gtime*1.4+kp.z*.15)*.16+sin(gtime*3.7+kp.z*.8)*.05); }
    else if(kw<0.){ _geometry.position.y+=-kw*sin(gtime*.9+floor(kp.x*.04)*1.3+floor(kp.z*.04)*2.1); }
    """

    /// Trees, houses, crowds: vertex colour, optional glow, a soft rim of sky light, then distance haze.
    func props(doubleSided: Bool = false) -> SCNMaterial {
        let m = base(.physicallyBased, rough: 0.82); m.isDoubleSided = doubleSided
        m.shaderModifiers = [.geometry: wind,
            .surface: "#pragma body\n_surface.emission.rgb+=_surface.diffuse.rgb*_surface.diffuseTexcoord.y;",
            .fragment: "#pragma declaration\n\(noiseCode)\n#pragma body\n\(cam)\nfloat krim=pow(1.-saturate(dot(_surface.normal,_surface.view)),3.); _output.color.rgb+=_surface.diffuse.rgb*krim*kk_sky(float3(0,.25,0))*.45; _output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        return m
    }
    func terrain() -> SCNMaterial {
        let m = base(.physicallyBased, rough: t.road == .snow ? 0.55 : 0.95)
        let sparkle = t.road == .snow ? "float ks=kk_h(floor(kwp.xz*9.)); _output.color.rgb+=step(.9975,ks)*pow(.5+.5*sin(gtime*2.+ks*9000.+kcam.x),8.)*1.6;" : ""
        m.shaderModifiers = [.surface: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            #pragma body
            float3 kq=(scn_frame.inverseViewTransform*float4(_surface.position,1.)).xyz;
            float kd=length(_surface.position); float k1=kk_f(kq.xz*.11), k2=kk_n(kq.xz*float2(2.6,3.1)), k3=kk_n(kq.xz*9.);
            _surface.diffuse.rgb*=mix(.74,1.24,k1)*mix(1.,mix(.86,1.12,k2)*mix(.9,1.08,k3),exp(-kd*.02));
            _surface.emission.rgb+=_surface.diffuse.rgb*_surface.diffuseTexcoord.y*\(c(0xFFB066))*2.2;
            """,
            .fragment: "#pragma body\n\(cam)\n\(sparkle)\n_output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        return m
    }
    func road() -> SCNMaterial {
        let m = base(.physicallyBased, rough: t.road == .snow ? 0.42 : t.road == .cosmic ? 0.62 : 0.72)
        let pattern: String
        switch t.road {
        case .tarmac, .beach: pattern = """
            kcol=mix(kA,kB,kk_f(float2(ku,kv)*.5)); kcol*=.9+.2*kk_n(float2(ku,kv)*11.); kcol*=1.-.13*exp(-pow((ka-3.)/1.2,2.));
            \(t.road == .beach ? "float sn=kk_f(float2(ku*.3,kv*.12)+4.)+smoothstep(4.,9.,ka)*.28; kcol=mix(kcol,\(c(t.low)),smoothstep(.6,.78,sn)*.85);" : "")
            """
        case .cobble: pattern = """
            float2 q=float2(ku*.95,kv*.8); q.x+=.5*fmod(floor(q.y),2.); float2 id=floor(q),f=fract(q)-.5; float e=max(abs(f.x),abs(f.y)); float r=kk_h(id);
            kcol=mix(kA,kB,r)*(.78+.4*r); float gap=smoothstep(.5,.4,e+.04*kk_n(q*6.)); kcol*=mix(.42,1.,gap); _surface.roughness=mix(.95,.5,gap*r);
            """
        case .snow: pattern = """
            kcol=mix(kA,kB,kk_f(float2(ku*.8,kv*.2))); float tr=exp(-pow((ka-3.)/.9,2.)); kcol*=1.-.2*tr*(.6+.4*kk_n(float2(ku*3.,kv*5.)));
            kcol=mix(kcol,\(c(0x8FD0F2)),smoothstep(.58,.72,kk_f(float2(ku,kv)*.16+9.))*.6); _surface.roughness=mix(.6,.16,smoothstep(.58,.72,kk_f(float2(ku,kv)*.16+9.)));
            """
        case .cosmic: pattern = """
            float w=ku/kH*.5+.5; float3 rain=.55+.45*cos(6.283*(w*.8+kv*.004-gtime*.05+float3(0.,.33,.67))); kcol=mix(kA,kB,kk_f(float2(ku,kv)*.15+gtime*.06));
            float lane=abs(fract(ku/kH*2.5+.5)-.5); kem+=rain*(.16+.9*smoothstep(.05,.0,lane)*.55);
            float flow=fract(kv*.03-gtime*.7); kem+=rain*smoothstep(.0,.06,flow)*smoothstep(.22,.06,flow)*.28;
            float2 sg=float2(ku*1.6,kv*.8); float sh=kk_h(floor(sg)); kem+=step(.965,sh)*smoothstep(.16,.0,length(fract(sg)-.5))*(.5+.5*sin(gtime*3.+sh*900.))*2.;
            """
        }
        let cosmic = t.road == .cosmic
        m.shaderModifiers = [
            .geometry: "#pragma varyings\nfloat4 kdat;\n#pragma body\nout.kdat=_geometry.color; _geometry.color=float4(1.);",
            .surface: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            #pragma body
            float ku=_surface.diffuseTexcoord.x, kv=_surface.diffuseTexcoord.y, ka=abs(ku), kH=\(t.halfWidth); float kaa=fwidth(ku)+.01, kab=fwidth(kv)+.01;
            float3 kA=\(c(t.roadA)), kB=\(c(t.roadB)), kcol, kem=float3(0.);
            \(pattern)
            float kbr=\(cosmic ? "0." : "smoothstep(.4,.6,in.kdat.r)");
            if(kbr>0.){ float pv=kv/1.15,id=floor(pv),f=fract(pv); float3 wd=\(c(0xB98A62))*(.72+.5*kk_h(float2(id,3.)))*(.84+.3*kk_n(float2(ku*.7+id*7.,kv*9.))); wd*=mix(.35,1.,smoothstep(0.,.05+kab,f)*smoothstep(1.,.95-kab,f)); kcol=mix(kcol,wd,kbr); }
            float3 kln=\(c(0xFFF6E6)); float kwear=.72+.28*kk_n(float2(ku,kv)*3.);
            \(cosmic ? "" : "float dash=smoothstep(.14+kaa,.14,ka)*smoothstep(4.6+kab,4.6,abs(fmod(kv,11.)-5.5)*2.); float edg=smoothstep(.13+kaa,.13,abs(ka-(kH-.75))); kcol=mix(kcol,kln,max(dash,edg)*.85*kwear*(1.-kbr));")
            float kk=smoothstep(kH-kaa,kH,ka); float3 kst=mix(\(c(t.kerbA)),\(c(t.kerbB)),smoothstep(.5-kab,.5+kab,abs(fract(kv/5.)-.5)*2.)); kcol=mix(kcol,kst,kk); kem+=kst*kk*\(cosmic ? "1.5" : t.night ? "0.25" : "0.");
            float ksv=kv>\(length/2)?kv-\(length):kv; float kck=step(abs(ksv),2.4)*(1.-kk); float2 cq=floor(float2(ku,ksv+2.4)/1.2); kcol=mix(kcol,fmod(abs(cq.x+cq.y),2.)<.5?float3(.95):\(c(0x3B2E52)),kck); kem*=1.-kck*.8;
            _surface.diffuse.rgb=kcol; _surface.emission.rgb+=kem+kcol*in.kdat.g*\(c(0xFFB066))*2.6;
            """,
            .fragment: "#pragma body\n\(cam)\n_output.color.rgb=kk_fog(_output.color.rgb,kwp,kcam);"]
        return m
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
            float sp=max(dot(R,\(v(t.sun))),0.); col+=\(c(t.sunColor))*(pow(sp,260.)*7.+pow(sp,28.)*.35);
            float band=sin(dep*62.-gtime*1.5+kk_n(p*.22)*5.); float foam=smoothstep(.075,.0,dep)+smoothstep(.2,.02,dep)*smoothstep(.55,.95,band)*.7; foam*=smoothstep(.25,.62,kk_f(p*.85+gtime*.12)); col=mix(col,float3(.97,.99,1.)*\(t.night ? 0.5 : 0.95),saturate(foam));
            float al=mix(.5,.98,smoothstep(0.,.22,dep)); al=max(al,max(saturate(foam),fr)); col=kk_fog(col,kwp,kcam);
            _output.color=float4(col*al,al);
            """]
        m.blendMode = .alpha
        return m
    }
    /// The floor of drifting cloud under the Skyway.
    func cloudSea() -> SCNMaterial {
        let m = base(.constant)
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            #pragma body
            \(cam)
            float2 p=kwp.xz*.011; float a=kk_f(p+gtime*.012), b=kk_f(p*1.9+a*1.6-gtime*.02); float sh=kk_f(p*1.9+a*1.6-gtime*.02+\(v(t.sun)).xz*.22); float d=smoothstep(.25,.85,b);
            float3 col=mix(\(c(t.cloudShade))*.7,\(c(t.cloudLit)),d*.75+saturate((b-sh)*2.2)*.6); _output.color=float4(kk_fog(col,kwp,kcam),1.);
            """]
        return m
    }
    /// Puffy clouds, lit softly from the sun's side.
    func puff() -> SCNMaterial {
        let m = base(.constant)
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            #pragma transparent
            #pragma body
            \(cam)
            float3 N=normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0.)).xyz); float3 V=normalize(kcam-kwp); float l=saturate(dot(N,\(v(t.sun)))*.5+.5); float nv=saturate(dot(N,V));
            float3 col=mix(\(c(t.cloudShade)),\(c(t.cloudLit)),smoothstep(.2,.85,l*.7+N.y*.3+.12)); col+=\(c(t.sunColor))*pow(1.-nv,3.)*pow(saturate(dot(-V,\(v(t.sun)))),3.)*.9;
            float3 d=normalize(kwp-kcam); d.y=max(d.y,.02); col=mix(col,kk_sky(d),.22+.5*smoothstep(300.,1000.,length(kwp-kcam))); float al=smoothstep(.0,.16,nv); _output.color=float4(col*al,al);
            """]
        m.blendMode = .alpha
        return m
    }
    func sky() -> SCNMaterial {
        let m = base(.constant); m.cullMode = .front; m.writesToDepthBuffer = false; m.readsFromDepthBuffer = false
        let disc = t.moon ? """
            float3 sx=normalize(cross(S,float3(0,1,0))), sy=cross(sx,S); float2 mp=float2(dot(d,sx),dot(d,sy))/.085; float mr=length(mp);
            if(dot(d,S)>0.){ float body=smoothstep(1.,.97,mr); float cr=kk_f(mp*2.2+3.)*.5+kk_n(mp*5.)*.2; col=mix(col,\(c(0xFFF3DC))*(1.75-cr*1.2)*(.75+.25*sqrt(max(0.,1.-mr*mr))),body); col+=\(c(t.sunColor))*exp(-max(mr-1.,0.)*1.5)*.35*(1.-body); }
            """ : "col+=\(c(t.sunColor))*smoothstep(.9988,.9993,dot(d,S))*\(t.sunDisc);"
        m.shaderModifiers = [.fragment: """
            #pragma arguments
            float gtime;
            #pragma declaration
            \(noiseCode)
            static float kk_stars(float3 d,float s,float t){ float2 p=float2(atan2(d.x,d.z)*s,asin(clamp(d.y,-1.,1.))*s*1.3); float2 i=floor(p),f=fract(p)-.5; float r=kk_h(i); float2 o=float2(kk_h(i+7.),kk_h(i+13.))-.5; return step(.82,r)*smoothstep(.09*fract(r*37.)+.02,0.,length(f-o*.7))*(.55+.45*sin(t*(1.+r*3.)+r*99.)); }
            #pragma body
            \(cam)
            float3 d=normalize(kwp-kcam), S=\(v(t.sun)); float3 col=kk_sky(d); float up=smoothstep(.02,.3,d.y);
            if(\(t.nebula)>0.){ float2 q=d.xz/(1.2+d.y*.6)*2.; float a=kk_f(q*1.3+3.), b=kk_f(q*2.1+a*2.4+gtime*.008); col+=(\(c(0xFF5FC0))*pow(b,2.2)*1.5+\(c(0x3FC8FF))*pow(kk_f(q*1.7-a*1.9+8.),3.)*1.9)*\(t.nebula)*smoothstep(-.2,.35,d.y); }
            if(\(t.starry)>0.) col+=(kk_stars(d,34.,gtime)*1.6+kk_stars(d,70.,gtime)*.8)*\(t.starry)*smoothstep(-.02,.3,d.y);
            if(\(t.aurora)>0.&&d.y>.03){ float3 au=float3(0.); for(int i=0;i<18;i++){ float hh=.55+float(i)*.045; float2 q=d.xz/(d.y+.14)*hh; float w=kk_f(q*.55+float2(gtime*.02,0.)); float r=1.-abs(kk_n(q*float2(1.5,.7)+w*2.6+gtime*.04)-.5)*2.; r=pow(r,9.); au+=mix(\(c(0x3CFFB0)),\(c(0xB060FF)),float(i)/17.)*r*exp(-float(i)*.12); } col+=au*.2*smoothstep(.03,.28,d.y)*\(t.aurora); }
            \(disc)
            float2 cp=d.xz/(max(d.y,0.)+.16)*1.15+float2(gtime*.006,gtime*.003); float cf=kk_f(cp+kk_f(cp*1.7)*.35), cov=\(1 - t.cloudCover); float ca=smoothstep(cov,cov+.3,cf)*up;
            float cl=saturate((cf-kk_f(cp+S.xz*.16+kk_f(cp*1.7)*.35))*3.2+.5); col=mix(col,mix(\(c(t.cloudShade)),\(c(t.cloudLit)),cl)+\(c(t.sunColor))*pow(max(dot(d,S),0.),10.)*.6,ca*.82);
            _output.color=float4(col,1.);
            """]
        return m
    }

    /// The sky again, on the CPU, for reflections and soft ambient light.
    func environment() -> CGImage {
        let w = 256, h = 128, z = lin(t.zenith), mi = lin(t.mid), ho = lin(t.horizon), be = lin(t.hasGround ? t.main : t.below) * 0.6, sc = lin(t.sunColor)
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
