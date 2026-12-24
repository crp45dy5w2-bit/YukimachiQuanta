import Foundation

/// 海の上のようすを、光の粒のならびに書きかえる
enum Painter {
    typealias I = Lens.Inst
    typealias P3 = SIMD3<Double>
    private static func seed(_ id: Int) -> Double { Double((id &* 2654435761) & 0xFFFF) / 65536 }
    /// 重いほど、少しだけ大きく描く。ほんとうの素粒子には、大きさがない
    static func radius(_ k: K) -> Double { k.light ? 3 : 4.4 + 1.5 * log10(k.mass + 1) }

    static func scene(_ s: Sea, labels: Bool) -> [I] {
        let t = s.clock
        var under: [I] = [], lines: [I] = [], body: [I] = [], light: [I] = []
        func up(_ p: Vec, _ h: Double = 0) -> P3 { [p.x, s.field.height(p) + h, p.y] }

        for f in s.foam {
            let k = f.age / f.life, r = sin(k * .pi), a = f.pos + f.way * r, b = f.pos - f.way * r
            for p in [a, b] { under.append(I(.orb, up(p, 3), size: 5.2, tint: f.tint, alpha: 0.42 * r, k: (1.3, 0, 0))) }
        }
        for b in s.bits {
            let c = b.q.k.info.tint, r = radius(b.q.k), top = up(b.pos, r + 5), ghost = b.q.k.neutrino
            // 飛んだあと。もとのほうほど、うすくなる
            if b.q.k != .photon {
                let q = b.trail + [b.pos], n = Double(max(1, q.count - 1)), g = (ghost ? 0.14 : 0.75) * min(1, b.life == .infinity ? max(0, 7.5 - b.age) : 1)
                var from = up(q[0], 6)
                for i in 1..<max(1, q.count) { let to = up(q[i], 6); lines.append(I(.trail, from, size: 6, to: to, tint: c, alpha: g, k: (pow(Double(i - 1) / n, 1.4), pow(Double(i) / n, 1.4), 0))); from = to }
            }
            let e = b.energy, v = e > 0 ? b.p / max(b.p.length, 1e-9) : Vec(1, 0)
            body += Self.body(b.q, at: top, clock: t + seed(b.id) * 9, seed: seed(b.id), scale: min(1, 0.35 + b.age * 5, b.life == .infinity ? max(0.05, (7.5 - b.age) * 2) : 1), label: labels && b.age > 0.12, way: [v.x, 0, v.y])
        }
        for x in s.strands {
            let q = x.points, thin = min(1, x.age / x.life), snap = 1 + 0.6 * pow(thin, 6)
            for i in 1..<q.count {
                let n = 5
                for k in 0..<n { let a = q[i - 1] + (q[i] - q[i - 1]) * (Double(k) / Double(n)), b = q[i - 1] + (q[i] - q[i - 1]) * (Double(k + 1) / Double(n)); light.append(I(.trail, up(a, 11), size: 9, to: up(b, 11), tint: [1, 0.55, 0.78], alpha: 0.9 * snap, k: (1, 1, 0))) }
                light.append(I(.string, up(q[i - 1], 11), size: 11, to: up(q[i], 11), tint: [1, 0.66, 0.84], alpha: 1.1 * snap, k: (thin, 0, 0)))
            }
            if x.glue { for p in q { body += Self.body(Q(.gluon), at: up(p, 11), clock: t, seed: 0.2, scale: 1, label: labels, way: [1, 0, 0]) } } else {
                body += Self.body(Q(x.a), at: up(q[0], 11), clock: t, seed: 0.2, scale: 1, label: labels, way: [1, 0, 0]); body += Self.body(Q(x.b, true), at: up(q[q.count - 1], 11), clock: t, seed: 0.7, scale: 1, label: labels, way: [1, 0, 0])
                if q.count > 2 { body += Self.body(Q(.gluon), at: up(q[1], 11), clock: t, seed: 0.5, scale: 1, label: labels, way: [1, 0, 0]) }
            }
        }
        for f in s.flashes {
            let k = f.age / f.life, o = 1 - pow(1 - k, 2.6)
            switch f.kind {
            case .ring: under.append(I(.wave, up(f.pos, 5), size: f.size + 24, tint: f.tint, alpha: 1.3 * (1 - k), k: (o, f.size, 0)))
            case .burst: light.append(I(.burst, up(f.pos, 9), size: f.size * 2.4, tint: f.tint, alpha: 1.5 * (1 - k), k: (o, f.size * 2, 0), seed: f.pos.x * 0.013 + f.pos.y * 0.007))
            case .glow: light.append(I(.glow, up(f.pos, 9), size: f.size * 2, tint: f.tint, alpha: 1.1 * (1 - k), k: (f.size, 0, 0)))
            }
        }
        if let p = s.pouring {
            let k = max(0, log10(p.E) + 0.5), R = 60 + 15 * k, h = s.field.height(p.pos)
            under.append(I(.gather, [p.pos.x, h * 0.4 + 5, p.pos.y], size: R, tint: [1, 0.80, 0.46], alpha: 0.9, k: (0, R, 0)))
            light.append(I(.orb, [p.pos.x, h + 8, p.pos.y], size: (4 + 2.2 * k) * 4, tint: [1, 0.84, 0.52], alpha: 1.1 + 0.12 * sin(t * 31), k: (4 + 2.2 * k, 0, 0)))
            light.append(I(.glow, [p.pos.x, h + 8, p.pos.y], size: 40 + 24 * k, tint: [1, 0.72, 0.38], alpha: 0.35, k: (18 + 11 * k, 0, 0)))
        }
        return under + lines + light + body
    }

