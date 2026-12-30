// Draws a band with DEV over the icon of an app, for the copies of ./b dev. Each worktree has a color of its own.
// Usage: swift scripts/app-icon-dev.swift FOLDER.iconset WORKTREE
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
// The same name always has the same color.
let hash = CommandLine.arguments[2].utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
let color = NSColor(hue: CGFloat(hash % 12) / 12, saturation: 0.85, brightness: 0.7, alpha: 1)

/// On a square of 1024, inside the tile that all our icons have.
func draw() {
    NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).addClip()
    color.setFill()
    NSRect(x: 100, y: 100, width: 824, height: 256).fill()
    let text = NSAttributedString(string: "DEV", attributes: [
        .font: NSFont.systemFont(ofSize: 210, weight: .heavy), .foregroundColor: NSColor.white, .kern: 16,
    ])
    let size = text.size()
    text.draw(at: NSPoint(x: 512 - size.width / 2, y: 236 - size.height / 2))
}

for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
    guard let icon = NSBitmapImageRep(data: try Data(contentsOf: file)) else { continue }
    let side = icon.pixelsWide
    // A picture from a file isn't always one that can be drawn into.
    let picture = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
    let shrink = NSAffineTransform()
    shrink.scale(by: CGFloat(side) / 1024)
    shrink.concat()
    icon.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024))
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try picture.representation(using: .png, properties: [:])!.write(to: file)
}
