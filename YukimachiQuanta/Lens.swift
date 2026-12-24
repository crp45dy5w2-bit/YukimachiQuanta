import AppKit
import MetalKit

/// 海を見るカメラ。まわりをまわり、近づき、画面の点から海の上の場所をもとめる
struct Camera {
    var yaw = 0.0, pitch = 0.80, zoom = 1.0, target = Vec(0, 12)
    /// 画面の大きさと、右の計器にかくれるはば
    var size = CGSize(width: 1000, height: 700), panel = 0.0
    private static let tan = 0.34
    var far: Double { 1120 / zoom }
    var back: SIMD3<Double> { [sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)] }
    var right: SIMD3<Double> { [cos(yaw), 0, -sin(yaw)] }
    var up: SIMD3<Double> { let b = back, r = right; return [b.y * r.z - b.z * r.y, b.z * r.x - b.x * r.z, b.x * r.y - b.y * r.x] }
    var eye: SIMD3<Double> { SIMD3(target.x, 0, target.y) + back * far }
    /// 見えているはばが細いときは、たての画角をひろげる
    private var slope: Double { Self.tan * max(1, 1.32 / ((Double(size.width) - panel) / Double(size.height))) }
    private var focus: SIMD2<Double> { [1 / (slope * Double(size.width / size.height)), 1 / slope] }
    private var shift: Double { -panel / Double(size.width) }
    var matrix: simd_float4x4 {
        let r = right, u = up, b = back, e = eye, f = focus, n = 5.0, z = 6000.0
        func d(_ a: SIMD3<Double>) -> Double { -(a.x * e.x + a.y * e.y + a.z * e.z) }
        func row(_ a: SIMD3<Double>, _ k: Double) -> SIMD4<Double> { SIMD4(a.x, a.y, a.z, d(a)) * k }
        let w = row(b, -1), X = row(r, f.x) + w * shift, Y = row(u, f.y), Z = (w - SIMD4(0, 0, 0, n)) * (z / (z - n))
        return simd_float4x4(rows: [SIMD4<Float>(X), SIMD4<Float>(Y), SIMD4<Float>(Z), SIMD4<Float>(w)])
    }
    /// 1 の長さが、カメラから 1 はなれたところで何点になるか
    var points: Double { focus.y * Double(size.height) / 2 }
    /// 左上が原点の点から、海の上の場所へ
    func ground(_ p: CGPoint) -> Vec? {
        let x = (Double(p.x / size.width) * 2 - 1 - shift) / focus.x, y = (1 - Double(p.y / size.height) * 2) / focus.y, d = right * x + up * y - back
        guard d.y < -0.02 else { return nil }
        let q = eye + d * (eye.y / -d.y)
        return abs(q.x) < Field.half.x * 0.9 && abs(q.z) < Field.half.y * 0.9 ? [q.x, q.z] : nil
    }
    func screen(_ v: Vec, _ y: Double) -> CGPoint {
        let q = matrix * SIMD4<Float>(Float(v.x), Float(y), Float(v.y), 1)
        return CGPoint(x: Double(q.x / q.w + 1) / 2 * Double(size.width), y: Double(1 - q.y / q.w) / 2 * Double(size.height))
    }
}

/// 海と粒を光として描き、にじませて仕上げる（GPU）
final class Lens {
    static let shared = Lens()
    /// 7〜9 は海の面にねかせる。10 からは、二つの点をむすぶリボン
    enum Kind: Int { case orb = 0, glyph, swirl, shell, burst, glow, wave = 7, gather, mark, trail, photon, string }
    struct Inst {
        var a, b, tint, k: SIMD4<Float>
        init(_ kind: Kind, _ p: SIMD3<Double>, size: Double, to q: SIMD3<Double> = .zero, tint: SIMD3<Float>, alpha: Double = 1, k: (Double, Double, Double) = (0, 0, 0), seed: Double = 0) {
            a = SIMD4(SIMD3<Float>(p), Float(size)); b = SIMD4(SIMD3<Float>(q), Float(kind.rawValue))
            self.tint = SIMD4(tint, Float(alpha)); self.k = [Float(k.0), Float(k.1), Float(k.2), Float(seed)]
        }
    }
    struct Uniforms {
        var vp = matrix_identity_float4x4
        var right = SIMD4<Float>(1, 0, 0, 0), up = SIMD4<Float>(0, 1, 0, 0)
        /// w が 0 なら、図鑑の写真（まっすぐ見る）
        var eye = SIMD4<Float>.zero
        var misc = SIMD4<Float>.zero   // 時刻, 1 の長さのピクセル数
        var sea = SIMD4<Float>(Float(Field.half.x), Float(Field.half.y), Float(Field.dx), Float(Field.nx))
        init() {}
        init(_ c: Camera, clock: Double, pixels: Double) {
            vp = c.matrix; right = SIMD4(SIMD3<Float>(c.right), 0); up = SIMD4(SIMD3<Float>(c.up), 0); eye = SIMD4(SIMD3<Float>(c.eye), 1)
            misc = [Float(clock.truncatingRemainder(dividingBy: 3600)), Float(c.points * pixels), Float(pixels), 0]
        }
    }

