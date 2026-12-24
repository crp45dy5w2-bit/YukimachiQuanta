import Foundation

// 素粒子の表と、エネルギーが粒に変わるときのきまり。画面なしで試せる。
// 重さとエネルギーの単位は MeV。電気は、クォークもあらわせるように 3 倍した整数

typealias Vec = SIMD2<Double>
extension SIMD2 where Scalar == Double {
    var length: Double { (x * x + y * y).squareRoot() }
    var angle: Double { atan2(y, x) }
    static func polar(_ r: Double, _ a: Double) -> Vec { [r * cos(a), r * sin(a)] }
    func dot(_ o: Vec) -> Double { x * o.x + y * o.y }
}

enum K: String, CaseIterable, Codable {
    case up, down, strange, charm, bottom, top
    case e, mu, tau, nue, numu, nutau
    case photon, gluon, w, z, higgs
    case pion, pion0, kaon, kShort, kLong, rho, omega, phi
    case proton, neutron, lambda
    case d0, dplus, b0, bplus, jpsi, psi2, upsilon
    case positronium
    var index: Int { Self.order[self]! }
    private static let order = Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($1, $0) })
    var info: Info { Info.all[index] }
    var mass: Double { info.mass }
    var neutrino: Bool { self == .nue || self == .numu || self == .nutau }
    var quark: Bool { index < 6 }
    /// 重さのない粒（ニュートリノも、ここではないものとして数える）
    var light: Bool { self == .photon || self == .gluon || neutrino }
}
struct Info {
    enum Group: String, CaseIterable { case quark = "クォーク", lepton = "レプトン", boson = "力とヒッグス", meson = "クォーク二つの粒", baryon = "クォーク三つの粒", atom = "まぼろしの原子" }
    let name: String, anti: String?, symbol: String, antiSymbol: String?
    let mass: Double, charge: Int, life: Double?, group: Group, tint: SIMD3<Float>, about: String
    private static func q(_ n: String, _ s: String, _ m: Double, _ c: Int, _ l: Double?, _ t: SIMD3<Float>, _ a: String) -> Info { Info(name: n + "クォーク", anti: "反" + n + "クォーク", symbol: s, antiSymbol: s + "\u{0304}", mass: m, charge: c, life: l, group: .quark, tint: t, about: a) }
    /// 並びは K とそろえる
    static let all: [Info] = [
        q("アップ", "u", 2.2, 2, nil, [1, 0.44, 0.34], "いちばん軽いクォーク。陽子や中性子の材料。ひとりで取り出すことはできない。"),
        q("ダウン", "d", 4.7, -1, nil, [0.40, 0.60, 1], "アップとならんで、ふつうの物質をつくるクォーク。"),
        q("ストレンジ", "s", 95, -1, nil, [0.48, 0.90, 0.58], "K中間子などの中にいる。なかなかこわれない粒が「奇妙」だったので、この名前。"),
        q("チャーム", "c", 1270, 2, nil, [0.98, 0.74, 0.30], "1974年、J/ψ という粒の発見で見つかった。"),
        q("ボトム", "b", 4180, -1, nil, [0.76, 0.52, 1], "1977年、Υ の発見で見つかった。陽子の4倍をこえる重さがある。"),
        q("トップ", "t", 172_700, 2, 5e-25, [1, 0.86, 0.72], "いちばん重い素粒子。ひもでつながる前に、こわれてしまう。"),
        Info(name: "電子", anti: "陽電子", symbol: "e−", antiSymbol: "e+", mass: 0.51099895, charge: -3, life: nil, group: .lepton, tint: [0.42, 0.80, 1], about: "いちばん軽い、電気をもつ粒。だから、エネルギーから最初につくれるようになるのも、電子と陽電子の対。"),
        Info(name: "ミュー粒子", anti: "反ミュー粒子", symbol: "μ−", antiSymbol: "μ+", mass: 105.658, charge: -3, life: 2.197e-6, group: .lepton, tint: [0.40, 0.94, 0.86], about: "電子の、重いきょうだい。宇宙からも、いつもふりそそいでいる。"),
        Info(name: "タウ粒子", anti: "反タウ粒子", symbol: "τ−", antiSymbol: "τ+", mass: 1776.9, charge: -3, life: 2.9e-13, group: .lepton, tint: [0.56, 0.68, 1], about: "電子の、いちばん重いきょうだい。陽子より重く、すぐにこわれる。"),
        Info(name: "電子ニュートリノ", anti: "反電子ニュートリノ", symbol: "ν", antiSymbol: "ν\u{0304}", mass: 0, charge: 0, life: nil, group: .lepton, tint: [0.80, 0.86, 1], about: "ほとんど何にもぶつからない。じっさいの検出器では、足りないエネルギーとして気づく。"),
        Info(name: "ミューニュートリノ", anti: "反ミューニュートリノ", symbol: "ν", antiSymbol: "ν\u{0304}", mass: 0, charge: 0, life: nil, group: .lepton, tint: [0.72, 0.92, 0.92], about: "ミュー粒子といっしょに生まれるニュートリノ。飛ぶうちに、ほかの種類へ変わる。"),
        Info(name: "タウニュートリノ", anti: "反タウニュートリノ", symbol: "ν", antiSymbol: "ν\u{0304}", mass: 0, charge: 0, life: nil, group: .lepton, tint: [0.80, 0.80, 0.98], about: "タウ粒子といっしょに生まれるニュートリノ。直接とらえられたのは2000年。"),
        Info(name: "光子", anti: nil, symbol: "γ", antiSymbol: nil, mass: 0, charge: 0, life: nil, group: .boson, tint: [1, 0.86, 0.48], about: "光の粒。重さがなく、いつも光の速さで走る。粒と反対の粒が出会うと、光にもどる。"),
        Info(name: "グルーオン", anti: nil, symbol: "g", antiSymbol: nil, mass: 0, charge: 0, life: nil, group: .boson, tint: [1, 0.62, 0.84], about: "クォークどうしをむすぶ力の粒。1979年、三つにわかれた粒のふきだしで見つかった。"),
        Info(name: "W粒子", anti: "W粒子（−）", symbol: "W+", antiSymbol: "W−", mass: 80_377, charge: 3, life: 3.2e-25, group: .boson, tint: [1, 0.58, 0.40], about: "弱い力の粒。粒の種類を変えることができ、中性子が陽子に変わるときにも、はたらいている。"),
        Info(name: "Z粒子", anti: nil, symbol: "Z", antiSymbol: nil, mass: 91_188, charge: 0, life: 2.6e-25, group: .boson, tint: [0.72, 0.76, 1], about: "弱い力の、電気のない粒。91.2 GeV をぴったりねらうと、とてもよく生まれる。"),
        Info(name: "ヒッグス粒子", anti: nil, symbol: "H", antiSymbol: nil, mass: 125_250, charge: 0, life: 1.6e-22, group: .boson, tint: [1, 0.94, 0.66], about: "素粒子に重さをあたえる、ヒッグス場のさざ波。2012年に見つかった。"),
        Info(name: "パイ中間子", anti: "パイ中間子（−）", symbol: "π+", antiSymbol: "π−", mass: 139.570, charge: 3, life: 2.6e-8, group: .meson, tint: [1, 0.60, 0.66], about: "陽子と中性子をくっつける力の、にない手。湯川秀樹が予言した。"),
        Info(name: "中性パイ中間子", anti: nil, symbol: "π0", antiSymbol: nil, mass: 134.977, charge: 0, life: 8.4e-17, group: .meson, tint: [1, 0.74, 0.64], about: "すぐに、二つの光に変わる。"),
        Info(name: "K中間子", anti: "K中間子（−）", symbol: "K+", antiSymbol: "K−", mass: 493.68, charge: 3, life: 1.24e-8, group: .meson, tint: [0.62, 0.92, 0.50], about: "ストレンジクォークをふくむ粒。かならず、ストレンジと反ストレンジの組で生まれる。"),
        Info(name: "短命の中性K中間子", anti: nil, symbol: "Ks", antiSymbol: nil, mass: 497.61, charge: 0, life: 9.0e-11, group: .meson, tint: [0.72, 0.90, 0.50], about: "二つのパイ中間子に、すぐこわれるほうの K0。"),
        Info(name: "長命の中性K中間子", anti: nil, symbol: "KL", antiSymbol: nil, mass: 497.61, charge: 0, life: 5.1e-8, group: .meson, tint: [0.56, 0.82, 0.52], about: "なかなかこわれないほうの K0。粒と反対の粒が、ほんの少しちがうことを教えてくれた。"),
        Info(name: "ロー中間子", anti: nil, symbol: "ρ", antiSymbol: nil, mass: 775.3, charge: 0, life: 4.5e-24, group: .meson, tint: [1, 0.50, 0.56], about: "生まれたとたんに、二つのパイ中間子になる。寿命が短いので、山のはばが広い。"),
        Info(name: "オメガ中間子", anti: nil, symbol: "ω", antiSymbol: nil, mass: 782.7, charge: 0, life: 7.6e-23, group: .meson, tint: [1, 0.64, 0.46], about: "ρ のすぐとなりにいる。三つのパイ中間子になることが多い。"),
        Info(name: "ファイ中間子", anti: nil, symbol: "φ", antiSymbol: nil, mass: 1019.46, charge: 0, life: 1.55e-22, group: .meson, tint: [0.56, 0.96, 0.66], about: "ストレンジと反ストレンジの組。だから、K中間子の対になりやすい。"),
        Info(name: "陽子", anti: "反陽子", symbol: "p", antiSymbol: "p\u{0304}", mass: 938.272, charge: 3, life: nil, group: .baryon, tint: [1, 0.42, 0.28], about: "原子の芯の材料。中のクォークの重さは 1% ほどで、のこりは、とじこめられたエネルギーの重さ。"),
        Info(name: "中性子", anti: "反中性子", symbol: "n", antiSymbol: "n\u{0304}", mass: 939.565, charge: 0, life: 880, group: .baryon, tint: [0.42, 0.56, 0.98], about: "ひとりでいると、10分あまりで陽子に変わる。"),
        Info(name: "ラムダ粒子", anti: "反ラムダ粒子", symbol: "Λ", antiSymbol: "Λ\u{0304}", mass: 1115.68, charge: 0, life: 2.6e-10, group: .baryon, tint: [0.60, 0.86, 0.72], about: "中性子のダウンが一つ、ストレンジに替わった粒。"),
        Info(name: "D0中間子", anti: "反D0中間子", symbol: "D0", antiSymbol: "D\u{0304}0", mass: 1864.8, charge: 0, life: 4.1e-13, group: .meson, tint: [1, 0.80, 0.42], about: "チャームと反アップの組。"),
        Info(name: "D中間子", anti: "D中間子（−）", symbol: "D+", antiSymbol: "D−", mass: 1869.7, charge: 3, life: 1.03e-12, group: .meson, tint: [0.98, 0.70, 0.36], about: "チャームと反ダウンの組。3.73 GeV をこえると、対でつくれる。"),
        Info(name: "B0中間子", anti: "反B0中間子", symbol: "B0", antiSymbol: "B\u{0304}0", mass: 5279.7, charge: 0, life: 1.52e-12, group: .meson, tint: [0.78, 0.60, 1], about: "ダウンと反ボトムの組。飛びながら、反対の粒に変わったり、もどったりする（ここでは省いている）。"),
        Info(name: "B中間子", anti: "B中間子（−）", symbol: "B+", antiSymbol: "B−", mass: 5279.3, charge: 3, life: 1.64e-12, group: .meson, tint: [0.70, 0.52, 0.98], about: "アップと反ボトムの組。つくばの KEKB では、この仲間を大量につくって調べた。"),
        Info(name: "ジェイプサイ", anti: nil, symbol: "J/ψ", antiSymbol: nil, mass: 3096.9, charge: 0, life: 7.1e-21, group: .meson, tint: [1, 0.78, 0.36], about: "チャームと反チャームの組。1974年、二つのグループが同時に見つけたので、名前が二つついた。"),
        Info(name: "プサイ・プライム", anti: nil, symbol: "ψ'", antiSymbol: nil, mass: 3686.1, charge: 0, life: 2.2e-21, group: .meson, tint: [1, 0.70, 0.48], about: "J/ψ と同じ組の、エネルギーが高いすがた。J/ψ に落ちることが多い。"),
        Info(name: "ウプシロン", anti: nil, symbol: "Υ", antiSymbol: nil, mass: 9460.4, charge: 0, life: 1.2e-20, group: .meson, tint: [0.80, 0.58, 1], about: "ボトムと反ボトムの組。9.46 GeV に、細い山をつくる。"),
        Info(name: "ポジトロニウム", anti: nil, symbol: "Ps", antiSymbol: nil, mass: 1.0219911, charge: 0, life: 1.4e-7, group: .atom, tint: [0.66, 0.88, 1], about: "電子と陽電子が、たがいをまわる、かりそめの原子。やがて消えて、光になる。"),
    ]
    static let count = all.count
}

