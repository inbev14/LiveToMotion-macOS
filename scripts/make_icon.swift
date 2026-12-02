import Cocoa

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: swift make_icon.swift <output_png_path>\n", stderr)
    exit(1)
}
let outPath = CommandLine.arguments[1]
let s = 1024

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: s, pixelsHigh: s,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
), let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx
let ctx = nsCtx.cgContext
let rect = CGRect(x: 64, y: 64, width: 896, height: 896)
let bg = CGPath(roundedRect: rect, cornerWidth: 210, cornerHeight: 210, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 32, color: NSColor(white: 0, alpha: 0.35).cgColor)
ctx.addPath(bg)
ctx.setFillColor(NSColor.black.cgColor)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(bg)
ctx.clip()
let colors = [
    NSColor(calibratedRed: 0.12, green: 0.45, blue: 0.95, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.52, green: 0.20, blue: 0.85, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.98, green: 0.56, blue: 0.15, alpha: 1).cgColor
] as CFArray
if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.55, 1.0]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 64, y: 960), end: CGPoint(x: 960, y: 64), options: [])
}
ctx.restoreGState()

let c = CGPoint(x: 512, y: 512)
ctx.setStrokeColor(NSColor(white: 1, alpha: 0.88).cgColor)
ctx.setLineWidth(28)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0, lengths: [18, 38])
ctx.addArc(center: c, radius: 300, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()

ctx.setLineDash(phase: 0, lengths: [])
ctx.setLineWidth(24)
ctx.setStrokeColor(NSColor(white: 1, alpha: 0.96).cgColor)
ctx.addArc(center: c, radius: 225, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()

ctx.setFillColor(NSColor.white.cgColor)
let play = CGMutablePath()
play.move(to: CGPoint(x: 455, y: 622))
play.addLine(to: CGPoint(x: 455, y: 402))
play.addLine(to: CGPoint(x: 635, y: 512))
play.closeSubpath()
ctx.addPath(play)
ctx.fillPath()

NSGraphicsContext.restoreGraphicsState()
do {
    try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: outPath))
} catch {
    fputs("Failed to write PNG: \(error)\n", stderr)
    exit(1)
}
