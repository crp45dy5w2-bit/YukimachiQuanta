import SwiftUI

/// 計器の列。動くところだけが、それぞれ描きなおされる
struct Gauges: View {
    @Environment(\.frost) private var frost
    let store: SeaStore
    let open: (K) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Census(store: store, pulse: store.pulse)
            Mountains(store: store, pulse: store.pulse, dial: store.dial)
            thaw
            Reaction(store: store, pulse: store.pulse, dial: store.dial)
            thaw
            Guide(store: store)
            thaw
            Experiment(store: store, dial: store.dial)
            Spacer(minLength: 0)
        }
        .foregroundStyle(frost.main)
        .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(TownSky(store: store, dial: store.dial))
        .overlay(alignment: .leading) { Rectangle().fill(frost.snow.opacity(0.16)).frame(width: 1) }
    }
    /// 両はしが消える、うすい線
    private var thaw: some View { LinearGradient(colors: [.clear, frost.snow.opacity(0.22), .clear], startPoint: .leading, endPoint: .trailing).frame(height: 1) }
}
struct Title: View {
    let text: String
    @Environment(\.frost) private var frost
    var body: some View { Text(text).font(.mincho(12)).foregroundStyle(frost.sub) }
}

struct Census: View {
    @Environment(\.frost) private var frost
    @ObservedObject var store: SeaStore
    @ObservedObject var pulse: Signal
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("粒").font(.mincho(12)).foregroundStyle(frost.sub)
            Text("\(store.kinds)").font(.mincho(30))
            Text("/ \(Info.count)").font(.mincho(12)).foregroundStyle(frost.sub)
            Spacer()
            Text("注いだ回数").font(.mincho(12)).foregroundStyle(frost.sub)
            Text("\(store.sea.shots)").font(.mincho(17)).lineLimit(1).minimumScaleFactor(0.6)
            Button { store.day.toggle() } label: { Image(systemName: store.day ? "sun.max" : "moon.stars").font(.system(size: 13)).foregroundStyle(frost.sub).frame(width: 24, height: 22).contentShape(Rectangle()) }
                .buttonStyle(.plain).focusable(false).help(store.day ? "夜にする" : "昼にする").accessibilityLabel(store.day ? "夜にする" : "昼にする").padding(.trailing, -5).padding(.vertical, -4)
        }
    }
}

/// エネルギーごとの、粒になった割合。くりかえすと、山が見えてくる
struct Mountains: View {
    @Environment(\.frost) private var frost
    let store: SeaStore
    @ObservedObject var pulse: Signal
    @ObservedObject var dial: Signal
    @State private var over: Int?
    private static let peaks: [(E: Double, name: String, k: K)] = [(775, "ρ", .rho), (1019, "φ", .phi), (3097, "J/ψ", .jpsi), (9460, "Υ", .upsilon), (91_188, "Z", .z)]
    var body: some View {
        let t = store.sea.tally, now = Sea.bin(store.energy)
        VStack(alignment: .leading, spacing: 3) {
            HStack { Title(text: "粒になった割合"); Spacer(); Text(caption(over ?? now, t)).font(.mincho(11)).foregroundStyle(frost.sub) }
            GeometryReader { g in
                Canvas { c, s in
                    let w = s.width / Double(Sea.bins), H = s.height - 12, base = H - 1
                    for y in [0.0, 0.5, 1.0] { c.fill(Path(CGRect(x: 0, y: base - y * (H - 14), width: s.width, height: 0.5)), with: .color(frost.rail)) }
                    for (E, n) in [(1.0, "1 MeV"), (1e3, "1 GeV"), (1e5, "100 GeV")] {
                        let x = (log10(E) - Sea.low) / (Sea.high - Sea.low) * s.width
                        c.fill(Path(CGRect(x: x, y: 12, width: 0.5, height: H - 12)), with: .color(frost.rail))
                        c.draw(Text(n).font(.mincho(9)).foregroundStyle(frost.sub), at: CGPoint(x: x + 2, y: s.height - 5), anchor: .leading)
                    }
                    var hill = Path(), thin = Path()
                    for (b, m) in t {
                        let n = m.values.reduce(0, +), k = n - (m[.light] ?? 0); guard n > 0 else { continue }
                        let p = Double(k) / Double(n), r = CGRect(x: Double(b) * w, y: base - p * (H - 14), width: max(1, w - 0.25), height: max(0.8, p * (H - 14)))
                        // 回数が少ないうちは、まだうすい
                        if n < 12 { thin.addRect(r) } else { hill.addRect(r) }
                    }
                    c.fill(thin, with: .color(frost.snow.opacity(0.26))); c.fill(hill, with: .color(frost.lamp.opacity(0.85)))
                    for p in Self.peaks where store.knows(p.k) { c.draw(Text(p.name).font(.mincho(9.5)).foregroundStyle(frost.main), at: CGPoint(x: (log10(p.E) - Sea.low) / (Sea.high - Sea.low) * s.width + (p.k == .rho ? -4 : p.k == .phi ? 4 : 0), y: 5)) }
                    let x = (log10(store.energy) - Sea.low) / (Sea.high - Sea.low) * s.width
                    c.fill(Path(CGRect(x: x - 0.5, y: 11, width: 1, height: H - 11)), with: .color(frost.main.opacity(0.8)))
                }
                .contentShape(Rectangle())
                .onContinuousHover { p in if case .active(let q) = p { over = min(Sea.bins - 1, max(0, Int(q.x / g.size.width * Double(Sea.bins)))) } else { over = nil } }
                .gesture(DragGesture(minimumDistance: 0).onChanged { e in store.setEnergy(pow(10, Sea.low + (Sea.high - Sea.low) * min(1, max(0, e.location.x / g.size.width)))) })
            }
            .frame(height: 98)
            .accessibilityElement().accessibilityLabel("エネルギーごとの、粒になった割合").accessibilityValue(caption(now, t))
        }
    }
    private func caption(_ b: Int, _ t: [Int: [Way: Int]]) -> String {
        let m = t[b] ?? [:], n = m.values.reduce(0, +)
        return SeaStore.text(Sea.center(b)) + "　" + (n == 0 ? "まだ 0 回" : "\(Int((Double(n - (m[.light] ?? 0)) / Double(n) * 100).rounded()))%（\(n)回）")
    }
}