/// 粒の種類と、反対の粒かどうか
struct Q: Hashable {
    var k: K, anti = false
    init(_ k: K, _ anti: Bool = false) { self.k = k; self.anti = anti && k.info.anti != nil }
    var flip: Q { Q(k, !anti) }
    var charge: Int { anti ? -k.info.charge : k.info.charge }
    var name: String { anti ? k.info.anti! : k.info.name }
    var symbol: String { anti ? k.info.antiSymbol! : k.info.symbol }
    /// 陽子の仲間の数と、電子・ミュー・タウの仲間の数
    var count: SIMD4<Int> {
        let s = anti ? -1 : 1
        switch k {
        case .proton, .neutron, .lambda: return [s, 0, 0, 0]
        case .e, .nue: return [0, s, 0, 0]
        case .mu, .numu: return [0, 0, s, 0]
        case .tau, .nutau: return [0, 0, 0, s]
        default: return .zero
        }
    }
}
/// 生まれるもの。ひもは、クォークと反クォークをむすぶ、エネルギーのかたまり
enum Out: Hashable {
    case bit(Q), string(K, K, glue: Bool)
    var flip: Out { switch self { case .bit(let q): .bit(q.flip); case .string(let a, let b, let g): .string(b, a, glue: g) } }
    var charge: Int { switch self { case .bit(let q): q.charge; case .string(let a, let b, _): a.info.charge - b.info.charge } }
    var least: Double { switch self { case .bit(let q): q.k.mass; case .string(let a, let b, _): Physics.least(a, b) } }
}
struct Mode { let w: Double, out: [Out] }