    /// 粒ひとつ。粒は光る玉、反対の粒は暗い玉に光る輪
    static func body(_ q: Q, at p: P3, clock t: Double, seed s: Double, scale z: Double, label: Bool, way: P3) -> [I] {
        let c = q.k.info.tint, r = radius(q.k) * z
        var o: [I] = []
        switch q.k {
        case .photon: o.append(I(.photon, p - way * 14 * z, size: 11 * z, to: p + way * 14 * z, tint: c, alpha: 1.35))
        case _ where q.k.neutrino: o.append(I(.orb, p, size: 9 * z, tint: c, alpha: 0.55, k: (2.2 * z, 0, 0)))
        case .positronium:
            for j in 0..<2 { let a = t * 5 + Double(j) * .pi, d = P3(cos(a), 0.45 * sin(a), 0.9 * sin(a)) * 9 * z, x = Q(.e, j == 1); o.append(I(j == 0 ? .orb : .shell, p + d, size: 16 * z, tint: c, alpha: 1, k: (4 * z, 0, 0))) ; _ = x }
            o.append(I(.glow, p, size: 34 * z, tint: c, alpha: 0.25, k: (15 * z, 0, 0)))
        default:
            if q.anti { o.append(I(.shell, p, size: r * 3.4, tint: c, k: (r, 0, 0), seed: s)) }
            else if q.k.quark || q.k == .gluon || q.k.mass > 5e4 { let R = q.k == .gluon ? 6.5 * z : r; o.append(I(.swirl, p, size: R * 3.2, tint: c, alpha: 1.1, k: (R, 0, 0), seed: s)) }
            else { o.append(I(.orb, p, size: r * 3.2, tint: c, alpha: 1.05, k: (r * 0.8, 0, 0))) }
            if q.k.mass > 5e4 { o.append(I(.glow, p, size: r * 8, tint: c, alpha: 0.42, k: (r * 3.2, 0, 0))) }
        }
        if label { o.append(I(.glyph, p + [0, r + 15, 0], size: 16, tint: c * 0.45 + 0.55, alpha: q.k.neutrino ? 0.5 : 0.95, k: (Double(Lens.glyph(q)), 0, 0))) }
        return o
    }
}
