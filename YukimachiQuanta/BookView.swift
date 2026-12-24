import SwiftUI

/// 図鑑。素粒子の表と、クォークでできた粒
struct BookView: View {
    @ObservedObject var store: SeaStore
    @Binding var picked: K?
    let back: () -> Void

    var body: some View {
        if let k = picked { detail(k) } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    Text("図鑑").font(.ink(20, .medium)); Text("\(store.kinds) / \(Info.count)").font(.ink(13)).foregroundStyle(Ink.sub)
                    Spacer()
                    Button(action: back) { Label("海にもどる", systemImage: "xmark").font(.ink(12)).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).help("esc")
                }.foregroundStyle(Ink.main)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        head("素粒子", "これ以上、わけられないもの")
                        HStack(alignment: .top, spacing: 18) {
                            grid([[.up, .charm, .top], [.down, .strange, .bottom]], "クォーク"); grid([[.e, .mu, .tau], [.nue, .numu, .nutau]], "レプトン"); grid([[.photon, .z, .higgs], [.gluon, .w]], "力とヒッグス")
                        }
                        ForEach([Info.Group.meson, .baryon, .atom], id: \.self) { g in
                            head(g.rawValue, "").padding(.top, 8)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92, maximum: 120), spacing: 8)], alignment: .leading, spacing: 8) { ForEach(K.allCases.filter { $0.info.group == g }, id: \.self) { cell($0) } }
                        }
                    }.padding(1)
                }
            }
        }
    }
    private func head(_ a: String, _ b: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 10) { Text(a).font(.ink(13)).foregroundStyle(Ink.main); Text(b).font(.ink(11)).foregroundStyle(Ink.sub) } }
    private func grid(_ rows: [[K]], _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.ink(11)).foregroundStyle(Ink.sub)
            ForEach(rows, id: \.self) { r in HStack(spacing: 8) { ForEach(r, id: \.self) { cell($0) }; if r.count < 3 { Color.clear.frame(maxWidth: .infinity).frame(height: 1) } } }
        }.frame(maxWidth: .infinity)
    }
    private func cell(_ k: K) -> some View {
        let on = store.knows(k), i = k.info
        return Button { picked = k } label: {
            VStack(spacing: 2) {
                Group { if on, let p = Lens.shared.portrait(Q(k), size: 112) { Image(decorative: p, scale: 2).resizable().frame(width: 52, height: 52).mask(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 26)).blendMode(.screen) } else { Text("？").font(.mincho(22)).foregroundStyle(Ink.sub.opacity(0.5)) } }.frame(height: 52)
                Text(i.symbol).font(.mincho(14, bold: true)).foregroundStyle(on ? Color(i.tint) : Ink.sub.opacity(0.6))
                Text(i.name.replacingOccurrences(of: "クォーク", with: "")).font(.ink(9.5)).lineLimit(1).minimumScaleFactor(0.55)
            }
            .foregroundStyle(Ink.main.opacity(on ? 1 : 0.5)).padding(5).frame(maxWidth: .infinity).contentShape(Rectangle()).background(on ? Color(i.tint).opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).stroke(on ? Color(i.tint).opacity(0.4) : Ink.line))
        }.buttonStyle(.plain).focusable(false).accessibilityLabel(i.name + (on ? "" : "、まだ見つけていない"))
    }

    private func detail(_ k: K) -> some View {
        let i = k.info, on = store.knows(k), sides = [Q(k), Q(k, true)]
        return VStack(alignment: .leading, spacing: 18) {
            Button { picked = nil } label: { Label("図鑑にもどる", systemImage: "chevron.left").font(.ink(12)).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).foregroundStyle(Ink.sub)
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 12) {
                    ForEach(i.anti == nil ? [sides[0]] : sides, id: \.self) { q in
                        let seen = store.sea.found.contains(k.rawValue + (q.anti ? "-" : ""))
                        VStack(spacing: 2) {
                            if let p = Lens.shared.portrait(q, size: 400) { Image(decorative: p, scale: 2).resizable().frame(width: 170, height: 170).mask(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 85)).blendMode(.screen).saturation(seen ? 1 : 0).opacity(seen ? 1 : 0.35) }
                            Text(q.name + "　" + q.symbol).font(.ink(11)).foregroundStyle(Ink.sub).padding(.bottom, 8)
                        }.frame(width: 200).overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.line))
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) { Text(i.name).font(.mincho(27)); Text(i.symbol).font(.mincho(21, bold: true)).foregroundStyle(Color(i.tint)) }
                    Text(i.about).font(.ink(13.5)).lineSpacing(5).fixedSize(horizontal: false, vertical: true).padding(.bottom, 4)
                    row("重さ", k.neutrino ? "ほとんどゼロ" : i.mass == 0 ? "ゼロ" : SeaStore.text(i.mass) + (k == .e || k.light || k.quark ? "" : "（電子の \(Int((i.mass / K.e.mass).rounded()).formatted()) 倍）"))
                    row("電気", i.charge == 0 ? "なし" : (i.charge > 0 ? "+" : "−") + (i.charge % 3 == 0 ? "\(abs(i.charge) / 3)" : "\(abs(i.charge))/3"))
                    row("寿命", Self.life(k))
                    row("反対の粒", i.anti ?? "自分自身")
                    if let m = Physics.modes[k] { row("こわれかた", Self.ways(m)) }
                    row("見つけるには", Self.hint(k).text)
                    Button("\(SeaStore.text(Self.hint(k).E)) に合わせる") { store.setEnergy(Self.hint(k).E); back() }.focusable(false).padding(.top, 6)
                    if !on { Text("まだ見つけていない").font(.ink(12)).foregroundStyle(Ink.sub) }
                }.frame(maxWidth: 460, alignment: .leading)
            }
            Spacer(minLength: 0)
        }.foregroundStyle(Ink.main).frame(maxWidth: .infinity, alignment: .leading)
    }
    private func row(_ a: String, _ b: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 10) { Text(a).font(.ink(12)).foregroundStyle(Ink.sub).frame(width: 82, alignment: .leading); Text(b).font(.ink(12.5)).lineSpacing(3).fixedSize(horizontal: false, vertical: true) } }

    static func life(_ k: K) -> String {
        if k.quark, k != .top || k == .gluon { return "ひとりではいられない" }
        if k == .gluon { return "ひとりではいられない" }
        guard let t = k.info.life else { return "こわれない" }
        if t > 1 { return "およそ \(Int(t)) 秒" }
        let e = Int(floor(log10(t))), up: [Character: Character] = ["0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"]
        return String(format: "%.1f", t / pow(10, Double(e))) + " × 10⁻" + String(String(-e).map { up[$0]! }) + " 秒"
    }
    static func ways(_ m: [Mode]) -> String {
        let sum = m.reduce(0) { $0 + $1.w }
        var list: [(String, Double)] = []
        for x in m {
            let s = x.out.map { o in switch o { case .bit(let q): q.symbol; case .string(_, _, true): "粒のふきだし"; case .string(let a, let b, false): Q(a).symbol + " " + Q(b, true).symbol } }.joined(separator: " ")
            if let i = list.firstIndex(where: { $0.0 == s }) { list[i].1 += x.w } else { list.append((s, x.w)) }
        }
        return list.sorted { $0.1 > $1.1 }.prefix(5).map { "\($0.0)（\(Int(max(1, ($0.1 / sum * 100).rounded())))%）" }.joined(separator: "　")
    }
    static func hint(_ k: K) -> (E: Double, text: String) {
        switch k {
        case .photon: (0.8, "どのエネルギーでも")
        case .e: (1.6, "1.02 MeV から上で、対になって")
        case .positronium: (1.03, "1.022 MeV を、ほんの少しこえたところ")
        case .mu, .nue, .numu: (230, "211 MeV から上。ニュートリノは、ミュー粒子がこわれるときに出る")
        case .pion: (775, "280 MeV から上")
        case .rho: (775, "775 MeV の、ひろい山"); case .omega, .pion0: (782.7, "783 MeV の、ρ とかさなる山")
        case .phi, .kaon, .kShort, .kLong: (1019.5, "1.02 GeV の細い山")
        case .proton, .neutron: (2100, "1.88 GeV から上で、対になって")
        case .up, .down, .strange: (6000, "2 GeV から上。ひもが切れるまでの、ほんのあいだ")
        case .lambda: (30_000, "10 GeV から上の、粒のふきだしの中")
        case .jpsi: (3096.9, "3.097 GeV の細い山"); case .psi2: (3686.1, "3.686 GeV の細い山")
        case .tau, .nutau: (5000, "3.55 GeV から上で、対になって")
        case .charm, .d0, .dplus: (5000, "3.74 GeV から上")
        case .upsilon: (9460.4, "9.46 GeV の細い山")
        case .bottom, .b0, .bplus: (91_188, "10.6 GeV から上。Z からも、よく出る")
        case .gluon: (32_000, "12 GeV から上。三つにわかれた、ふきだし")
        case .z: (91_188, "91.2 GeV の高い山"); case .w: (200_000, "161 GeV から上で、対になって")
        case .higgs: (250_000, "217 GeV から上で、Z といっしょに"); case .top: (400_000, "346 GeV から上で、対になって")
        }
    }
}