struct Dice: RandomNumberGenerator {
    var s: UInt64
    init(_ s: UInt64 = .random(in: 0 ... .max)) { self.s = s }
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { .random(in: 0..<1, using: &self) }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    mutating func turn() -> Double { range(0, 2 * .pi) }
    mutating func bell() -> Double { sqrt(-2 * log(1 - unit())) * cos(turn()) }
    mutating func pick(_ w: [Double]) -> Int { var r = unit() * w.reduce(0, +); for (i, x) in w.enumerated() { if r < x { return i }; r -= x }; return w.lastIndex { $0 > 0 } ?? 0 }
}

enum Physics {
    static func energy(_ m: Double, _ p: Vec) -> Double { (m * m + p.dot(p)).squareRoot() }
    /// 止まっている人から見た運動量を、重さ M・運動量 P で動くかたまりの中の粒に、うつしかえる
    static func boost(_ p: Vec, _ m: Double, by P: Vec, _ M: Double) -> Vec {
        let E = energy(M, P), e = energy(m, p), k = P.dot(p) / (M * (E + M)) + e / M
        return p + P * k
    }
    /// 重さ M が a と b に分かれるときの、いきおい
    static func push(_ M: Double, _ a: Double, _ b: Double) -> Double { max(0, (M - a - b) * (M + a + b) * (M - a + b) * (M + a - b)).squareRoot() / (2 * M) }