/// さいごの反応の、エネルギーのゆくえと、このエネルギーで出たもの
struct Reaction: View {
    @Environment(\.frost) private var frost
    let store: SeaStore
    @ObservedObject var pulse: Signal
    @ObservedObject var dial: Signal
    var body: some View {
        let l = store.sea.ledgers.last, a = l.flatMap { store.sea.account($0.id) }, E = l?.E ?? 1
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Title(text: "エネルギーのゆくえ"); Spacer()
                if let l { Text(SeaStore.text(l.E)).font(.mincho(12)) }
            }
            HStack { Text(l?.way.name ?? "しずかな真空").font(.mincho(17)); Spacer(minLength: 4); if let s = l?.story.last, l!.story.count > 1 { Text(s).font(.mincho(11)).foregroundStyle(frost.sub).lineLimit(1).minimumScaleFactor(0.7) } }.frame(height: 21)
            bar("重さ", a?.mass, E, Color(K.proton.info.tint)); bar("動き", a?.motion, E, Color(K.e.info.tint)); bar("光", a?.light, E, Color(K.photon.info.tint)); bar("ひも", a?.string, E, Color(K.gluon.info.tint))
            HStack { Title(text: "\(SeaStore.text(store.energy)) で出たもの"); Spacer() }.padding(.top, 4)
            let m = store.sea.tally[Sea.bin(store.energy)] ?? [:], n = m.values.reduce(0, +), top = m.sorted { ($0.value, $0.key.rawValue) > ($1.value, $1.key.rawValue) }.prefix(4)
            VStack(spacing: 2) {
                ForEach(Array(top), id: \.key) { w, k in FrostBar(label: w.name, value: Double(k) / Double(n), text: "\(k)回", color: Color(w.tint)) }
                if n == 0 { Text("まだ注いでいない。").font(.mincho(11.5)).foregroundStyle(frost.sub).frame(maxWidth: .infinity, alignment: .leading) }
            }.frame(height: 64, alignment: .top)
        }
    }
    private func bar(_ n: String, _ v: Double?, _ E: Double, _ c: Color) -> some View { FrostBar(label: n, value: (v ?? 0) / E, text: v.map { $0 / E < 0.0005 && $0 > 0 ? "わずか" : "\(Int(($0 / E * 100).rounded()))%" } ?? "—", color: c) }
}

