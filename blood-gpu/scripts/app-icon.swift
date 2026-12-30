// Draws the icon of an app in every size, for scripts/bundle.sh: a tile with light from above and a picture on it.
// Usage: swift scripts/app-icon.swift blocks|code|text FOLDER.iconset
import AppKit

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
}
func gradient(_ top: Int, _ bottom: Int) -> NSGradient { NSGradient(starting: color(top), ending: color(bottom))! }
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

/// An icon, on a square of 1024. `edgeAlpha` is how much of the white line around the tile shows.
struct Icon {
    let top: Int, bottom: Int, shadow: Int
    let edgeAlpha: CGFloat
    let drawPicture: () -> Void

    /// `scale` is what it is drawn at, which a shadow does not follow by itself.
    func draw(scale: CGFloat) {
        let tile = round(100, 100, 824, 824, 185)
        NSGraphicsContext.saveGraphicsState()
        let cast = NSShadow()
        cast.shadowColor = NSColor.black.withAlphaComponent(0.3)
        cast.shadowBlurRadius = 20 * scale
        cast.shadowOffset = NSSize(width: 0, height: -10 * scale)
        cast.set()
        color(shadow).setFill()
        tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        gradient(top, bottom).draw(in: tile, angle: -90)
        drawPicture()
        let edge = round(101.5, 101.5, 821, 821, 183.5)
        edge.lineWidth = 3
        NSColor.white.withAlphaComponent(edgeAlpha).setStroke()
        edge.stroke()
    }
}

let dark = gradient(0x3B3946, 0x1A1920)
let orange = gradient(0xFFC46B, 0xF08A3C)
let icons = [
    // A window of three panes, one of which has the keyboard, with a prompt.
    "blocks": Icon(top: 0x3B3946, bottom: 0x1A1920, shadow: 0x1C1B22, edgeAlpha: 0.12) {
        let quiet = gradient(0x63606F, 0x4C4957)
        orange.draw(in: round(220, 220, 280, 584, 64), angle: -90)
        quiet.draw(in: round(540, 532, 264, 272, 64), angle: -90)
        quiet.draw(in: round(540, 220, 264, 272, 64), angle: -90)
        let prompt = NSBezierPath()
        prompt.move(to: NSPoint(x: 296, y: 716))
        prompt.line(to: NSPoint(x: 352, y: 660))
        prompt.line(to: NSPoint(x: 296, y: 604))
        prompt.lineWidth = 34
        prompt.lineCapStyle = .round
        prompt.lineJoinStyle = .round
        color(0x4A2508).setStroke()
        prompt.stroke()
    },
    // Miso the cat as a speech bubble, in the colors of Miso Blocks the other way round. The eyes, the chin and the
    // sides are on multiples of 32 or 64, so that they stay sharp at 32 and 16 pixels.
    "code": Icon(top: 0xFFC46B, bottom: 0xF08A3C, shadow: 0xF08A3C, edgeAlpha: 0.25) {
        let cat = shape([
            (224, 320, 136), (368, 320, 8), (368, 200, 28), (520, 320, 24), (800, 320, 136),
            (800, 824, 38), (632, 704, 40), (392, 704, 40), (224, 824, 38),
        ])
        dark.draw(in: cat, angle: -90)
        let eyes = gradient(0xFFE3AE, 0xFFC46B)
        eyes.draw(in: round(384, 448, 64, 128, 32), angle: -90)
        eyes.draw(in: round(576, 448, 64, 128, 32), angle: -90)
    },
    // Miso the cat as a page with two lines of text, on paper. The multiples are the same.
    "text": Icon(top: 0xFFF8EA, bottom: 0xFFE2B0, shadow: 0xFFE2B0, edgeAlpha: 0.25) {
        let cat = shape([
            (256, 192, 72), (768, 192, 72), (768, 832, 38), (632, 712, 40), (392, 712, 40), (256, 832, 38),
        ])
        dark.draw(in: cat, angle: -90)
        orange.draw(in: round(384, 512, 64, 128, 32), angle: -90)
        orange.draw(in: round(576, 512, 64, 128, 32), angle: -90)
        // Two lines of text under the eyes. The second one is still being written.
        color(0xFFF1D8).setFill()
        round(352, 384, 320, 40, 20).fill()
        round(352, 288, 160, 40, 20).fill()
        color(0xF08A3C).setFill()
        round(544, 264, 32, 88, 16).fill()
    },
]

guard CommandLine.arguments.count == 3, let icon = icons[CommandLine.arguments[1]] else {
    fatalError("Usage: swift scripts/app-icon.swift blocks|code|text FOLDER.iconset")
}
let folder = URL(fileURLWithPath: CommandLine.arguments[2])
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
        icon.draw(scale: CGFloat(side) / 1024)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try picture.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