    /// 重さ M のかたまりを、いくつかに分ける。エネルギーといきおいの合計は、いつも変わらない
    static func split(_ M: Double, _ m: [Double], _ d: inout Dice) -> [Vec] {
        if m.count == 1 { return [.zero] }
        let spare = M - m.reduce(0, +)
        // 途中のかたまりの重さを、くじできめる
        var best: [Double] = [], top = -1.0
        for _ in 0..<(m.count > 2 ? 6 : 1) {
            let r = [0] + (0..<(m.count - 2)).map { _ in d.unit() }.sorted() + [1]
            var c = [Double](repeating: 0, count: m.count), s = 0.0
            for i in m.indices { s += m[i]; c[i] = s + r[max(0, i)] * spare * (i == 0 ? 0 : 1) }
            let w = (1..<m.count).reduce(1.0) { $0 * push(c[$1], c[$1 - 1], m[$1]) }
            if w > top { top = w; best = c }
        }
        var out: [Vec] = [.zero]
        for i in 1..<m.count {
            let p = Vec.polar(push(best[i], best[i - 1], m[i]), d.turn())
            // ひとつめは、重さがゼロのこともあるので、そのまま反対へ
            if i == 1 { out[0] = -p } else { for j in 0..<i { out[j] = boost(out[j], m[j], by: -p, best[i - 1]) } }
            out.append(p)
        }
        return out
    }

    // MARK: こわれかた

