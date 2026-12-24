import Foundation

/// 飛んでいる粒
struct Bit {
    var id: Int, q: Q, m: Double, p: Vec, pos: Vec, event: Int, age = 0.0, life: Double, trail: [Vec] = [], drop = 0.0
    var energy: Double { Physics.energy(m, p) }
    var speed: Double { let e = energy; return e > 0 ? p.length / e : 0 }
}
/// クォークと反クォークをむすぶ、のびていくひも
struct Strand {
    var a: K, b: K, glue: Bool, m: Double, p: Vec, pos: Vec, axis: Double, gluon: Double?, event: Int, age = 0.0, life: Double
    var energy: Double { Physics.energy(m, p) }
    /// 端から端までの点。グルーオンがあれば、まん中で折れる
    var points: [Vec] {
        let r = Field.c * 0.8 * age, back = gluon.map { axis - $0 < 0 ? axis - 2.1 : axis + 2.1 } ?? axis + .pi
        return [pos + .polar(r, axis)] + (gluon.map { [pos + .polar(r, $0)] } ?? []) + [pos + .polar(r, back)]
    }
    func place(_ k: Double) -> Vec { let q = points, x = k * Double(q.count - 1), i = min(q.count - 2, Int(x)); return q[i] + (q[i + 1] - q[i]) * (x - Double(i)) }
}
struct Flash { enum Kind { case ring, burst, glow }; var kind: Kind, pos: Vec, tint: SIMD3<Float>, size: Double, life: Double, age = 0.0 }
/// 真空の泡。借りたエネルギーで生まれて、すぐに返して消える
struct Foam { var pos: Vec, way: Vec, tint: SIMD3<Float>, age = 0.0, life: Double }
struct News { enum Sort { case found, event, note }; var id: Int, sort: Sort, text: String, key: K? }

/// 一回ぶんの反応の、エネルギーのゆくえ
struct Ledger {
    var id: Int, E: Double, way: Way
    /// 海の外へ出ていったぶん
    var mass = 0.0, motion = 0.0, light = 0.0
    var story: [String] = []
}

/// 場の海と、そこで起きること
final class Sea {
    let field = Field()
    private(set) var bits: [Bit] = [], strands: [Strand] = [], flashes: [Flash] = [], foam: [Foam] = [], news: [News] = [], ledgers: [Ledger] = []
    private(set) var clock = 0.0
    /// 見つけた粒。"e" と、反対の粒の "e-"
    var found = Set<String>()
    /// エネルギーの升目ごとに、何が何回起きたか
    var tally: [Int: [Way: Int]] = [:]
    var shots = 0
    var magnet = true
    /// いま注いでいるところ
    var pouring: (pos: Vec, E: Double)?
    private var dice: Dice, ids = 0, bubbles = 0.0

    init(seed: UInt64? = nil) { dice = seed.map { Dice($0) } ?? Dice() }
    private func id() -> Int { ids += 1; return ids }

    // MARK: 数える

    static let low = -0.5, high = 6.0, bins = 156
    static func bin(_ E: Double) -> Int { min(bins - 1, max(0, Int((log10(E) - low) / (high - low) * Double(bins)))) }
    static func center(_ b: Int) -> Double { pow(10, low + (Double(b) + 0.5) / Double(bins) * (high - low)) }
    private func count(_ E: Double, _ w: Way) { tally[Self.bin(E), default: [:]][w, default: 0] += 1; shots += 1 }
    /// 絵にせず、結果だけを数える
    func tallyOnly(_ E: Double) { count(E, Way.draw(E, &dice)) }

    func tell(_ s: String, _ sort: News.Sort, key: K? = nil) { news.append(News(id: id(), sort: sort, text: s, key: key)); if news.count > 40 { news.removeFirst(20) } }
    @discardableResult
    private func meet(_ q: Q) -> Bool {
        let key = q.k.rawValue + (q.anti ? "-" : "")
        guard found.insert(key).inserted else { return false }
        if !found.contains(q.flip.k.rawValue + (q.flip.anti ? "-" : "")) || q == q.flip { tell("\(q.k.info.name) \(q.k.info.symbol)　を見つけた", .found, key: q.k) }
        return true
    }

