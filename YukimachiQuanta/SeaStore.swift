import AppKit

/// 「変わったよ」の合図。必要な計器だけが聞く
final class Signal: ObservableObject { func send() { objectWillChange.send() } }
/// 注いでいるところに出す、小さな案内
final class Hint: ObservableObject {
    struct Note: Equatable { var text: String, sub: String, x: Double, y: Double }
    @Published var note: Note?
}

/// 海を動かして、画面へ伝える
@MainActor
final class SeaStore: ObservableObject {
    static let speeds = [0.25, 1, 3]
    let sea = Sea()
    weak var view: SeaView?
    let pulse = Signal(), lens = Signal(), dial = Signal(), hint = Hint()
    @Published var running = true
    @Published var speed = 1.0
    @Published private(set) var toast: News?
    @Published private(set) var discoveries = 0
    @Published var labels = UserDefaults.standard.object(forKey: "labels") as? Bool ?? true { didSet { UserDefaults.standard.set(labels, forKey: "labels") } }
    @Published var day = UserDefaults.standard.bool(forKey: "day") { didSet { UserDefaults.standard.set(day, forKey: "day") } }
    struct Photo: Equatable { let url: URL?, image: CGImage?, message: String }
    @Published private(set) var photo: Photo?
    private var photoUntil = Date.distantPast

    /// 注ぐエネルギー（MeV）
    private(set) var energy = 1.5
    private(set) var again = false
    private(set) var sweep = false