    private static func b(_ k: K) -> Out { .bit(Q(k)) }
    private static func a(_ k: K) -> Out { .bit(Q(k, true)) }
    private static func s(_ x: K, _ y: K, _ glue: Bool = false) -> Out { .string(x, y, glue: glue) }
    private static func glue(_ w: Double) -> [Mode] { [Mode(w: w * 0.4, out: [s(.up, .up, true)]), Mode(w: w * 0.4, out: [s(.down, .down, true)]), Mode(w: w * 0.2, out: [s(.strange, .strange, true)])] }
    /// おもなこわれかたと、割合。細かいものは、まとめたり省いたりしている
    static let modes: [K: [Mode]] = [
        .mu: [Mode(w: 1, out: [b(.e), a(.nue), b(.numu)])],
        .tau: [Mode(w: 17.8, out: [b(.e), a(.nue), b(.nutau)]), Mode(w: 17.4, out: [b(.mu), a(.numu), b(.nutau)]), Mode(w: 10.8, out: [a(.pion), b(.nutau)]), Mode(w: 25.5, out: [a(.pion), b(.pion0), b(.nutau)]), Mode(w: 9.3, out: [a(.pion), b(.pion0), b(.pion0), b(.nutau)]), Mode(w: 9.0, out: [a(.pion), a(.pion), b(.pion), b(.nutau)])],
        .top: [Mode(w: 1, out: [b(.w), s(.bottom, .down)])],
        .w: [Mode(w: 10.8, out: [a(.e), b(.nue)]), Mode(w: 10.8, out: [a(.mu), b(.numu)]), Mode(w: 10.8, out: [a(.tau), b(.nutau)]), Mode(w: 34, out: [s(.up, .down)]), Mode(w: 33, out: [s(.charm, .strange)])],
        .z: [Mode(w: 3.4, out: [b(.e), a(.e)]), Mode(w: 3.4, out: [b(.mu), a(.mu)]), Mode(w: 3.4, out: [b(.tau), a(.tau)]), Mode(w: 6.7, out: [b(.nue), a(.nue)]), Mode(w: 6.7, out: [b(.numu), a(.numu)]), Mode(w: 6.7, out: [b(.nutau), a(.nutau)]), Mode(w: 11.6, out: [s(.up, .up)]), Mode(w: 15.6, out: [s(.down, .down)]), Mode(w: 15.6, out: [s(.strange, .strange)]), Mode(w: 12, out: [s(.charm, .charm)]), Mode(w: 15.1, out: [s(.bottom, .bottom)])],
        // 二つの光になるのは、ほんとうは 0.2%。見られるように 3% にしてある
        .higgs: [Mode(w: 57, out: [s(.bottom, .bottom)]), Mode(w: 21, out: [b(.w), a(.w)]), Mode(w: 6.3, out: [b(.tau), a(.tau)]), Mode(w: 2.9, out: [s(.charm, .charm)]), Mode(w: 2.6, out: [b(.z), b(.z)]), Mode(w: 3, out: [b(.photon), b(.photon)])] + glue(8),
        .pion: [Mode(w: 1, out: [a(.mu), b(.numu)])],
        .pion0: [Mode(w: 1, out: [b(.photon), b(.photon)])],
        .kaon: [Mode(w: 63.6, out: [a(.mu), b(.numu)]), Mode(w: 20.7, out: [b(.pion), b(.pion0)]), Mode(w: 5.6, out: [b(.pion), b(.pion), a(.pion)]), Mode(w: 5.1, out: [b(.pion0), a(.e), b(.nue)]), Mode(w: 3.4, out: [b(.pion0), a(.mu), b(.numu)])],
        .kShort: [Mode(w: 69, out: [b(.pion), a(.pion)]), Mode(w: 31, out: [b(.pion0), b(.pion0)])],
        .kLong: [Mode(w: 20, out: [a(.pion), a(.e), b(.nue)]), Mode(w: 20, out: [b(.pion), b(.e), a(.nue)]), Mode(w: 13.5, out: [a(.pion), a(.mu), b(.numu)]), Mode(w: 13.5, out: [b(.pion), b(.mu), a(.numu)]), Mode(w: 19.5, out: [b(.pion0), b(.pion0), b(.pion0)]), Mode(w: 12.5, out: [b(.pion), a(.pion), b(.pion0)])],
        .rho: [Mode(w: 1, out: [b(.pion), a(.pion)])],
        .omega: [Mode(w: 89, out: [b(.pion), a(.pion), b(.pion0)]), Mode(w: 8.3, out: [b(.pion0), b(.photon)]), Mode(w: 1.5, out: [b(.pion), a(.pion)])],
        .phi: [Mode(w: 49, out: [b(.kaon), a(.kaon)]), Mode(w: 34, out: [b(.kLong), b(.kShort)]), Mode(w: 15, out: [b(.pion), a(.pion), b(.pion0)])],
        .neutron: [Mode(w: 1, out: [b(.proton), b(.e), a(.nue)])],
        .lambda: [Mode(w: 64, out: [b(.proton), a(.pion)]), Mode(w: 36, out: [b(.neutron), b(.pion0)])],
        .d0: [Mode(w: 4, out: [a(.kaon), b(.pion)]), Mode(w: 14, out: [a(.kaon), b(.pion), b(.pion0)]), Mode(w: 8, out: [a(.kaon), b(.pion), b(.pion), a(.pion)]), Mode(w: 3.5, out: [a(.kaon), a(.e), b(.nue)]), Mode(w: 3.4, out: [a(.kaon), a(.mu), b(.numu)]), Mode(w: 3, out: [b(.kShort), b(.pion), a(.pion)])],
        .dplus: [Mode(w: 9.4, out: [a(.kaon), b(.pion), b(.pion)]), Mode(w: 7.3, out: [b(.kShort), b(.pion), b(.pion0)]), Mode(w: 8.8, out: [b(.kLong), a(.e), b(.nue)]), Mode(w: 8.8, out: [b(.kShort), a(.mu), b(.numu)])],
        .bplus: [Mode(w: 5, out: [a(.d0), b(.pion)]), Mode(w: 13, out: [a(.d0), b(.pion), b(.pion0)]), Mode(w: 6, out: [a(.d0), b(.pion), b(.pion), a(.pion)]), Mode(w: 5, out: [a(.d0), a(.e), b(.nue)]), Mode(w: 5, out: [a(.d0), a(.mu), b(.numu)]), Mode(w: 1, out: [a(.d0), a(.tau), b(.nutau)]), Mode(w: 1, out: [b(.jpsi), b(.kaon)])],
        .b0: [Mode(w: 5, out: [a(.dplus), b(.pion)]), Mode(w: 13, out: [a(.dplus), b(.pion), b(.pion0)]), Mode(w: 6, out: [a(.dplus), b(.pion), b(.pion), a(.pion)]), Mode(w: 5, out: [a(.dplus), a(.e), b(.nue)]), Mode(w: 5, out: [a(.dplus), a(.mu), b(.numu)]), Mode(w: 1, out: [a(.dplus), a(.tau), b(.nutau)]), Mode(w: 1, out: [b(.jpsi), b(.kShort)])],
        .jpsi: [Mode(w: 6, out: [b(.e), a(.e)]), Mode(w: 6, out: [b(.mu), a(.mu)])] + glue(88),
        .psi2: [Mode(w: 35, out: [b(.jpsi), b(.pion), a(.pion)]), Mode(w: 18, out: [b(.jpsi), b(.pion0), b(.pion0)]), Mode(w: 0.8, out: [b(.e), a(.e)]), Mode(w: 0.8, out: [b(.mu), a(.mu)])] + glue(44),
        .upsilon: [Mode(w: 2.4, out: [b(.e), a(.e)]), Mode(w: 2.5, out: [b(.mu), a(.mu)]), Mode(w: 2.6, out: [b(.tau), a(.tau)])] + glue(92),
        .positronium: [Mode(w: 25, out: [b(.photon), b(.photon)]), Mode(w: 75, out: [b(.photon), b(.photon), b(.photon)])],
    ]
    /// どうこわれるかを、くじでえらぶ。軽すぎてできないものは、えらばれない
    static func decay(_ q: Q, mass M: Double, _ d: inout Dice) -> [Out]? {
        guard let all = modes[q.k] else { return nil }
        // 重い粒が、足りない重さのまま、ちらりとあらわれることもある
        let ok = all.filter { m in q.k == .higgs && m.out.contains { $0 == .bit(Q(.w)) || $0 == .bit(Q(.z)) } || m.out.reduce(0) { $0 + $1.least } < M }
        guard !ok.isEmpty else { return nil }
        let o = ok[d.pick(ok.map(\.w))].out
        return q.anti ? o.map(\.flip) : o
    }
    /// 生まれるものの重さ。ひもの重さと、足りない W・Z の重さは、くじできまる
    static func masses(_ o: [Out], in M: Double, _ d: inout Dice) -> [Double] {
        if o.count == 1 { return [M] }
        var m = o.map(\.least)
        for (i, x) in o.enumerated() { if case .string = x { m[i] = min(m[i] + 1500 + 9000 * d.unit(), m[i] + (M - m.reduce(0, +)) * 0.5) } }
        if m.reduce(0, +) > M { let i = d.unit() < 0.5 ? 0 : 1, room = M - m[1 - i]; m[i] = d.range(min(9000, room * 0.4), room * 0.97) }
        return m
    }

