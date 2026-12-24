// 波紋のまん中の雪の結晶から、粒と反対の粒が生まれる、アプリアイコン (1024x1024 PNG) を描く。
// 使い方: swift Tools/make_icon.swift <出力先.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
let blue = rgb(0.40, 0.50, 0.66)

// 背景：上は白、下はほんのり青い雪の日の空
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [rgb(1, 1, 1), rgb(0.86, 0.90, 0.96)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: size), end: .zero, options: [])

// 小さな雪の粒
var seed: UInt64 = 7
func rnd() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
}
ctx.setFillColor(rgb(0.62, 0.68, 0.78, 0.35))
for _ in 0..<30 {
    let x = rnd() * size, y = rnd() * size, r = 6 + rnd() * 10
    if hypot(x - size / 2, y - size / 2) < 560 { continue }
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// 場にひろがる波紋。外ほど、うすく細く
let pale = rgb(0.66, 0.74, 0.85), core = CGPoint(x: 512, y: 640), foot = CGPoint(x: 512, y: 372)
ctx.setLineCap(.round); ctx.setLineJoin(.round)
for (w, line, a) in [(400, 15, 0.45), (292, 19, 0.75), (180, 22, 1.0)] as [(CGFloat, CGFloat, CGFloat)] {
    ctx.setStrokeColor(rgb(0.66, 0.74, 0.85, a)); ctx.setLineWidth(line)
    ctx.strokeEllipse(in: CGRect(x: foot.x - w, y: foot.y - w * 0.40, width: w * 2, height: w * 0.80))
}
// 粒と反対の粒の、飛んだあと。左右に、対になって
ctx.setStrokeColor(blue); ctx.setLineWidth(22)
let ends = [CGPoint(x: 206, y: 700), CGPoint(x: 818, y: 700)]
for (k, e) in ends.enumerated() {
    let s: CGFloat = k == 0 ? -1 : 1
    ctx.move(to: CGPoint(x: foot.x + s * 14, y: foot.y)); ctx.addQuadCurve(to: CGPoint(x: e.x - s * 12, y: e.y - 50), control: CGPoint(x: foot.x + s * 262, y: foot.y + 26)); ctx.strokePath()
}
ctx.setShadow(offset: .zero, blur: 46, color: rgb(1, 0.72, 0.30, 0.8)); ctx.setFillColor(rgb(0.98, 0.72, 0.32))
ctx.fillEllipse(in: CGRect(x: ends[1].x - 54, y: ends[1].y - 54, width: 108, height: 108)); ctx.setShadow(offset: .zero, blur: 0, color: nil)
ctx.setFillColor(rgb(0.97, 0.98, 1)); ctx.fillEllipse(in: CGRect(x: ends[0].x - 46, y: ends[0].y - 46, width: 92, height: 92))
ctx.setLineWidth(22); ctx.strokeEllipse(in: CGRect(x: ends[0].x - 44, y: ends[0].y - 44, width: 88, height: 88))

// まん中に、雪の結晶
func point(_ d: CGFloat, _ a: CGFloat) -> CGPoint { CGPoint(x: core.x + cos(a) * d, y: core.y + sin(a) * d) }
let R: CGFloat = 172
ctx.setLineWidth(28)
for i in 0..<6 {
    let a = CGFloat(i) * .pi / 3 + .pi / 2, base = point(R * 0.56, a)
    ctx.move(to: core); ctx.addLine(to: point(R, a))
    for side in [-1.0, 1.0] as [CGFloat] { let b = a + side * .pi / 3; ctx.move(to: base); ctx.addLine(to: CGPoint(x: base.x + cos(b) * R * 0.32, y: base.y + sin(b) * R * 0.32)) }
}
ctx.strokePath()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
