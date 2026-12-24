import MetalKit
import SwiftUI

/// 海の視野。長押しで注ぎ、ドラッグでまわりをまわる
final class SeaView: MTKView {
    weak var store: SeaStore?
    var panel: CGFloat = 0, covered = false
    private(set) var camera = Camera()
    private var link: CADisplayLink?, moved: CGFloat = 0, down = 0.0, press: Vec?, held = false

    init() {
        super.init(frame: .zero, device: Lens.shared.device)
        colorPixelFormat = .bgra8Unorm
        isPaused = true; enableSetNeedsDisplay = false; framebufferOnly = true
        setAccessibilityElement(true); setAccessibilityRole(.group); setAccessibilityLabel("場の海")
    }
    required init(coder: NSCoder) { fatalError() }
    /// 図鑑や計器の下になっているところは、さわれない
    override func hitTest(_ p: NSPoint) -> NSView? { covered || convert(p, from: superview).x > bounds.width - panel ? nil : super.hitTest(p) }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    /// 画面の書きかえに、ぴったり合わせて描く
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = displayLink(target: self, selector: #selector(refresh))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
    }
    @objc private func refresh() {
        guard let store, let w = window, w.occlusionState.contains(.visible) else { return }
        // 動かさずに押しつづけたら、注ぎはじめる
        if let p = press, !held, moved < 5, CACurrentMediaTime() - down > 0.22 { held = true; store.begin(at: p) }
        store.advance()
        draw()
    }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); settle() }
    func settle() { camera.size = bounds.size; camera.panel = panel }
    func zoom(by k: Double) { camera.zoom = min(4, max(0.8, camera.zoom * k)); if camera.zoom <= 1 { camera.target = Camera().target }; store?.lens.send() }
    func resetView() { let c = Camera(); camera.yaw = c.yaw; camera.pitch = c.pitch; camera.zoom = c.zoom; camera.target = c.target; store?.lens.send() }

    /// かならず draw() から呼ばれるようにする。ほかから描くと currentDrawable が次の1枚に替わらず、画面が止まって見える
    override func draw(_ dirtyRect: NSRect) {
        guard let store, bounds.width > 1, let drawable = currentDrawable, let buf = Lens.shared.queue.makeCommandBuffer() else { return }
        let u = Lens.Uniforms(camera, clock: store.sea.clock, pixels: drawableSize.width / bounds.width)
        Lens.shared.render(buf, u, store.sea.field, Painter.scene(store.sea, labels: store.labels), to: drawable.texture)
        buf.present(drawable)
        buf.commit()
    }
    /// いまの視野を、計器をのぞいて写真に撮る
    func shoot() -> CGImage? {
        guard let store, bounds.width > panel + 50 else { return nil }
        var c = camera; c.size = CGSize(width: bounds.width - panel, height: bounds.height); c.panel = 0
        let k = max(2, 2400 / c.size.width)
        return Lens.shared.develop(Lens.Uniforms(c, clock: store.sea.clock, pixels: k), store.sea.field, Painter.scene(store.sea, labels: store.labels), width: Int(c.size.width * k), height: Int(c.size.height * k))
    }

    // MARK: さわる

    private func at(_ e: NSEvent) -> CGPoint { let p = convert(e.locationInWindow, from: nil); return CGPoint(x: p.x, y: bounds.height - p.y) }
    override func mouseDown(with e: NSEvent) { window?.makeFirstResponder(self); moved = 0; down = CACurrentMediaTime(); held = false; press = camera.ground(at(e)) }
    override func mouseDragged(with e: NSEvent) { moved += abs(e.deltaX) + abs(e.deltaY); if !held, moved >= 5 { orbit(e) } }
    override func rightMouseDragged(with e: NSEvent) { orbit(e) }
    private func orbit(_ e: NSEvent) { camera.yaw -= e.deltaX * 0.006; camera.pitch = min(1.5, max(0.30, camera.pitch + e.deltaY * 0.005)) }
    override func mouseUp(with e: NSEvent) {
        defer { press = nil; held = false }
        guard let store else { return }
        if held { store.release() } else if moved < 5, let p = press { store.shoot(at: p) }
    }
    override func scrollWheel(with e: NSEvent) { zoom(by: exp(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.006 : 0.06)), toward: at(e)) }
    override func magnify(with e: NSEvent) { zoom(by: 1 + e.magnification, toward: at(e)) }
    /// カーソルの下を、動かさないように近づく
    private func zoom(by k: Double, toward p: CGPoint) {
        let a = camera.ground(p); zoom(by: k)
        if camera.zoom > 1, let a, let b = camera.ground(p) { let t = camera.target + a - b; camera.target = [min(450, max(-450, t.x)), min(330, max(-330, t.y))] }
    }
}

struct SeaStage: NSViewRepresentable {
    let store: SeaStore, panel: CGFloat, covered: Bool
    func makeNSView(context: Context) -> SeaView {
        let v = SeaView()
        v.store = store; v.panel = panel; v.settle()
        store.view = v
        return v
    }
    func updateNSView(_ v: SeaView, context: Context) { v.covered = covered; if v.panel != panel { v.panel = panel; v.settle() } }
}