    // MARK: ひもが切れて、粒のふきだしになる

    static func meson(_ a: K, _ b: K, _ d: inout Dice, plain: Bool = false) -> Q? {
        switch (a, b) {
        case (.up, .up), (.down, .down): let r = plain ? 0 : d.unit(); return Q(r < 0.72 ? .pion0 : r < 0.87 ? .rho : .omega)
        case (.up, .down): return Q(.pion); case (.down, .up): return Q(.pion, true)
        case (.up, .strange): return Q(.kaon); case (.strange, .up): return Q(.kaon, true)
        case (.down, .strange), (.strange, .down): return Q(d.unit() < 0.5 ? .kShort : .kLong)
        case (.strange, .strange): return Q(.phi)
        case (.charm, .up): return Q(.d0); case (.up, .charm): return Q(.d0, true)
        case (.charm, .down): return Q(.dplus); case (.down, .charm): return Q(.dplus, true)
        case (.up, .bottom): return Q(.bplus); case (.bottom, .up): return Q(.bplus, true)
        case (.down, .bottom): return Q(.b0); case (.bottom, .down): return Q(.b0, true)
        default: return nil
        }
    }
    static func baryon(_ a: K) -> K? { [.up: .proton, .down: .neutron, .strange: .lambda][a] }
    private static let leastTable: [[Double]] = {
        var d = Dice(1); let k: [K] = [.up, .down, .strange, .charm, .bottom]
        return k.map { a in k.map { b in [K.up, .down].compactMap { x in guard let p = meson(a, x, &d, plain: true), let q = meson(x, b, &d, plain: true) else { return nil }; return p.k.mass + q.k.mass }.min()! + 1 } }
    }()
    /// そのひもから粒をつくるのに、いちばん少なくていい重さ
    static func least(_ a: K, _ b: K) -> Double { leastTable[a.index][b.index] }

