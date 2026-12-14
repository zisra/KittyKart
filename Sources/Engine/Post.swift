import SceneKit

/// Drawing over the finished picture, for the looks that need the whole frame: Watercolor's paper and pooled edges,
/// Retro 64's small picture with square pixels, dither and fog, and Risograph's halftone inks. One full-screen pass each,
/// run after SceneKit's own glow and grade, and none at all for the other looks.
/// The Metal is compiled when the game starts, since the app is built without an Xcode project to compile it beforehand.
enum Post {
    /// Retro 64's picture is this many rows tall, whatever the window.
    static let rows: Float = 240
    /// Retro 64's fog: clear to here, in metres, then thickening over `fogDepth`.
    static let fogFrom: Float = 45, fogDepth: Float = 320

    private static let library: MTLLibrary? = {
        guard let d = MTLCreateSystemDefaultDevice() else { return nil }
        do { return try d.makeLibrary(source: source, options: nil) } catch { NSLog("The looks' screen shaders didn't compile: \(error)"); return nil }
    }()
    /// Whether the screen shaders are ready. Without them the looks still work, only without their finishing pass.
    static var ready: Bool { library != nil }
    private static var made: [Look.Style: SCNTechnique] = [:]
    static func technique(_ l: Look) -> SCNTechnique? {
        guard let f = l.style.post, let library else { return nil }; if let t = made[l.style] { return t }
        let inputs: [String: String] = ["colorSampler": "COLOR", "depthSampler": "DEPTH", "kfog": "kfog_k", "kcam": "kcam_k", "washSampler": "kk_washed"]
        var passes: [String: Any] = ["kk_post": ["draw": "DRAW_QUAD", "metalVertexShader": "kk_quad", "metalFragmentShader": f, "inputs": inputs, "outputs": ["color": "COLOR"]]], sequence = ["kk_post"]
        if l.style == .wash { // the washes are worked out from a half-size copy, which suits them and reads a quarter as much
            passes["kk_half"] = ["draw": "DRAW_QUAD", "metalVertexShader": "kk_quad", "metalFragmentShader": "kk_half", "inputs": ["colorSampler": "COLOR"], "outputs": ["color": "kk_small"]]
            passes["kk_soak"] = ["draw": "DRAW_QUAD", "metalVertexShader": "kk_quad", "metalFragmentShader": "kk_soak", "inputs": ["colorSampler": "kk_small"], "outputs": ["color": "kk_washed"]]; sequence.insert(contentsOf: ["kk_half", "kk_soak"], at: 0) }
        guard let t = SCNTechnique(dictionary: ["passes": passes, "sequence": sequence, "targets": ["kk_small": ["type": "color", "format": "rgba16f", "scaleFactor": 0.5], "kk_washed": ["type": "color", "format": "rgba16f", "scaleFactor": 0.5]],
                                                "symbols": ["kfog_k": ["type": "vec4"], "kcam_k": ["type": "vec4"]]]) else { return nil }
        t.library = library; made[l.style] = t; return t
    }

    private static let screens = NSHashTable<AnyObject>.weakObjects()
    private static var fog = V3(0.75, 0.8, 0.9)
    /// A view or renderer that should draw the current look's finishing pass from now on.
    static func attach(_ r: SCNTechniqueSupport & SCNSceneRenderer & AnyObject) { screens.add(r); dress(r) }
    /// A new world: Retro 64's fog takes the colour of its horizon.
    static func world(_ t: Theme) { fog = lin(t.horizon); refresh() }
    /// After a change of look or world.
    static func refresh() {
        guard Thread.isMainThread else { DispatchQueue.main.async { refresh() }; return }
        for r in screens.allObjects { if let r = r as? SCNTechniqueSupport & SCNSceneRenderer { dress(r) } }
    }
    private static func dress(_ r: SCNTechniqueSupport & SCNSceneRenderer) {
        r.technique = technique(Toon.look); guard let t = r.technique else { return }
        let c = r.pointOfView?.camera; t.setObject(NSValue(scnVector4: SCNVector4(fog.x, fog.y, fog.z, fogFrom)), forKeyedSubscript: "kfog_k" as NSString)
        t.setObject(NSValue(scnVector4: SCNVector4(Float(c?.zNear ?? 0.5), Float(c?.zFar ?? 2600), rows, fogDepth)), forKeyedSubscript: "kcam_k" as NSString)
    }

