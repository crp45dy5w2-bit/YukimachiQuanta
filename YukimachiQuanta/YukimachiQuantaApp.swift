import SwiftUI

@main
struct YukimachiQuantaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var body: some SwiftUI.Scene {
        Window("Yukimachi quanta.", id: "main") {
            SeaScreen().frame(minWidth: 960, minHeight: 760).preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 840)
    }
}
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// 視野の上の文字の色
enum Ink {
    static let deep = Color(red: 0.016, green: 0.026, blue: 0.062)
    static let main = Color(red: 0.90, green: 0.93, blue: 0.99)
    static let sub = Color(red: 0.57, green: 0.64, blue: 0.78)
    static let line = Color(red: 0.55, green: 0.66, blue: 0.92).opacity(0.22)
    static let glow = Color(red: 0.60, green: 0.80, blue: 1.0)
    static let alert = Color(red: 1.0, green: 0.56, blue: 0.40)
}
extension Font {
    static func ink(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w).monospacedDigit() }
}

struct SeaScreen: View {
    @StateObject private var store = SeaStore()
    @AppStorage(Bell.mutedKey) private var muted = false
    @State private var book = false
    @State private var picked: K?
    @State private var asking = false
    /// 海だけを、画面いっぱいに見る
    @State private var theater = false
    @State private var awake = true
    @State private var stirred = Date()
    private var panel: CGFloat { theater ? 0 : 288 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Ink.deep
            SeaStage(store: store, panel: panel, covered: book)
            HStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    if book {
                        Ink.deep.contentShape(Rectangle())
                        BookView(store: store, picked: $picked) { book = false }.padding(.top, 40).padding([.horizontal, .bottom], 22)
                    } else {
                        info.opacity(theater && !awake ? 0 : 1).allowsHitTesting(!theater || awake).animation(.easeInOut(duration: 0.35), value: awake)
                    }
                }
                if !theater { Gauges(store: store, open: show).frame(width: panel).environment(\.frost, Frost(day: store.day)).environment(\.colorScheme, store.day ? .light : .dark) }
            }
            HintTag(hint: store.hint)
            keys
        }
        .ignoresSafeArea()
        .onReceive(NotificationCenter.default.publisher(for: Stage.touched)) { _ in stir() }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { now in
            guard theater, awake, !book, !asking, now.timeIntervalSince(stirred) > 3 else { return }
            awake = false
            NSCursor.setHiddenUntilMouseMoves(true)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in store.view?.window.map(Stage.leave) }
        .alert("はじめからやりなおす？", isPresented: $asking) {
            Button("やりなおす", role: .destructive) { store.startOver(); book = false; picked = nil }
            Button("やめる", role: .cancel) {}
        } message: { Text("見つけた粒の記録と、グラフがすべて消えます。") }
    }

    private func show(_ k: K) { picked = k; book = true }
    private func stir() { stirred = Date(); if !awake { awake = true } }
    private func toggleTheater() {
        stir()
        guard let w = store.view?.window else { return }
        // macOS の全画面からは、先に出てもらう
        if !theater, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil); return }
        theater.toggle()
        if theater { book = false; Stage.enter(w) } else { Stage.leave(w) }
    }

    private var info: some View {
        ZStack {
            VStack {
                if let n = store.toast {
                    Button { if let k = n.key { show(k) } } label: {
                        Text(n.text).font(.ink(n.sort == .found ? 14 : 12, n.sort == .found ? .medium : .regular)).foregroundStyle(n.sort == .found ? Ink.glow : Ink.main)
                            .padding(.horizontal, 15).padding(.vertical, 8).background(Ink.deep.opacity(0.8), in: RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain).focusable(false).transition(.opacity)
                }
                Spacer()
            }
            .padding(.top, 30).animation(.easeInOut(duration: 0.3), value: store.toast?.id)
            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    Legend()
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if let f = store.photo { print(f).transition(.opacity) }
                        controls
                    }.animation(.easeOut(duration: 0.25), value: store.photo)
                }
            }.padding(18)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func print(_ f: SeaStore.Photo) -> some View {
        Button { if let u = f.url { NSWorkspace.shared.activateFileViewerSelecting([u]) } } label: {
            HStack(spacing: 10) {
                if let i = f.image { Image(decorative: i, scale: 1).resizable().scaledToFit().frame(height: 74).border(Ink.main.opacity(0.8), width: 1) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(f.message).font(.ink(12, .medium)).foregroundStyle(Ink.main)
                    if f.url != nil { Text("Finder で見る").font(.ink(11)).foregroundStyle(Ink.glow) }
                }
            }.padding(9).background(Ink.deep.opacity(0.9), in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
        }.buttonStyle(.plain).focusable(false)
    }

    private var controls: some View {
        HStack(spacing: 2) {
            tool("minus.magnifyingglass", "倍率を下げる") { store.view?.zoom(by: 1 / 1.4) }
            tool("plus.magnifyingglass", "倍率を上げる") { store.view?.zoom(by: 1.4) }
            bar
            tool(store.running ? "pause.fill" : "play.fill", store.running ? "止める" : "動かす") { store.running.toggle() }
            Button { store.speed = SeaStore.speeds[(SeaStore.speeds.firstIndex(of: store.speed)! + 1) % 3] } label: { Text(store.speedText).font(.ink(13, .medium)).frame(width: 38, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).help("時間のはやさ")
            bar
            Button { store.labels.toggle() } label: {
                Text("名札").font(.ink(12, .medium)).frame(width: 52, height: 24).foregroundStyle(store.labels ? Ink.deep : Ink.main).background(store.labels ? Ink.main : .clear, in: RoundedRectangle(cornerRadius: 5)).contentShape(Rectangle())
            }.buttonStyle(.plain).focusable(false).help("粒の記号を出す（N）").accessibilityAddTraits(store.labels ? .isSelected : [])
            tool("camera", "いまの視野を撮影する（P）") { store.photograph() }
            bar
            tool("scope", "見る場所をもどす") { store.view?.resetView() }
            tool("square.grid.2x2", "図鑑（B）") { picked = nil; book = true }
            tool(muted ? "speaker.slash" : "speaker.wave.2", muted ? "音を出す" : "音を消す") { muted.toggle() }
            tool("arrow.counterclockwise", "はじめからやりなおす") { asking = true }
            bar
            tool(theater ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", theater ? "計器のある画面にもどる（F）" : "海だけを全画面で見る（F）") { toggleTheater() }
        }
        .foregroundStyle(Ink.main).padding(.horizontal, 8).padding(.vertical, 3)
        .background(Ink.deep.opacity(0.8), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(Ink.line))
    }
    private var bar: some View { Divider().frame(height: 18).padding(.horizontal, 5) }
    private func tool(_ icon: String, _ help: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: icon).font(.system(size: 13)).frame(width: 32, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false).help(help).accessibilityLabel(help)
    }
    private var keys: some View {
        Group {
            // 図鑑で文字を入れているあいだは、じゃましない
            if !book {
                Button("") { store.running.toggle() }.keyboardShortcut(.space, modifiers: [])
                Button("") { store.nextSpeed(1) }.keyboardShortcut(.rightArrow, modifiers: [])
                Button("") { store.nextSpeed(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
                Button("") { toggleTheater() }.keyboardShortcut("f", modifiers: [])
                Button("") { store.labels.toggle() }.keyboardShortcut("n", modifiers: [])
                Button("") { store.photograph() }.keyboardShortcut("p", modifiers: [])
                Button("") { picked = nil; book = true }.keyboardShortcut("b", modifiers: [])
                Button("") { store.shoot() }.keyboardShortcut(.return, modifiers: [])
                Button("") { store.setAgain(!store.again) }.keyboardShortcut("r", modifiers: [])
                Button("") { store.setSweep(!store.sweep) }.keyboardShortcut("s", modifiers: [])
                Button("") { store.setMagnet(!store.sea.magnet) }.keyboardShortcut("m", modifiers: [])
                Button("") { store.setEnergy(store.energy * 1.01) }.keyboardShortcut(.upArrow, modifiers: [])
                Button("") { store.setEnergy(store.energy / 1.01) }.keyboardShortcut(.downArrow, modifiers: [])
            }
            Button("") {
                if book { if picked != nil { picked = nil } else { book = false } }
                else if store.sea.pouring != nil { store.cancel() } else if theater { toggleTheater() } else { store.view?.resetView() }
            }.keyboardShortcut(.escape, modifiers: [])
        }.opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
    }
}

/// 注いでいるところに出る、エネルギーの大きさ
struct HintTag: View {
    @ObservedObject var hint: Hint
    var body: some View {
        if let n = hint.note {
            VStack(spacing: 2) { Text(n.text).font(.ink(19, .medium)).foregroundStyle(Color(red: 1, green: 0.90, blue: 0.68)); Text(n.sub).font(.ink(11.5)).foregroundStyle(Ink.main) }.fixedSize()
                .padding(.horizontal, 13).padding(.vertical, 7).background(Ink.deep.opacity(0.80), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 1, green: 0.9, blue: 0.66).opacity(0.45)))
                .position(x: n.x, y: max(40, n.y)).allowsHitTesting(false)
        }
    }
}
/// 絵の見かた
struct Legend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) { Circle().fill(Ink.main).frame(width: 7, height: 7); Text("粒") ; Circle().stroke(Ink.main, lineWidth: 1.5).frame(width: 8, height: 8).padding(.leading, 6); Text("反対の粒") }
            Text("押す: いまのエネルギーで注ぐ　長押し: ためて注ぐ　ドラッグ: まわる")
        }.font(.ink(10.5)).foregroundStyle(Ink.main.opacity(0.62)).allowsHitTesting(false)
    }
}

