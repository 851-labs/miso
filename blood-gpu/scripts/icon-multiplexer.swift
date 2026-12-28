// Draws the icon of Miso Multiplexer.app in every size, for scripts/bundle.sh: a window of three panes, one of which
// has the keyboard. Usage: swift scripts/icon-multiplexer.swift FOLDER.iconset
import AppKit

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
}
func round(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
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
    color(0x1C1B22).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x3B3946), ending: color(0x1A1920))!.draw(in: tile, angle: -90)
    let quiet = NSGradient(starting: color(0x63606F), ending: color(0x4C4957))!
    let front = NSGradient(starting: color(0xFFC46B), ending: color(0xF08A3C))!
    front.draw(in: round(220, 220, 280, 584, 64), angle: -90)
    quiet.draw(in: round(540, 532, 264, 272, 64), angle: -90)
    quiet.draw(in: round(540, 220, 264, 272, 64), angle: -90)
    // A prompt in the pane with the keyboard.
    let prompt = NSBezierPath()
    prompt.move(to: NSPoint(x: 296, y: 716))
    prompt.line(to: NSPoint(x: 352, y: 660))
    prompt.line(to: NSPoint(x: 296, y: 604))
    prompt.lineWidth = 34
    prompt.lineCapStyle = .round
    prompt.lineJoinStyle = .round
    color(0x4A2508).setStroke()
    prompt.stroke()
    let edge = round(101.5, 101.5, 821, 821, 183.5)
    edge.lineWidth = 3
    NSColor.white.withAlphaComponent(0.12).setStroke()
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