    // MARK: 注ぐ

    @discardableResult
    func pour(_ E: Double, at p: Vec, way fixed: Way? = nil) -> Way {
        let w = fixed ?? Way.draw(E, &dice), n = id(), k = max(0, log10(E) + 0.5)
        if fixed == nil { count(E, w) }
        ledgers.append(Ledger(id: n, E: E, way: w)); if ledgers.count > 24 { ledgers.removeFirst() }
        field.push(p, 17, 260 + 130 * k); field.stain(p, 26, [1, 0.82, 0.48], 0.5 + 0.12 * k)
        flashes.append(Flash(kind: .ring, pos: p, tint: [1, 0.88, 0.60], size: 70 + 26 * k, life: 0.9))
        flashes.append(Flash(kind: .burst, pos: p, tint: [1, 0.90, 0.68], size: 26 + 9 * k, life: 0.7))
        let o = w.products(&dice)
        write(n, w == .light ? (E < 2 * K.e.mass ? "足りずに、光になった" : "光のまま、ひろがった") : o.count == 1 && w != .quarks && w != .gluon && w != .charm && w != .bottom ? "\(w.name) がうまれた" : "\(w.name) がうまれた")
        bear(o, mass: E, p: .zero, at: p, event: n, jet: w == .gluon)
        return w
    }
    private func write(_ n: Int, _ s: String) { if let i = ledgers.firstIndex(where: { $0.id == n }), ledgers[i].story.count < 40 { ledgers[i].story.append(s) } }

    /// 重さ M のかたまりを、つぎの粒たちに変える
    private func bear(_ o: [Out], mass M: Double, p P: Vec, at c: Vec, event n: Int, jet: Bool = false) {
        let m = Physics.masses(o, in: M, &dice), p = Physics.split(M, m, &dice)
        for (i, x) in o.enumerated() {
            let q = Physics.boost(p[i], m[i], by: P, M)
            switch x {
            case .bit(let k): add(k, m[i], q, c, n)
            case .string(let a, let b, let g):
                let axis = dice.turn()
                strands.append(Strand(a: a, b: b, glue: g, m: m[i], p: q, pos: c, axis: axis, gluon: jet || g ? axis + (dice.unit() < 0.5 ? 2.1 : -2.1) : nil, event: n, life: dice.range(0.42, 0.62) + 0.08 * min(2, log10(m[i] / 1000))))
                if !g { meet(Q(a)); meet(Q(b, true)) }
                if jet { meet(Q(.gluon)) }
            }
        }
    }
    private func add(_ q: Q, _ m: Double, _ p: Vec, _ c: Vec, _ n: Int) {
        // ほんとうの寿命は 10 の 28 乗もちがう。順番だけをのこして、目で追える長さにならしている
        var life = Double.infinity
        if let t = q.k.info.life { let e = Physics.energy(m, p); life = max(0.3, 0.3 + 0.2 * (log10(t) + 25)) * (0.55 - 0.45 * log(1 - dice.unit())) * min(1.7, e / m) }
        bits.append(Bit(id: id(), q: q, m: m, p: p, pos: c, event: n, life: life, trail: [c]))
        meet(q)
    }

    // MARK: 時間