/// 窓を画面いっぱいに広げる。macOS の全画面は、設定によって上にメニューバーが残るので使わない
@MainActor enum Stage {
    private static var before: (frame: NSRect, style: NSWindow.StyleMask)?
    /// マウスがさわられた合図。全画面のあいだだけ見はる
    static let touched = Notification.Name("Stage.touched")
    private static var watch: Any?
    static func enter(_ w: NSWindow) {
        guard before == nil, let screen = w.screen else { return }
        before = (w.frame, w.styleMask)
        NSApp.presentationOptions = [.autoHideMenuBar, .autoHideDock]
        w.styleMask = [.borderless, .resizable, .fullSizeContentView]
        w.setFrame(screen.frame, display: true)
        w.makeKeyAndOrderFront(nil)
        w.acceptsMouseMovedEvents = true
        watch = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .leftMouseDragged, .scrollWheel, .magnify]) { e in
            NotificationCenter.default.post(name: touched, object: nil)
            return e
        }
    }
    static func leave(_ w: NSWindow) {
        guard let b = before else { return }
        before = nil
        watch.map(NSEvent.removeMonitor); watch = nil
        w.styleMask = b.style
        w.setFrame(b.frame, display: true)
        NSApp.presentationOptions = []
        w.makeKeyAndOrderFront(nil)
    }
}
