// Draws the app icon (stacked servers with a bolt) and writes an .iconset folder.
// Usage: swift make-icon.swift <output.iconset>
import AppKit

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Rounded-square tile, macOS icon grid: 824/1024 body centered.
    let inset = s * 100 / 1024
    let tile = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
    NSGradient(colors: [NSColor(srgbRed: 0.16, green: 0.18, blue: 0.27, alpha: 1),
                        NSColor(srgbRed: 0.08, green: 0.09, blue: 0.14, alpha: 1)])!
        .draw(in: tilePath, angle: -90)

    // Three server units.
    let unitW = tile.width * 0.56, unitH = tile.height * 0.16, gap = tile.height * 0.055
    let left = tile.minX + tile.width * 0.14
    let top = tile.maxY - tile.height * 0.2
    let colors = [NSColor(srgbRed: 0.33, green: 0.84, blue: 0.55, alpha: 1),
                  NSColor(srgbRed: 0.33, green: 0.84, blue: 0.55, alpha: 1),
                  NSColor(srgbRed: 0.55, green: 0.58, blue: 0.66, alpha: 1)]
    for i in 0..<3 {
        let y = top - CGFloat(i + 1) * unitH - CGFloat(i) * gap
        let r = NSRect(x: left, y: y, width: unitW, height: unitH)
        NSColor(srgbRed: 0.27, green: 0.30, blue: 0.40, alpha: 1).setFill()
        NSBezierPath(roundedRect: r, xRadius: unitH * 0.22, yRadius: unitH * 0.22).fill()
        let d = unitH * 0.3
        colors[i].setFill()
        NSBezierPath(ovalIn: NSRect(x: r.minX + unitH * 0.35, y: r.midY - d / 2, width: d, height: d)).fill()
        NSColor(white: 1, alpha: 0.35).setFill()
        for j in 0..<3 {
            let lx = r.maxX - unitH * 0.4 - CGFloat(j) * unitH * 0.28
            NSBezierPath(roundedRect: NSRect(x: lx - unitH * 0.07, y: r.midY - unitH * 0.22, width: unitH * 0.14, height: unitH * 0.44),
                         xRadius: unitH * 0.07, yRadius: unitH * 0.07).fill()
        }
    }

    // Bolt, bottom right, overlapping the stack.
    let b = tile.width
    let ox = tile.minX + b * 0.56, oy = tile.minY + b * 0.08
    let bolt = NSBezierPath()
    let pts: [(CGFloat, CGFloat)] = [(0.20, 0.62), (0.02, 0.27), (0.15, 0.27), (0.08, 0.0),
                                     (0.32, 0.38), (0.19, 0.38), (0.30, 0.62)]
    for (k, p) in pts.enumerated() {
        let pt = NSPoint(x: ox + p.0 * b, y: oy + p.1 * b)
        k == 0 ? bolt.move(to: pt) : bolt.line(to: pt)
    }
    bolt.close()
    bolt.lineJoinStyle = .round
    bolt.lineWidth = b * 0.035
    NSColor(srgbRed: 0.08, green: 0.09, blue: 0.14, alpha: 1).setStroke()
    bolt.stroke()
    NSColor(srgbRed: 1.0, green: 0.78, blue: 0.2, alpha: 1).setFill()
    bolt.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try! draw(size).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size).png"))
    try! draw(size * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(size)x\(size)@2x.png"))
}
