import SceneKit

/// Tire tracks in snow, skid marks on tarmac and ribbons of light on the Skyway.
/// One mesh with a fixed number of slots: each new piece overwrites the oldest, and the shader fades them by age.
final class Marks {
    let node: SCNNode; private let buffer: MTLBuffer, mat: SCNMaterial, slots = 1500; private var next = 0, last: [Int: (l: V3, r: V3)] = [:]
    private struct Vertex { var x, y, z, born, side: Float }
    let always: Bool
    init(_ t: Theme, _ track: Track) {
        always = t.road == .snow; let n = slots*4; buffer = MTLCreateSystemDefaultDevice()!.makeBuffer(length: n*MemoryLayout<Vertex>.stride, options: .storageModeShared)!
        let v = SCNGeometrySource(buffer: buffer, vertexFormat: .float3, semantic: .vertex, vertexCount: n, dataOffset: 0, dataStride: 20), u = SCNGeometrySource(buffer: buffer, vertexFormat: .float2, semantic: .texcoord, vertexCount: n, dataOffset: 12, dataStride: 20)
        let i = (0..<UInt32(slots)).flatMap { k in [k*4, k*4+1, k*4+2, k*4+1, k*4+3, k*4+2] }, g = SCNGeometry(sources: [v, u], elements: [SCNGeometryElement(indices: i, primitiveType: .triangles)])
        g.boundingBox = (SCNVector3(-600,-100,-600), SCNVector3(600,200,600)); mat = SCNMaterial(); mat.lightingModel = .constant; mat.isDoubleSided = true; mat.diffuse.contents = KartDot.image; mat.writesToDepthBuffer = false; mat.blendMode = t.road == .cosmic ? .add : .alpha
        let c = lin([.snow: 0x6F8BCB, .cosmic: t.accent2, .beach: 0x6E5870, .cobble: 0x3E3868][t.road] ?? 0x55496E), a: Float = [.snow: 0.5, .cosmic: 0.5][t.road] ?? 0.4, life: Float = always ? 11 : 6
        mat.shaderModifiers = [.fragment: "#pragma arguments\nfloat gtime;\n#pragma transparent\n#pragma body\nfloat2 q=_surface.diffuseTexcoord; float age=gtime-q.x; float al=\(a)*smoothstep(\(life),\(life*0.45),age)*smoothstep(1.,.55,abs(q.y))*smoothstep(130.,50.,length(_surface.position)); if(al<.004||age<0.) discard_fragment(); _output.color=float4(float3(\(c.x),\(c.y),\(c.z))*al,al);"]
        mat.setValue(NSNumber(value: Float(0)), forKey: "gtime"); g.materials = [mat]; node = SCNNode(geometry: g); node.castsShadow = false; node.renderingOrder = 4; clear()
    }
    func clear() { let p = buffer.contents().bindMemory(to: Vertex.self, capacity: slots*4); for k in 0..<slots*4 { p[k] = Vertex(x: 0, y: -50, z: 0, born: -1000, side: 0) }; last = [:]; next = 0 }
    func tick(_ time: Float) { mat.setValue(NSNumber(value: time), forKey: "gtime") }
    func lift(_ wheel: Int) { last[wheel] = nil }
    /// Carries one wheel's track on to `p`. `across` is half the width of the mark.
    func roll(_ wheel: Int, to p: V3, across: V3, time: Float) {
        let l = p - across, r = p + across; guard let o = last[wheel] else { last[wheel] = (l, r); return }
        let d = simd_distance((o.l + o.r)/2, p); if d < 0.9 { return }; last[wheel] = (l, r); if d > 5 { return }
        let v = buffer.contents().bindMemory(to: Vertex.self, capacity: slots*4) + next*4; next = (next + 1) % slots
        for (k, q, s) in [(0, o.l, -1), (1, o.r, 1), (2, l, -1), (3, r, 1)] as [(Int, V3, Float)] { v[k] = Vertex(x: q.x, y: q.y, z: q.z, born: time, side: s) }
    }
}