    /// 重さ M のひもを切って、粒にする。place は、ひもの端（0）から端（1）までの、生まれる場所
    static func snap(_ a: K, _ b: K, mass M: Double, axis: Double, gluon: Double?, glue: Bool, _ d: inout Dice) -> [(q: Q, p: Vec, place: Double)] {
        let L = log(max(1.2, M / 1000)), mean = 2 + 2.5 * L + (glue ? 1 : 0)
        var n = min(17, max(2, Int((mean + d.bell() * 0.35 * sqrt(mean) + 0.5).rounded(.down)))), team: [Q] = [], tries = 0
        search: while true {
            tries += 1; if tries % 6 == 0, n > 2 { n -= 1 }
            team = []
            // 切れ目ごとに、クォークと反クォークの対が生まれる。nil は、二つ組の対（陽子の仲間になる）
            var cuts: [K?] = [a]
            for i in 1..<n {
                let edge = (i == 1 && a.index > 2) || (i == n - 1 && b.index > 2), r = d.unit()
                if edge || cuts[i - 1] == nil || (i == n - 1 && b.index > 2) { cuts.append(r < 0.5 ? .up : .down) }
                else { cuts.append(r < 0.08 ? nil : r < 0.50 ? .up : r < 0.92 || edge ? .down : .strange) }
            }
            cuts.append(b)
            for i in 0..<n {
                switch (cuts[i], cuts[i + 1]) {
                case (let x?, let y?): guard let m = meson(x, y, &d, plain: tries > 60) else { continue search }; team.append(m)
                case (let x?, nil): guard let k = baryon(x) else { continue search }; team.append(Q(k))
                case (nil, let y?): guard let k = baryon(y) else { continue search }; team.append(Q(k, true))
                default: continue search
                }
            }
            let sum = team.reduce(0) { $0 + $1.k.mass }
            if sum < M * (tries > 40 ? 0.99999 : 0.85) { break }
        }
        let m = team.map(\.k.mass)
        if n == 2 { let p = Vec.polar(push(M, m[0], m[1]), axis); return [(team[0], p, 0.1), (team[1], -p, 0.9)] }
        var p: [Vec] = []
        for i in 0..<n {
            let r = (Double(i) + 0.5) / Double(n), soft = Vec(d.bell(), d.bell()) * 260
            if let g = gluon {
                // 三つのふきだし。まん中の粒は、グルーオンの向きへ
                let j = r < 0.36 ? 0 : r < 0.64 ? 1 : 2, way = j == 0 ? axis : j == 1 ? g : axis + (axis - g < 0 ? -2.1 : 2.1)
                p.append(.polar(M * 0.5 * -log(1 - d.unit() * 0.95) / Double(n) * 1.4, way) + soft)
            } else {
                let y = (1 - 2 * r) * L * 0.85 + d.bell() * 0.25, side = d.bell() * 300, z = (m[i] * m[i] + side * side).squareRoot() * sinh(y)
                p.append(Vec(z * cos(axis) - side * sin(axis), z * sin(axis) + side * cos(axis)))
            }
        }
        // 合計がゼロになるようにして、エネルギーがぴったり合うまで、いきおいを伸び縮みさせる
        let weight = p.map { $0.length + 50 }, all = weight.reduce(0, +), drift = p.reduce(.zero, +)
        for i in 0..<n { p[i] -= drift * (weight[i] / all) }
        var lo = 0.0, hi = 1.0
        func total(_ k: Double) -> Double { (0..<n).reduce(0) { $0 + energy(m[$1], p[$1] * k) } }
        while total(hi) < M { hi *= 2 }
        for _ in 0..<80 { let k = (lo + hi) / 2; if total(k) < M { lo = k } else { hi = k } }
        return (0..<n).map { (team[$0], p[$0] * hi, (Double($0) + 0.5) / Double(n)) }
    }
}

/// 注いだエネルギーが、はじめに何になるか
enum Way: String, CaseIterable, Codable {
    case light, positronium, e, mu, tau, rho, omega, phi, kaons, protons, neutrons, jpsi, psi2, upsilon, quarks, charm, bottom, gluon, z, ww, zz, zh, top
    var name: String {
        switch self {
        case .light: "光のまま"; case .positronium: "ポジトロニウム"; case .e: "電子の対"; case .mu: "ミューの対"; case .tau: "タウの対"
        case .rho: "ρ"; case .omega: "ω"; case .phi: "φ"; case .kaons: "K の対"; case .protons: "陽子の対"; case .neutrons: "中性子の対"
        case .jpsi: "J/ψ"; case .psi2: "ψ'"; case .upsilon: "Υ"; case .quarks: "クォーク"; case .charm: "チャーム"; case .bottom: "ボトム"; case .gluon: "三つのジェット"
        case .z: "Z"; case .ww: "W の対"; case .zz: "Z の対"; case .zh: "Z と H"; case .top: "トップの対"
        }
    }
    var tint: SIMD3<Float> {
        let k: K = switch self { case .light: .photon; case .positronium: .positronium; case .e: .e; case .mu: .mu; case .tau: .tau; case .rho: .rho; case .omega: .omega; case .phi: .phi; case .kaons: .kaon; case .protons: .proton; case .neutrons: .neutron; case .jpsi: .jpsi; case .psi2: .psi2; case .upsilon: .upsilon; case .quarks: .up; case .charm: .charm; case .bottom: .bottom; case .gluon: .gluon; case .z, .zz: .z; case .ww: .w; case .zh: .higgs; case .top: .top }
        return k.info.tint
    }
    private static let list = Way.allCases

