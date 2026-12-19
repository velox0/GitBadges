// Render both Finder backing scales with the system font and native antialiasing.
import AppKit

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
}

func render(_ scale: Int) throws {
    let size = CGSize(width: 660, height: 420)
    let image = NSBitmapImageRep(bitmapDataPlanes: nil,
        pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    image.size = size
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = NSGraphicsContext(bitmapImageRep: image)!.cgContext
    context.translateBy(x: 0, y: size.height)
    context.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)

    func gradient(_ colors: [Int], from start: CGPoint, to end: CGPoint) {
        NSGradient(colors: colors.map(color))!.draw(from: start, to: end,
            options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
    }
    gradient([0xd9edff, 0xf8fbff, 0xe3f4ff], from: CGPoint(x: 0, y: 0), to: CGPoint(x: 620, y: 310))

    func caption(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, ink: Int) {
        let line = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(ink)
        ])
        line.draw(at: CGPoint(x: (330 - line.size().width / 2).rounded(), y: y))
    }
    caption("Install GitBadges", y: 34, size: 28, weight: .bold, ink: 0x112d56)
    caption("Drag GitBadges to the Applications folder.", y: 74, size: 15, weight: .regular, ink: 0x405c7c)

    // Match the centerline of the app and Applications icons in layout.py.
    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 294, y: 191))
    arrow.line(to: CGPoint(x: 366, y: 191))
    arrow.move(to: CGPoint(x: 340, y: 165))
    arrow.line(to: CGPoint(x: 366, y: 191))
    arrow.line(to: CGPoint(x: 340, y: 217))
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 9
    color(0x48678e).setStroke()
    arrow.stroke()

    // Layered swells echo the website without running behind Finder's labels.
    func wave(_ left: CGFloat, _ a: CGPoint, _ b: CGPoint, _ right: CGFloat, _ palette: [Int]) {
        context.saveGState()
        context.move(to: CGPoint(x: 0, y: left))
        context.addCurve(to: CGPoint(x: 660, y: right), control1: a, control2: b)
        context.addLine(to: CGPoint(x: size.width, y: size.height))
        context.addLine(to: CGPoint(x: 0, y: size.height))
        context.closePath()
        context.clip()
        gradient(palette, from: CGPoint(x: 10, y: 305), to: CGPoint(x: 645, y: 375))
        context.restoreGState()
    }
    wave(261, CGPoint(x: 200, y: 374), CGPoint(x: 416, y: 221), 325, [0x71caff, 0xc6ecff, 0x67eddb])
    wave(296, CGPoint(x: 248, y: 395), CGPoint(x: 471, y: 311), 261, [0x8aebff, 0x489cff, 0x0ed8be])
    wave(278, CGPoint(x: 170, y: 256), CGPoint(x: 323, y: 414), 297, [0x249cff, 0x1955ee, 0x08b2ff])
    wave(319, CGPoint(x: 248, y: 415), CGPoint(x: 449, y: 253), 283, [0x112daa, 0x1b69fa, 0x5cdaff])
    wave(351, CGPoint(x: 272, y: 331), CGPoint(x: 444, y: 415), 306, [0x1b8bfa, 0x233ace, 0x0968ed])

    let name = scale == 1 ? "background.png" : "background@2x.png"
    let file = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name)
    try image.representation(using: .png, properties: [:])!.write(to: file)
}

try render(1)
try render(2)