    func step(_ dt: Double) {
        clock += dt
        // ゼロにはなれない。真空は、いつもわずかにゆれている
        for _ in 0..<2 { field.push([dice.range(-680, 680), dice.range(-500, 500)], dice.range(12, 34), dice.bell() * 11) }
        bubbles += dt * 16
        while bubbles > 1 {
            bubbles -= 1
            let k = [K.e, .e, .mu, .up, .down, .w][Int(dice.unit() * 6)], heavy = log10(max(0.5, k.mass) + 1)
            foam.append(Foam(pos: [dice.range(-560, 560), dice.range(-420, 420)], way: .polar(dice.range(9, 17) / (0.7 + 0.2 * heavy), dice.turn()), tint: k.info.tint, life: dice.range(0.55, 1.1) / (0.8 + 0.15 * heavy)))
        }
        for i in foam.indices { foam[i].age += dt }
        foam.removeAll { $0.age > $0.life }

        if let q = pouring {
            let k = max(0, log10(q.E) + 0.5)
            field.lift(q.pos, 16 + 3 * k, to: 14 + 11 * k + 3 * sin(clock * 23), 60 * dt); field.stain(q.pos, 20 + 5 * k, [1, 0.80, 0.44], dt * (0.8 + 0.25 * k))
        }
        for i in bits.indices { move(i, dt) }
        reunite(dt)

        var i = 0
        while i < strands.count {
            strands[i].age += dt; strands[i].pos += strands[i].p / max(1e-9, strands[i].energy) * Field.c * dt
            let s = strands[i], q = s.points
            for (k, x) in q.enumerated() { let t = k == 0 ? s.a.info.tint : k == q.count - 1 ? s.b.info.tint : K.gluon.info.tint; field.push(x, 9, 620 * dt * sin(s.age * 30)); field.stain(x, 11, t, dt * 3) }
            for k in stride(from: 0.1, through: 0.9, by: 0.1) { field.stain(s.place(k), 8, [1, 0.62, 0.80], dt * 1.1) }
            if s.age > s.life {
                strands.remove(at: i)
                let team = Physics.snap(s.a, s.b, mass: s.m, axis: s.axis, gluon: s.gluon, glue: s.glue, &dice)
                for h in team { let c = s.place(h.place); add(h.q, h.q.k.mass, Physics.boost(h.p, h.q.k.mass, by: s.p, s.m), c, s.event); flash(.glow, c, h.q.k.info.tint, 16, 0.5); field.push(c, 8, 70) }
                write(s.event, "ひもが切れて、\(team.count) 個の粒になった")
            } else { i += 1 }
        }

        i = 0
        while i < bits.count {
            let b = bits[i]
            if b.age >= b.life, let o = Physics.decay(b.q, mass: b.m, &dice) {
                bits.remove(at: i)
                let big = b.m > 1e4
                flash(.ring, b.pos, b.q.k.info.tint, big ? 110 : 34, big ? 0.9 : 0.6); flash(.burst, b.pos, b.q.k.info.tint, big ? 40 : 11, 0.6)
                field.push(b.pos, 10, big ? 420 : 110); field.stain(b.pos, 14, b.q.k.info.tint, big ? 1 : 0.5)
                write(b.event, "\(b.q.symbol) → " + o.map { x in switch x { case .bit(let q): q.symbol; case .string(let a, let c, let g): g ? "g g g" : Q(a).symbol + " " + Q(c, true).symbol } }.joined(separator: " "))
                bear(o, mass: b.m, p: b.p, at: b.pos, event: b.event)
            } else if abs(b.pos.x) > Field.half.x - 8 || abs(b.pos.y) > Field.half.y - 8 || (b.life == .infinity && b.age > 7.5) {
                bits.remove(at: i)
                if let k = ledgers.firstIndex(where: { $0.id == b.event }) { let s = share(b); ledgers[k].mass += s.0; ledgers[k].motion += s.1; ledgers[k].light += s.2 }
            } else { i += 1 }
        }
        for i in flashes.indices { flashes[i].age += dt }
        flashes.removeAll { $0.age > $0.life }
        field.step(dt)
    }
    private func flash(_ k: Flash.Kind, _ p: Vec, _ c: SIMD3<Float>, _ s: Double, _ l: Double) { if flashes.count < 160 { flashes.append(Flash(kind: k, pos: p, tint: c, size: s, life: l)) } }