    /// 起こりやすさ。電子と陽電子の衝突実験をお手本に、細い山は太く、高い山は低く、見やすくしてある
    static func odds(_ E: Double) -> [Double] {
        func open(_ m: Double, _ n: Double) -> Double { guard E > m + n else { return 0 }; let b = 2 * Physics.push(E, m, n) / E; return b * (3 - b * b) / 2 }
        func peak(_ m: Double, _ width: Double, _ h: Double, above: Double = 0) -> Double { E <= above ? 0 : h * width * width / 4 / ((E - m) * (E - m) + width * width / 4) }
        func ramp(_ a: Double, _ b: Double) -> Double { min(1, max(0, (E - a) / (b - a))) }
        let L = log10(E), hot = min(1, max(0, L - 2))
        return list.map { w in
            switch w {
            case .light: 1 + 6 * hot
            case .positronium: E > K.positronium.mass && E < 1.09 ? 2 : 0
            case .e: open(K.e.mass, K.e.mass)
            case .mu: open(K.mu.mass, K.mu.mass)
            case .tau: open(K.tau.mass, K.tau.mass)
            case .rho: peak(775, 149, 24, above: 281)
            case .omega: peak(782.7, 40, 14, above: 420)
            case .phi: peak(1019.5, 60, 60, above: 1000)
            case .kaons: E > 1060 && E < 2600 ? 0.5 * open(493.7, 493.7) : 0
            case .protons: E < 3100 ? 0.7 * open(938.3, 938.3) * (1 - ramp(2300, 3100)) : 0
            case .neutrons: E < 3100 ? 0.5 * open(939.6, 939.6) * (1 - ramp(2300, 3100)) : 0
            case .jpsi: peak(3096.9, 240, 100, above: 2900)
            case .psi2: peak(3686.1, 200, 50, above: 3500)
            case .upsilon: peak(9460.4, 800, 100, above: 8600)
            case .quarks: 2 * ramp(1300, 2200)
            case .charm: 1.33 * ramp(3745, 4300)
            case .bottom: 0.34 * ramp(10_570, 11_500)
            case .gluon: 0.8 * ramp(12_000, 32_000)
            case .z: peak(91_188, 6000, 160, above: 40_000)
            case .ww: 3 * open(80_377, 80_377)
            case .zz: 0.7 * open(91_188, 91_188)
            case .zh: 1.4 * open(91_188, 125_250)
            case .top: 1.6 * open(172_700, 172_700)
            }
        }
    }
    static func draw(_ E: Double, _ d: inout Dice) -> Way { list[d.pick(odds(E))] }

    func products(_ d: inout Dice) -> [Out] {
        func pair(_ k: K) -> [Out] { [.bit(Q(k)), .bit(Q(k, true))] }
        func light() -> K { [K.up, .down, .strange][d.pick([4, 1, 1])] }
        switch self {
        case .light: return pair(.photon)
        case .positronium: return [.bit(Q(.positronium)), .bit(Q(.photon))]
        case .e: return pair(.e); case .mu: return pair(.mu); case .tau: return pair(.tau)
        case .rho: return [.bit(Q(.rho))]; case .omega: return [.bit(Q(.omega))]; case .phi: return [.bit(Q(.phi))]
        case .kaons: return pair(.kaon); case .protons: return pair(.proton); case .neutrons: return pair(.neutron)
        case .jpsi: return [.bit(Q(.jpsi))]; case .psi2: return [.bit(Q(.psi2))]; case .upsilon: return [.bit(Q(.upsilon))]
        case .quarks, .gluon: let q = light(); return [.string(q, q, glue: false)]
        case .charm: return [.string(.charm, .charm, glue: false)]
        case .bottom: return [.string(.bottom, .bottom, glue: false)]
        case .z: return [.bit(Q(.z))]; case .ww: return pair(.w); case .zz: return pair(.z)
        case .zh: return [.bit(Q(.z)), .bit(Q(.higgs))]; case .top: return pair(.top)
        }
    }
}