    private var timer: Timer?, last = CACurrentMediaTime(), owed = 0.0, nextBeat = 0.0, nextSave = CACurrentMediaTime() + 60, nextShot = 0.0, newsSeen = 0, toastUntil = Date.distantPast
    /// 確認用（-demo 1 をつけて開く）。記録は読み書きしない
    static let demo: Int? = UserDefaults.standard.object(forKey: "demo").flatMap { Int("\($0)") }
    private struct Record: Codable { var found: [String], tally: [String: [String: Int]], shots: Int, energy: Double, magnet: Bool }
    private static let file: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("YukimachiQuanta")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("sea.json")
    }()

    init() {
        if let d = Self.demo { if d > 0 { for i in 0..<9000 { sea.tallyOnly(pow(10, Sea.low + 6.5 * (Double(i) + 0.5) / 9000)) }; for k in K.allCases.prefix(30) { sea.found.insert(k.rawValue) }; energy = 91_188 } } else { load() }
        if sea.found.isEmpty { sea.tell("海を長押しして、エネルギーを注いでみよう", .note) }
        // 画面に合わせて view が advance を呼ぶ。窓が隠れているあいだは、これがかわりに進める
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { if let self, CACurrentMediaTime() - self.last > 0.15 { self.advance() } } }
        t.tolerance = 0.03
        RunLoop.main.add(t, forMode: .common)
        timer = t
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.save() } }
    }
    private func load() {
        guard let data = try? Data(contentsOf: Self.file) else { return }
        do {
            let r = try JSONDecoder().decode(Record.self, from: data)
            sea.found = Set(r.found); sea.shots = r.shots; sea.magnet = r.magnet; energy = Self.clamp(r.energy)
            for (b, w) in r.tally { if let b = Int(b) { for (k, n) in w { if let k = Way(rawValue: k) { sea.tally[b, default: [:]][k] = n } } } }
        } catch {
            // 読めない記録は、上書きせずによけておく
            NSLog("YukimachiQuanta: load failed: \(error)")
            try? FileManager.default.moveItem(at: Self.file, to: Self.file.deletingLastPathComponent().appendingPathComponent("sea-\(Int(Date().timeIntervalSince1970)).json"))
        }
    }
    func save() {
        guard Self.demo == nil else { return }
        let t = Dictionary(uniqueKeysWithValues: sea.tally.map { (String($0), Dictionary(uniqueKeysWithValues: $1.map { ($0.rawValue, $1) })) })
        do { try JSONEncoder().encode(Record(found: sea.found.sorted(), tally: t, shots: sea.shots, energy: energy, magnet: sea.magnet)).write(to: Self.file, options: .atomic) } catch { NSLog("YukimachiQuanta: save failed: \(error)") }
    }

    // MARK: 時間

    func advance() {
        let now = CACurrentMediaTime(), passed = min(0.1, now - last), tick = 1.0 / 60
        last = now
        if var q = sea.pouring {
            // 押しているあいだ、0.9 秒ごとに 10 倍
            q.E = Self.clamp(q.E * pow(10, passed / 0.9)); sea.pouring = q
            if let v = view { let p = v.camera.screen(q.pos, 0); hint.note = Hint.Note(text: Self.text(q.E), sub: Self.reach(q.E), x: p.x, y: p.y - 92) }
        } else if hint.note != nil { hint.note = nil }
        if running || sea.pouring != nil {
            if again, running, sea.pouring == nil {
                nextShot -= passed * speed
                if nextShot <= 0, sea.bits.count < 130 {
                    nextShot = 0.55
                    shoot(at: Vec.polar(110 * sqrt(.random(in: 0...1)), .random(in: 0...(2 * .pi))))
                    if sweep { let b = log10(energy) + 0.012; energy = b >= Sea.high ? 1.03 : pow(10, b); dial.send() }
                }
            }
            owed += passed / tick * (running ? speed : 1)
            while owed >= 1 {
                sea.step(tick); owed -= 1
                // まにあわないときは、画面のなめらかさを先にする
                if CACurrentMediaTime() - now > 0.010 { owed = min(owed, 0.99); break }
            }
        }
        listen()
        if now > nextBeat {
            nextBeat = now + 0.2
            if photo != nil, Date() > photoUntil { photo = nil }
            if toast != nil, Date() > toastUntil { toast = nil }
            pulse.send()
        }
        if now > nextSave { nextSave = now + 60; save() }
    }
    private func listen() {
        guard let l = sea.news.last, l.id > newsSeen else { return }
        let fresh = sea.news.filter { $0.id > newsSeen }
        newsSeen = l.id
        // いちどにたくさん見つかったら、重いものを知らせる
        let finds = fresh.filter { $0.sort == .found }, top = finds.max { ($0.key?.mass ?? 0) < ($1.key?.mass ?? 0) } ?? l
        if toast?.sort != .found || top.sort == .found || toastUntil.timeIntervalSinceNow < 2 {
            var n = top; if finds.count > 1 { n.text += "（ほか \(finds.count - 1)）" }
            toast = n; toastUntil = Date().addingTimeInterval(top.sort == .found ? 5 : 3.5)
        }
        if !finds.isEmpty { discoveries += 1; Bell.shared.play(.chime, pitch: discoveries) }
    }

    // MARK: 注ぐ

    static func clamp(_ E: Double) -> Double { min(999_999, max(pow(10, Sea.low), E)) }
    func setEnergy(_ E: Double) { energy = Self.clamp(E); dial.send() }
    func setAgain(_ on: Bool) { again = on; nextShot = 0; if on { running = true }; dial.send() }
    func setSweep(_ on: Bool) { sweep = on; if on { again = true; running = true; if energy < 1.03 || energy > 9e5 { energy = 1.03 } }; dial.send() }
    func setMagnet(_ on: Bool) { sea.magnet = on; dial.send() }
    /// いまのエネルギーで、いちど注ぐ
    func shoot(at p: Vec = .zero) {
        let w = sea.pour(energy, at: p)
        Bell.shared.play(w == .light ? .tick : .bond, pitch: min(6, Int(log10(energy) + 0.6)))
        pulse.send()
    }
    func begin(at p: Vec) { sea.pouring = (p, 0.32); Bell.shared.play(.grab) }
    func release() {
        guard let q = sea.pouring else { return }
        sea.pouring = nil; setEnergy(q.E); shoot(at: q.pos)
    }
    func cancel() { sea.pouring = nil }
    /// 絵にしないで、まとめて数える
    func bulk() {
        if sweep { for _ in 0..<1000 { sea.tallyOnly(pow(10, .random(in: 0...Sea.high))) } } else { for _ in 0..<1000 { sea.tallyOnly(energy) } }
        Bell.shared.play(.tick, pitch: 3); pulse.send()
    }
    func forget() { sea.tally = [:]; sea.shots = 0; save(); pulse.send() }
    func startOver() { sea.clear(); sea.found = []; again = false; sweep = false; energy = 1.5; toast = nil; discoveries += 1; forget(); dial.send() }
    func nextSpeed(_ d: Int) { speed = Self.speeds[min(Self.speeds.count - 1, max(0, (Self.speeds.firstIndex(of: speed) ?? 1) + d))] }
    var speedText: String { speed < 1 ? "×¼" : "×\(Int(speed))" }

    /// いまの視野を撮って、ピクチャに保存する
    func photograph() {
        guard let shot = view?.shoot() else { return }
        let l = sea.ledgers.last, name = l.map { $0.way == .light ? "光" : $0.way.name } ?? "真空のゆらぎ", note = l.map { "注いだエネルギー \(Self.text($0.E))" } ?? "何も注いでいない海"
        do { photo = Photo(url: try Darkroom.print(shot, name: name.replacingOccurrences(of: "/", with: "／"), note: note), image: shot, message: "撮影しました") }
        catch { NSLog("YukimachiQuanta: photo failed: \(error)"); photo = Photo(url: nil, image: nil, message: "保存できませんでした") }
        photoUntil = Date().addingTimeInterval(6)
    }

    var kinds: Int { K.allCases.filter { sea.found.contains($0.rawValue) || sea.found.contains($0.rawValue + "-") }.count }
    func knows(_ k: K) -> Bool { sea.found.contains(k.rawValue) || sea.found.contains(k.rawValue + "-") }

    static func text(_ E: Double) -> String {
        func f(_ v: Double) -> String { v >= 100 ? String(format: "%.0f", v) : v >= 10 ? String(format: "%.1f", v) : String(format: "%.2f", v) }
        return E < 0.9995 ? f(E * 1000) + " keV" : E < 999.5 ? f(E) + " MeV" : E < 999_500 ? f(E / 1000) + " GeV" : f(E / 1e6) + " TeV"
    }
    /// そのエネルギーで、とどくところ
    static func reach(_ E: Double) -> String {
        switch E {
        case ..<1.022: "まだ、光にしかなれない"
        case ..<211.3: "電子の対がつくれる"
        case ..<279.2: "ミュー粒子の対がつくれる"
        case ..<987.4: "パイ中間子がつくれる"
        case ..<1876.6: "K中間子の対がつくれる"
        case ..<3553.8: "陽子と反陽子がつくれる"
        case ..<3740: "タウ粒子の対がつくれる"
        case ..<10_560: "チャームの粒の対がつくれる"
        case ..<80_000: "ボトムの粒の対がつくれる"
        case ..<160_754: "Z粒子にとどく"
        case ..<216_438: "W粒子の対がつくれる"
        case ..<345_400: "ヒッグス粒子がつくれる"
        default: "トップクォークの対がつくれる"
        }
    }
}
