import AppKit

// Draws the app icon at every size macOS needs. Usage: icon <output.iconset>
let out = URL(fileURLWithPath: CommandLine.arguments[1])

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(srgbRed: 0.17, green: 0.18, blue: 0.22, alpha: 1),
               ending: NSColor(srgbRed: 0.30, green: 0.32, blue: 0.38, alpha: 1))!.draw(in: tile, angle: 90)

    let button = NSBezierPath(ovalIn: NSRect(x: 232, y: 232, width: 560, height: 560))
    NSGradient(starting: NSColor(srgbRed: 0.90, green: 0.20, blue: 0.18, alpha: 1),
               ending: NSColor(srgbRed: 1.00, green: 0.42, blue: 0.38, alpha: 1))!.draw(in: button, angle: 90)

    let x = NSBezierPath()
    x.lineWidth = 76
    x.lineCapStyle = .round
    x.move(to: NSPoint(x: 412, y: 412)); x.line(to: NSPoint(x: 612, y: 612))
    x.move(to: NSPoint(x: 412, y: 612)); x.line(to: NSPoint(x: 612, y: 412))
    NSColor.white.setStroke()
    x.stroke()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