/// 案内の道すじ
struct Goal {
    let k: K, name: String, how: String
    static let all: [Goal] = [
        Goal(k: .photon, name: "光", how: "海を長押しして、すぐにはなす。足りないエネルギーは、光になってひろがる。"),
        Goal(k: .e, name: "電子と陽電子", how: "重さ二つぶんの 1.02 MeV をこえるまで注ぐ。光のままのことも多いので、なんどか。"),
        Goal(k: .positronium, name: "ポジトロニウム", how: "1.03 MeV あたり。ぎりぎりで生まれた対は、はなれきれずに、まわりあう。"),
        Goal(k: .mu, name: "ミュー粒子", how: "211 MeV から上。できたてを見ていると、電子に変わる。"),
        Goal(k: .rho, name: "ロー中間子", how: "775 MeV のあたり。ひろい山がある。"),
        Goal(k: .phi, name: "ファイ中間子", how: "1.02 GeV に、細い山。K中間子の対に変わる。"),
        Goal(k: .proton, name: "陽子と反陽子", how: "1.9 から 3 GeV。わたしたちの体の材料も、エネルギーからつくれる。"),
        Goal(k: .jpsi, name: "ジェイプサイ", how: "3.10 GeV をねらう。「くりかえす」を入れておくと、見つけやすい。"),
        Goal(k: .tau, name: "タウ粒子", how: "3.6 GeV から上で、対になって出てくる。"),
        Goal(k: .upsilon, name: "ウプシロン", how: "9.46 GeV。ボトムクォークが見つかった山。"),
        Goal(k: .gluon, name: "グルーオン", how: "30 GeV くらい。粒のふきだしが、三つにわかれたら。"),
        Goal(k: .z, name: "Z粒子", how: "91.2 GeV に、いちばん高い山がそびえている。"),
        Goal(k: .w, name: "W粒子", how: "161 GeV から上で、対になって出てくる。"),
        Goal(k: .higgs, name: "ヒッグス粒子", how: "250 GeV くらい。Z粒子といっしょに、たまに出てくる。"),
        Goal(k: .top, name: "トップクォーク", how: "346 GeV から上。いちばん重い素粒子。"),
    ]
}
struct Guide: View {
    @Environment(\.frost) private var frost
    @ObservedObject var store: SeaStore
    var body: some View {
        let now = Goal.all.firstIndex { !store.knows($0.k) }
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 10) { Title(text: "つぎの目あて"); Text(now.map { Goal.all[$0].name } ?? "すきなだけ、注ぐ").font(.mincho(15)) }
            Text(now.map { Goal.all[$0].how } ?? "のこりは、図鑑で。山のかたちも、くりかえすほどくっきりする。").font(.mincho(11.5)).foregroundStyle(frost.sub).lineSpacing(2.5).frame(height: 34, alignment: .top)
            // 見つけたぶんだけ、窓に灯りがともる
            HStack(spacing: 6.5) {
                ForEach(Array(Goal.all.enumerated()), id: \.offset) { i, g in
                    let on = store.knows(g.k)
                    RoundedRectangle(cornerRadius: 1.5).fill(on ? frost.lamp : frost.darkPane).frame(width: 10, height: 12)
                        .overlay { Path { p in p.move(to: CGPoint(x: 5, y: 0)); p.addLine(to: CGPoint(x: 5, y: 12)); p.move(to: CGPoint(x: 0, y: 6)); p.addLine(to: CGPoint(x: 10, y: 6)) }.stroke((frost.day ? frost.sub : frost.skyTop).opacity(0.7), lineWidth: 1) }
                        .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(i == now ? frost.lamp : frost.sub.opacity(0.7), lineWidth: 1)).shadow(color: on ? frost.lamp.opacity(0.7) : .clear, radius: 4)
                        .help(g.name).accessibilityLabel(g.name + (on ? "、見つけた" : ""))
                }
            }
        }
    }
}
struct Pill: View {
    @Environment(\.frost) private var frost
    let text: String
    var body: some View {
        Text(text).font(.mincho(11.5)).foregroundStyle(frost.main).lineLimit(1).fixedSize().padding(.horizontal, 9).padding(.vertical, 5)
            .background(frost.snow.opacity(0.09), in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(frost.snow.opacity(0.18))).contentShape(Rectangle())
    }
}

struct Experiment: View {
    @Environment(\.frost) private var frost
    let store: SeaStore
    @ObservedObject var dial: Signal
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Title(text: "実験"); Spacer(); Text(SeaStore.reach(store.energy)).font(.mincho(11.5)).foregroundStyle(frost.sub) }
            HStack(spacing: 8) {
                SnowSlider(label: "エネルギー", value: Binding(get: { log10(store.energy) }, set: { store.setEnergy(pow(10, $0)) }), range: Sea.low...Sea.high)
                Text(SeaStore.text(store.energy)).font(.mincho(12)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 66, alignment: .trailing)
            }
            HStack(spacing: 13) {
                Toggle("くりかえす", isOn: Binding(get: { store.again }, set: { store.setAgain($0) })).help("このエネルギーで、注ぎつづける（R）")
                Toggle("さぐる", isOn: Binding(get: { store.sweep }, set: { store.setSweep($0) })).help("エネルギーを少しずつ上げながら、注ぎつづける（S）")
                Toggle("磁場", isOn: Binding(get: { store.sea.magnet }, set: { store.setMagnet($0) })).help("電気をもつ粒が曲がる（M）")
            }.toggleStyle(WindowToggle()).font(.mincho(12)).foregroundStyle(frost.sub).padding(.vertical, 3)
            HStack(spacing: 8) {
                Button { store.shoot() } label: { Pill(text: "注ぐ") }.help("return")
                Button { store.bulk() } label: { Pill(text: store.sweep ? "ぜんたいを 1000 回" : "見ないで 1000 回") }.help("絵にはせず、結果だけをグラフにくわえる。図鑑にはのらない")
                Button { store.forget() } label: { Pill(text: "グラフを消す") }
            }.buttonStyle(.plain).focusable(false)
        }
    }
}
extension Color { init(_ c: SIMD3<Float>) { self.init(red: Double(c.x), green: Double(c.y), blue: Double(c.z)) } }
