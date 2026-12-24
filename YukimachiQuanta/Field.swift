import Foundation

/// 場。どこにでもある、ゆらぐ面。波はクライン=ゴルドン方程式で伝わる
final class Field {
    static let nx = 281, nz = 211, dx = 5.0
    static let half = Vec(Double(nx - 1) * dx / 2, Double(nz - 1) * dx / 2)
    /// 波の速さ。光の粒も、同じ速さで走る
    static let c = 230.0
    /// ならびは、色（x, y, z）と高さ（w）
    private(set) var cells = [SIMD4<Float>](repeating: .zero, count: nx * nz)
    private var h = [Float](repeating: 0, count: nx * nz), v = [Float](repeating: 0, count: nx * nz), next = [SIMD4<Float>](repeating: .zero, count: nx * nz)
    /// 岸に近いほど、波がしずまる
    private let calm: [Float] = {
        var o = [Float](repeating: 0, count: nx * nz)
        for z in 0..<nz { for x in 0..<nx { let e = Float(min(x, z, nx - 1 - x, nz - 1 - z)); o[z * nx + x] = 0.45 + (e < 22 ? pow(1 - e / 22, 2) * 14 : 0) } }
        return o
    }()

    func step(_ dt: Double) {
        let n = 2, d = Float(dt) / Float(n), nx = Self.nx, nz = Self.nz, k = Float(Self.c * Self.c / (Self.dx * Self.dx)) * d, m = Float(3.0) * d
        h.withUnsafeMutableBufferPointer { h in v.withUnsafeMutableBufferPointer { v in calm.withUnsafeBufferPointer { calm in
            for _ in 0..<n {
                for z in 1..<(nz - 1) { for i in (z * nx + 1)..<(z * nx + nx - 1) {
                    v[i] += (h[i - 1] + h[i + 1] + h[i - nx] + h[i + nx] - 4 * h[i]) * k - h[i] * m
                    v[i] *= 1 - calm[i] * d
                } }
                for i in 0..<(nx * nz) { h[i] += v[i] * d }
            }
            let fade = Float(exp(-dt * 1.0)), mix = Float(min(0.2, dt * 5))
            cells.withUnsafeBufferPointer { a in next.withUnsafeMutableBufferPointer { b in
                for z in 1..<(nz - 1) { for i in (z * nx + 1)..<(z * nx + nx - 1) {
                    var c = (a[i] + (a[i - 1] + a[i + 1] + a[i - nx] + a[i + nx] - a[i] * 4) * mix) * fade
                    c.w = h[i]; b[i] = c
                } }
            } }
        } } }
        swap(&cells, &next)
    }
    /// ある点のまわりへ、山の形に力や色をくわえる
    private func around(_ p: Vec, _ r: Double, _ f: (Int, Float) -> Void) {
        let q = (p + Self.half) / Self.dx, s = r / Self.dx, w = Int(s * 2.6) + 1, cx = Int(q.x.rounded()), cz = Int(q.y.rounded())
        guard cx > -w, cz > -w, cx < Self.nx + w, cz < Self.nz + w else { return }
        for z in max(1, cz - w)..<max(2, min(Self.nz - 1, cz + w + 1)) { for x in max(1, cx - w)..<max(2, min(Self.nx - 1, cx + w + 1)) {
            let a = Double(x) - q.x, b = Double(z) - q.y; f(z * Self.nx + x, Float(exp(-(a * a + b * b) / (2 * s * s))))
        } }
    }
    func push(_ p: Vec, _ r: Double, _ a: Double) { let a = Float(a); around(p, r) { self.v[$0] += a * $1 } }
    /// 決めた高さへ、ひきよせる
    func lift(_ p: Vec, _ r: Double, to y: Double, _ k: Double) { let y = Float(y), k = Float(k); around(p, r) { self.v[$0] += (y * $1 - self.h[$0]) * k * $1 } }
    func stain(_ p: Vec, _ r: Double, _ c: SIMD3<Float>, _ a: Double) { let c = SIMD4(c * Float(a), 0); around(p, r) { self.cells[$0] += c * $1 } }
    func height(_ p: Vec) -> Double {
        let q = (p + Self.half) / Self.dx, x = Int(q.x), z = Int(q.y)
        guard x >= 0, z >= 0, x < Self.nx - 1, z < Self.nz - 1, q.x >= 0, q.y >= 0 else { return 0 }
        let u = Float(q.x - Double(x)), w = Float(q.y - Double(z)), i = z * Self.nx + x
        let a = h[i] * (1 - u) + h[i + 1] * u, b = h[i + Self.nx] * (1 - u) + h[i + Self.nx + 1] * u
        return Double(a * (1 - w) + b * w)
    }
}
