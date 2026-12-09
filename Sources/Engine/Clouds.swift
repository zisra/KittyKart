import Metal
import simd

/// Clouds are painted once, when the game starts: big soft puffs melted together, stored as a surface direction, a little shading and a fluffy edge.
/// In the world each cloud is one flat card that always faces the camera and is lit live from the sun's side, so a full sky costs almost nothing.
enum CloudArt {
    static let columns = 2, rows = 4, w = 512, h = 320
    /// Tiles 0...3 are heaped clouds, 4...5 long banks, 6...7 small round puffs.
    static let heaps = 0...3, banks = 4...5, puffs = 6...7
    static let texture: MTLTexture? = paint()

    private struct Puff { let c: V2, z: Float, r: Float }
    private static let base: Float = -0.4
    private static func shape(_ tile: Int) -> [Puff] {
        var g = SeededRNG(UInt64(tile*31 + 7)), big: [Puff] = []
        func add(_ x: Float, _ y: Float, _ r: Float) { big.append(Puff(c: V2(x, y), z: g.f(-0.05,0.05), r: r)) }
        if heaps.contains(tile) {
            let peak = g.f(-0.3,0.3), n = 6
            for k in 0..<n { let x = (Float(k)/Float(n-1)*2 - 1)*0.78 + g.f(-0.05,0.05), r = 0.2 + 0.13*max(0, 1 - abs(x - peak)*0.8); add(x, base + r*0.62, r) }
            add(peak, 0.1, g.f(0.36,0.41)); add(peak + 0.42, -0.02, g.f(0.27,0.32)); add(peak - 0.42, 0, g.f(0.27,0.33)); add(peak + (g.f(0,1) < 0.5 ? -0.2 : 0.2), 0.24, g.f(0.26,0.3))
        } else if banks.contains(tile) {
            for k in 0..<9 { let x = (Float(k)/8*2 - 1)*0.95, r = (0.13 + 0.11*cos(x*1.4))*g.f(0.85,1.15); add(x, base + r*0.7, r) }
            for _ in 0..<3 { add(g.f(-0.5,0.5), base + 0.28, g.f(0.14,0.2)) }
        } else { add(0, -0.08, 0.34); add(-0.36, -0.2, 0.24); add(0.37, -0.18, 0.25); add(g.f(-0.2,0.2), 0.14, 0.24) }
        var all = big
        for b in big { for k in 0..<5 { let a = (Float(k) + g.f(0.1,0.9))/5 * .pi, r = b.r*g.f(0.36,0.52); all.append(Puff(c: b.c + V2(cos(a), sin(a))*b.r*0.78, z: b.z + b.r*g.f(0.05,0.4), r: r)) } }
        return all
    }
    private static func blur(_ a: [Float], _ r: Int) -> [Float] { // two quick box passes each way
        var src = a, dst = a; let n = Float(2*r + 1)
        for _ in 0..<2 {
            for y in 0..<h { var s: Float = 0; for k in -r...r { s += src[y*w + clamp(k, 0, w-1)] }; for x in 0..<w { dst[y*w+x] = s/n; s += src[y*w + min(w-1, x+r+1)] - src[y*w + max(0, x-r)] } }
            for x in 0..<w { var s: Float = 0; for k in -r...r { s += dst[clamp(k, 0, h-1)*w + x] }; for y in 0..<h { src[y*w+x] = s/n; s += dst[min(h-1, y+r+1)*w + x] - dst[max(0, y-r)*w + x] } }
        }
        return src
    }
    private static func tile(_ id: Int) -> [UInt8] {
        let list = shape(id), px = 2.56/Float(w), seed = Float(id)*17; var z = [Float](repeating: 0, count: w*h), edge = z
        for y in 0..<h { for x in 0..<w {
            let q = V2((Float(x) + 0.5)*px - 1.28, 0.8 - (Float(y) + 0.5)*px); var near: Float = 1, sum: Float = 1
            for p in list { let d = simd_distance(q, p.c), s = d - p.r, k = max(0.07 - abs(near - s), 0)/0.07; near = min(near, s) - k*k*0.0175; if d < p.r { sum += exp(13*(p.z + sqrt(p.r*p.r - d*d))) } }
            let under = base - q.y, k = max(0.14 - abs(near - under), 0)/0.14 // a soft, nearly flat underside
            near = max(near, under) + k*k*0.035
            edge[y*w+x] = near + fbm(q.x*5 + seed, q.y*5)*0.05 + fbm(q.x*13 + seed, q.y*13 + 4, 3)*0.022; z[y*w+x] = log(sum)/13
        } }
        let soft = blur(z, 3), wide = blur(z, 24); var out = [UInt8](repeating: 0, count: w*h*4)
        func byte(_ v: Float) -> UInt8 { UInt8(clamp(v, 0, 1)*255) }
        for y in 0..<h { for x in 0..<w {
            let i = y*w + x, gx = (soft[y*w + min(w-1, x+2)] - soft[y*w + max(0, x-2)])/(4*px), gy = (soft[max(0, y-2)*w + x] - soft[min(h-1, y+2)*w + x])/(4*px), n = simd_normalize(V3(-gx, -gy, 0.8))
            let up = (0.8 - Float(y)*px - base)/1.0; out[i*4] = byte(n.x*0.5 + 0.5); out[i*4+1] = byte(n.y*0.5 + 0.5)
            out[i*4+2] = byte(0.5*clamp(up, 0, 1) + 0.5*clamp(0.5 + (soft[i] - wide[i])*3, 0, 1)); out[i*4+3] = byte(1 - smooth(-0.075, 0.015, edge[i]))
        } }
        return out
    }
    private static func paint() -> MTLTexture? {
        guard let gpu = MTLCreateSystemDefaultDevice() else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w*columns, height: h*rows, mipmapped: true); d.usage = .shaderRead
        guard let t = gpu.makeTexture(descriptor: d) else { return nil }
        DispatchQueue.concurrentPerform(iterations: columns*rows) { k in t.replace(region: MTLRegionMake2D((k % columns)*w, (k/columns)*h, w, h), mipmapLevel: 0, withBytes: tile(k), bytesPerRow: w*4) }
        if let b = gpu.makeCommandQueue()?.makeCommandBuffer(), let e = b.makeBlitCommandEncoder() { e.generateMipmaps(for: t); e.endEncoding(); b.commit(); b.waitUntilCompleted() }
        return t
    }
}