    let device: MTLDevice, queue: MTLCommandQueue
    private let back, water, sprite, last: MTLRenderPipelineState, deep, flat: MTLDepthStencilState, glyphs: MTLTexture, mesh: MTLBuffer, corners: Int
    private var film: MTLTexture?, small: MTLTexture?, floor: MTLTexture?, pool: [MTLBuffer] = [], turn = 0

    private init() {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else { fatalError("この Mac では Metal が使えません") }
        device = d; queue = q
        do {
            let lib = try d.makeLibrary(source: Shader.source, options: nil)
            func pipe(_ v: String, _ f: String, _ format: MTLPixelFormat, blend: Bool, depth: Bool = true) throws -> MTLRenderPipelineState {
                let p = MTLRenderPipelineDescriptor()
                p.vertexFunction = lib.makeFunction(name: v); p.fragmentFunction = lib.makeFunction(name: f)
                if depth { p.depthAttachmentPixelFormat = .depth32Float }
                let c = p.colorAttachments[0]!
                c.pixelFormat = format
                if blend { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
                return try d.makeRenderPipelineState(descriptor: p)
            }
            back = try pipe("full", "backFrag", .rgba16Float, blend: false)
            water = try pipe("seaVert", "seaFrag", .rgba16Float, blend: false)
            sprite = try pipe("spriteVert", "spriteFrag", .rgba16Float, blend: true)
            last = try pipe("full", "finish", .bgra8Unorm, blend: false, depth: false)
        } catch { fatalError("レンズの準備に失敗: \(error)") }
        let s = MTLDepthStencilDescriptor(); flat = d.makeDepthStencilState(descriptor: s)!
        s.depthCompareFunction = .less; s.isDepthWriteEnabled = true; deep = d.makeDepthStencilState(descriptor: s)!
        var list: [UInt32] = []; let nx = Field.nx, nz = Field.nz
        list.reserveCapacity((nx - 1) * (nz - 1) * 6)
        for z in 0..<(nz - 1) { for x in 0..<(nx - 1) { let i = UInt32(z * nx + x), n = UInt32(nx); list += [i, i + 1, i + n, i + 1, i + n + 1, i + n] } }
        corners = list.count; mesh = d.makeBuffer(bytes: list, length: list.count * 4)!
        glyphs = Self.letters(d)
    }

    /// 粒の記号を、よこ 16 ずつの升目に焼いておく。偶数が粒、奇数が反対の粒
    static func glyph(_ q: Q) -> Int { q.k.index * 2 + (q.anti ? 1 : 0) }
    private static func letters(_ d: MTLDevice) -> MTLTexture {
        let s = 128, rows = 5, w = 16 * s, h = rows * s
        precondition(K.allCases.count * 2 <= 16 * rows)
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        for k in K.allCases { for anti in [false, true] {
            let q = Q(k, anti), i = glyph(q), t = q.symbol
            // 電気の印や 0 は、右上に小さく
            let base = NSFont(name: "HiraMinProN-W6", size: 62) ?? .systemFont(ofSize: 62), a = NSMutableAttributedString(string: t, attributes: [.font: base, .foregroundColor: NSColor.white])
            if t.count > 1, let e = t.last, "+−0".contains(e) { a.addAttributes([.font: NSFont.systemFont(ofSize: 38, weight: .semibold), .baselineOffset: 24], range: NSRange(location: a.length - 1, length: 1)) }
            let l = CTLineCreateWithAttributedString(a), b = CTLineGetBoundsWithOptions(l, .useOpticalBounds)
            c.textPosition = CGPoint(x: CGFloat(i % 16 * s) + (CGFloat(s) - b.width) / 2 - b.minX, y: CGFloat((rows - 1 - i / 16) * s + 42))
            CTLineDraw(l, c)
        } }
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false), tex = d.makeTexture(descriptor: t)!
        tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: c.data!, bytesPerRow: w)
        return tex
    }

    private func canvas(_ w: Int, _ h: Int, _ old: MTLTexture?, _ f: MTLPixelFormat = .rgba16Float) -> MTLTexture? {
        if let old, old.width == w, old.height == h { return old }
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: w, height: h, mipmapped: f == .rgba16Float)
        t.usage = [.renderTarget, .shaderRead]; t.storageMode = .private
        return device.makeTexture(descriptor: t)
    }
    /// 場の高さは毎回変わる。GPU が読んでいるものを書きかえないように、4 枚を順に使う
    private func pour(_ f: Field) -> MTLBuffer? {
        let n = f.cells.count * MemoryLayout<SIMD4<Float>>.stride
        if pool.count < 4 { guard let b = device.makeBuffer(length: n, options: .storageModeShared) else { return nil }; pool.append(b) }
        turn = (turn + 1) % pool.count
        f.cells.withUnsafeBytes { pool[turn].contents().copyMemory(from: $0.baseAddress!, byteCount: n) }
        return pool[turn]
    }
    func render(_ buf: MTLCommandBuffer, _ u: Uniforms, _ field: Field?, _ list: [Inst], to out: MTLTexture) {
        let portrait = field == nil, f = canvas(out.width, out.height, portrait ? small : film)
        if portrait { small = f } else { film = f }
        floor = canvas(out.width, out.height, floor, .depth32Float)
        guard let film = f, let floor else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = film; pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pass.depthAttachment.texture = floor; pass.depthAttachment.loadAction = .clear; pass.depthAttachment.storeAction = .dontCare; pass.depthAttachment.clearDepth = 1
        guard let e = buf.makeRenderCommandEncoder(descriptor: pass) else { return }
        var u = u
        e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        e.setFragmentTexture(glyphs, index: 0)
        if let field, let b = pour(field) {
            e.setDepthStencilState(flat); e.setRenderPipelineState(back); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.setDepthStencilState(deep); e.setRenderPipelineState(water); e.setVertexBuffer(b, offset: 0, index: 1)
            e.drawIndexedPrimitives(type: .triangle, indexCount: corners, indexType: .uint32, indexBuffer: mesh, indexBufferOffset: 0)
        }
        if !list.isEmpty, let b = device.makeBuffer(bytes: list, length: list.count * MemoryLayout<Inst>.stride) {
            e.setDepthStencilState(flat); e.setRenderPipelineState(sprite); e.setVertexBuffer(b, offset: 0, index: 1)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: list.count)
        }
        e.endEncoding()
        if let m = buf.makeBlitCommandEncoder() { m.generateMipmaps(for: film); m.endEncoding() }
        let end = MTLRenderPassDescriptor()
        end.colorAttachments[0].texture = out; end.colorAttachments[0].loadAction = .dontCare; end.colorAttachments[0].storeAction = .store
        guard let g = buf.makeRenderCommandEncoder(descriptor: end) else { return }
        var p = SIMD4<Float>(portrait ? 0 : 1, u.misc.x, 0, 0)
        g.setRenderPipelineState(last); g.setFragmentTexture(film, index: 0); g.setFragmentBytes(&p, length: 16, index: 0)
        g.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        g.endEncoding()
    }

    /// 画面の外で焼いて、1枚の絵にする
    func develop(_ u: Uniforms, _ field: Field?, _ list: [Inst], width: Int, height: Int) -> CGImage? {
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        t.usage = [.renderTarget]; t.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let tex = device.makeTexture(descriptor: t), let buf = queue.makeCommandBuffer() else { return nil }
        render(buf, u, field, list, to: tex)
        if t.storageMode == .managed, let b = buf.makeBlitCommandEncoder() { b.synchronize(resource: tex); b.endEncoding() }
        buf.commit(); buf.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        tex.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        guard let p = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: 標本写真

    private var portraits: [String: CGImage] = [:]
    func portrait(_ q: Q, size: Int) -> CGImage? {
        let key = "\(q.k.rawValue)\(q.anti)\(size)"
        if let i = portraits[key] { return i }
        var u = Uniforms(); let s = Float(1 / 34.0)
        u.vp = simd_float4x4(diagonal: [s, s, 0, 1]); u.misc = [7.3, Float(size) * s / 2, 0, 0]
        let i = develop(u, nil, Painter.body(q, at: .zero, clock: 7.3, seed: 0.3, scale: q.k.light ? 1.2 : 13 / Painter.radius(q.k), label: false, way: [1, 0, 0]), width: size, height: size)
        portraits[key] = i
        return i
    }
}