    /// Colours arrive and leave linear. Sizes are measured in `u`, a pixel of a picture 1100 rows tall, so the looks are the same at any size.
    private static let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct KQ { float4 position [[attribute(0)]]; };
    struct KO { float4 position [[position]]; float2 uv; };
    struct KU { float4 kfog; float4 kcam; };
    vertex KO kk_quad(KQ in [[stage_in]]) { KO o; o.position=in.position; o.uv=float2(in.position.x*.5+.5,.5-in.position.y*.5); return o; }
    static float kh(float2 p){ float3 q=fract(float3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
    static float kn(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(kh(i),kh(i+float2(1,0)),f.x),mix(kh(i+float2(0,1)),kh(i+float2(1,1)),f.x),f.y); }
    static float kl(float3 c){ return dot(c,float3(.2126,.7152,.0722)); }

    // Watercolor: paint, not a filter. Neighbours that are alike are averaged, so detail melts into flat washes while the shapes
    // keep their edges; the brush wanders a little; the colour is then laid as pigment on paper: the lighter the colour, the less
    // pigment, so highlights are the paper itself. Pigment pools where one wash meets another, lies thicker in some places than
    // others, and settles into the paper's tooth.
    static float3 kg(float3 c){ return sqrt(max(c,0.)); }
    fragment half4 kk_half(KO in [[stage_in]], texture2d<float, access::sample> colorSampler [[texture(0)]]) { constexpr sampler s(filter::linear,address::clamp_to_edge); return half4(half3(kg(colorSampler.sample(s,in.uv).rgb)),1.); }
    fragment half4 kk_soak(KO in [[stage_in]], texture2d<float, access::sample> colorSampler [[texture(0)]]) {
      constexpr sampler s(filter::linear,address::clamp_to_edge);
      float2 sz=float2(colorSampler.get_width(),colorSampler.get_height()), px=in.uv*sz; float u=sz.y/1100.; float2 q=px/u;
      float2 w=float2(kn(q/48.),kn(q/48.+19.))-.5; w+=(float2(kn(q/11.+5.),kn(q/11.+41.))-.5)*.45; float2 uv=in.uv+w*3.6*u/sz;
      float3 c=colorSampler.sample(s,uv).rgb, acc=c, lo=c, hi=c; float wt=1.;
      for(int i=0;i<8;i++){ float a=float(i)*2.39996, r=(i<4?3.6:10.)*u; float3 x=colorSampler.sample(s,uv+float2(cos(a),sin(a))*r/sz).rgb, dx=x-c; float k=1./(1.+dot(dx,dx)*60.); k*=k; acc+=x*k; wt+=k; if(i<4){ lo=min(lo,x); hi=max(hi,x); } }
      float3 a=acc/wt; float e=saturate(length(hi-lo)*1.7-.1);
      const float3 paper=float3(.985,.962,.915); float3 d=saturate(1.-a/paper); d=saturate((d-.035)/.965); // the faintest colour is left as bare paper
      d*=(.8+.38*(kn(q/170.)*.6+kn(q/62.+7.)*.4))*(1.+.6*e); return half4(half3(paper*(1.-saturate(d))),1.);
    }
    fragment half4 kk_wash(KO in [[stage_in]], texture2d<float, access::sample> colorSampler [[texture(0)]], texture2d<float, access::sample> washSampler [[texture(1)]]) {
      constexpr sampler s(filter::linear,address::clamp_to_edge);
      float2 sz=float2(colorSampler.get_width(),colorSampler.get_height()), px=in.uv*sz; float u=sz.y/1100.; float2 q=px/u;
      float3 col=washSampler.sample(s,in.uv).rgb; float al=colorSampler.sample(s,in.uv).a, dm=1.-min(col.r,min(col.g,col.b)), tooth=kn(q/2.3)*.7+kn(q/5.5+3.)*.3;
      col*=1.-(tooth-.5)*(.06+.22*smoothstep(.04,.45,dm))-.05*(kn(float2(q.x/18.,q.y/2.6)+9.)-.5); // pigment settles into the paper's tooth
      col*=col; return half4(half3(col*al),al);
    }

    // Retro 64: a small picture blown up with square pixels; fog by distance, in the horizon's colour; and 16-bit colour with an
    // ordered dither, as a console of the time drew it.
    fragment half4 kk_retro(KO in [[stage_in]], texture2d<float, access::sample> colorSampler [[texture(0)]], depth2d<float, access::sample> depthSampler [[texture(1)]], constant KU& kk_u [[buffer(0)]]) {
      constexpr sampler n(filter::nearest,address::clamp_to_edge);
      float2 sz=float2(colorSampler.get_width(),colorSampler.get_height()), px=in.uv*sz; float B=max(2.,floor(sz.y/kk_u.kcam.z+.5)); float2 cell=floor(px/B), uv=(cell+.5)*B/sz;
      constexpr sampler l(filter::linear,address::clamp_to_edge); float2 h=B*.25/sz; float4 c0=(colorSampler.sample(l,uv+float2(h.x,h.y))+colorSampler.sample(l,uv-float2(h.x,h.y))+colorSampler.sample(l,uv+float2(h.x,-h.y))+colorSampler.sample(l,uv-float2(h.x,-h.y)))*.25; float3 c=c0.rgb; float d=depthSampler.sample(n,uv); // the whole pixel, not one point of it, so it holds still
      if(d>0.){ float zn=kk_u.kcam.x, zf=kk_u.kcam.y, z=zn*zf/(d*(zf-zn)+zn); c=mix(c,kk_u.kfog.rgb,pow(saturate((z-kk_u.kfog.w)/kk_u.kcam.w),1.25)*.9); }
      const int bay[16]={0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5}; int2 bi=int2(cell)&3; float th=(float(bay[bi.y*4+bi.x])+.5)/16.-.5;
      float3 g=pow(saturate(c),float3(1./2.2)); g=floor(g*15.+.5+th)/15.; c=pow(g,float3(2.2));
      return half4(half3(c*c0.a),c0.a);
    }

    // Risograph: three inks, blue, fluorescent pink and yellow, each its own halftone screen at its own angle and a little out of
    // register, dots growing with how much of that ink the colour needs; where all three overprint, the shadows go dark.
    // The ink lies a little unevenly, and the paper is warm.
    static float kdot(float2 q,float a,float ang,float S){ float cs=cos(ang),sn=sin(ang); float2 r=float2(cs*q.x-sn*q.y,sn*q.x+cs*q.y)/S;
      float v=.5+.25*(cos(6.2832*r.x)+cos(6.2832*r.y)); float w=.18; return smoothstep(1.-a-w,1.-a+w,v); }
    fragment half4 kk_riso(KO in [[stage_in]], texture2d<float, access::sample> colorSampler [[texture(0)]]) {
      constexpr sampler s(filter::linear,address::clamp_to_edge);
      float2 sz=float2(colorSampler.get_width(),colorSampler.get_height()), px=in.uv*sz; float u=sz.y/1100.; float2 q=px/u, o=u/sz;
      const float3 paper=float3(.93,.86,.72), tb=float3(.04,.42,.74), tp=float3(1.,.09,.4), ty=float3(1.,.83,.03);
      float4 c0=colorSampler.sample(s,in.uv);
      float3 cb=sqrt(saturate(colorSampler.sample(s,in.uv+float2(1.7,-.9)*o).rgb/paper)), cp=sqrt(saturate(colorSampler.sample(s,in.uv+float2(-1.3,1.2)*o).rgb/paper)), cy=sqrt(saturate(c0.rgb/paper));
      float ab=saturate((1.-cb.r)*1.55-.04), ap=saturate((1.-cp.g)*1.6-(1.-cp.r)*.55-.03), ay=saturate((1.-cy.b)*1.5-(1.-cy.r)*.35-.03); ab=sqrt(ab)*ab; ap=mix(ap,sqrt(ap),.4); ay=mix(ay,sqrt(ay),.4);
      float2 gq=floor(q*.8); ab*=.86+.28*kh(gq+3.); ap*=.86+.28*kh(gq+31.); ay*=.86+.28*kh(gq+57.);
      float S=6.6; float vb=kdot(q,ab,.26,S), vp=kdot(q,ap,1.31,S), vy=kdot(q,ay,.79,S);
      float3 col=paper*mix(float3(1.),tb,vb)*mix(float3(1.),tp,vp)*mix(float3(1.),ty,vy);
      col*=1.-.07*(kn(q/1.8)-.5)-.05*step(.985,kh(floor(q*.7)));
      return half4(half3(col*c0.a),c0.a);
    }
    """
}
