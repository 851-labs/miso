// Draws the icon of the app where you talk to coding agents, in every size: Miso the cat as a speech bubble. It has the
// tile and the colors of the multiplexer's icon, the other way round.
// Usage: swift scripts/icon-build-app.swift FOLDER.iconset
import AppKit

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
}
func round(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}
/// A closed shape through corners, each with the radius it is rounded by.
func shape(_ corners: [(x: CGFloat, y: CGFloat, r: CGFloat)]) -> NSBezierPath {
    let path = NSBezierPath()
    let first = corners[0], last = corners[corners.count - 1]
    path.move(to: NSPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2))
    for (i, corner) in corners.enumerated() {
        let next = corners[(i + 1) % corners.count]
        path.appendArc(from: NSPoint(x: corner.x, y: corner.y), to: NSPoint(x: next.x, y: next.y), radius: corner.r)
    }
    path.close()
    return path
}
/// On a square of 1024. `scale` is what it is drawn at, which a shadow does not follow by itself.
func draw(scale: CGFloat) {
    let tile = round(100, 100, 824, 824, 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 20 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -10 * scale)
    shadow.set()
    color(0xF08A3C).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0xFFC46B), ending: color(0xF08A3C))!.draw(in: tile, angle: -90)
    // The eyes, the chin and the sides are on multiples of 32 or 64, so that they stay sharp at 32 and 16 pixels.
    let cat = shape([
        (224, 320, 136), (368, 320, 8), (368, 200, 28), (520, 320, 24), (800, 320, 136),
        (800, 824, 38), (632, 704, 40), (392, 704, 40), (224, 824, 38),
    ])
    NSGradient(starting: color(0x3B3946), ending: color(0x1A1920))!.draw(in: cat, angle: -90)
    let eyes = NSGradient(starting: color(0xFFE3AE), ending: color(0xFFC46B))!
    eyes.draw(in: round(384, 448, 64, 128, 32), angle: -90)
    eyes.draw(in: round(576, 448, 64, 128, 32), angle: -90)
    let edge = round(101.5, 101.5, 821, 821, 183.5)
    edge.lineWidth = 3
    NSColor.white.withAlphaComponent(0.25).setStroke()
    edge.stroke()
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.removeItem(at: folder)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let side = points * scale
        let picture = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
        let shrink = NSAffineTransform()
        shrink.scale(by: CGFloat(side) / 1024)
        shrink.concat()
        draw(scale: CGFloat(side) / 1024)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try picture.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