    private func move(_ i: Int, _ dt: Double) {
        var b = bits[i]
        b.age += dt
        let e = b.energy, s = e > 0 ? b.p.length / e : 0
        // 磁場の中では、電気の向きで、曲がる向きがちがう。遅い粒ほど、よく曲がる
        if magnet, b.q.charge != 0, b.p.length > 0, let l = ledgers.last(where: { $0.id == b.event }) {
            let turn = -Double(b.q.charge) / 3 * min(0.030, 0.0011 * l.E / 2 / b.p.length) * s * Field.c * dt, c = cos(turn), n = sin(turn)
            b.p = [b.p.x * c - b.p.y * n, b.p.x * n + b.p.y * c]
        }
        if e > 0 { b.pos += b.p / e * Field.c * dt }
        // 粒は、場のさざ波。重いほど、はやくゆれる
        let c = b.q.k.info.tint, ghost = b.q.k.neutrino
        let w = b.q.k.light ? 24 : 13 + 3.2 * log10(b.m + 1), a = ghost ? 60 : b.q.k == .photon ? 420 : 560 + 90 * log10(b.m + 1)
        field.push(b.pos, b.m > 1e4 ? 14 : 8.5, a * dt * cos(b.age * w))
        if !ghost { field.stain(b.pos, b.m > 1e4 ? 20 : 9, c, dt * (b.q.k == .photon ? 1.5 : 2.4)) }
        b.drop -= s * Field.c * dt
        if b.drop < 0 { b.drop = 9; b.trail.append(b.pos); if b.trail.count > 64 { b.trail.removeFirst() } }
        bits[i] = b
    }
    /// ゆっくり離れた、粒と反対の粒は、ひきあってもどり、消えて別のものになる
    private func reunite(_ dt: Double) {
        var gone: [(Int, Int)] = []
        for i in bits.indices where !bits[i].q.anti && (bits[i].q.k == .e || bits[i].q.k == .proton) && bits[i].age > 2.2 && bits[i].speed < 0.42 {
            guard let j = bits.indices.first(where: { bits[$0].event == bits[i].event && bits[$0].q == bits[i].q.flip && bits[$0].age > 2.2 && bits[$0].speed < 0.42 }), !gone.contains(where: { $0.1 == j }) else { continue }
            let v = bits[j].pos - bits[i].pos, r = v.length
            if r < 14 { gone.append((i, j)); continue }
            let go = v / r * min(r / 2, (120 + 26_000 / (r + 40)) * dt)
            bits[i].pos += go; bits[j].pos -= go
        }
        for (i, j) in gone {
            let a = bits[i], b = bits[j], P = a.p + b.p, E = a.energy + b.energy, M = (E * E - P.dot(P)).squareRoot(), c = (a.pos + b.pos) / 2
            flash(.ring, c, [1, 0.90, 0.64], 120, 0.9); flash(.burst, c, [1, 0.92, 0.72], 34, 0.7); field.push(c, 12, 380); field.stain(c, 22, [1, 0.84, 0.5], 1)
            write(a.event, "\(a.q.symbol) と \(b.q.symbol) が出会って、消えた")
            tell(a.q.k == .e ? "出会って消えて、光にもどった" : "陽子と反陽子が消えて、軽い粒になった", .event)
            bear(a.q.k == .e ? [.bit(Q(.photon)), .bit(Q(.photon))] : [.string(.up, .up, glue: true)], mass: M, p: P, at: c, event: a.event)
        }
        if !gone.isEmpty { let ids = Set(gone.flatMap { [bits[$0.0].id, bits[$0.1].id] }); bits.removeAll { ids.contains($0.id) } }
    }

    // MARK: エネルギーのゆくえ

    /// 重さ、動き、光（ニュートリノも）に分けたもの
    private func share(_ b: Bit) -> (Double, Double, Double) { b.q.k.light ? (0, 0, b.energy) : (b.m, b.energy - b.m, 0) }
    func account(_ n: Int) -> (mass: Double, motion: Double, light: Double, string: Double)? {
        guard let l = ledgers.last(where: { $0.id == n }) else { return nil }
        var o = (mass: l.mass, motion: l.motion, light: l.light, string: 0.0)
        for b in bits where b.event == n { let s = share(b); o.mass += s.0; o.motion += s.1; o.light += s.2 }
        for s in strands where s.event == n { o.string += s.m; o.motion += s.energy - s.m }
        return o
    }
    func clear() { bits = []; strands = []; flashes = []; ledgers = []; pouring = nil }
}
