import AppKit

// Render at build time with macOS drawing APIs. No downloaded images or fonts.
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let icons = root.appendingPathComponent("ChromeTopGuard.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func render(_ url: URL, size: NSSize, scale: CGFloat, pointSize: NSSize? = nil, draw: () -> Void) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
        pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.cgContext.scaleBy(x: scale, y: scale)
    graphics.cgContext.setShouldAntialias(true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    bitmap.size = pointSize ?? size
    try bitmap.representation(using: .png, properties: [:])!.write(to: url, options: .atomic)
}

func stroke(_ points: [(CGFloat, CGFloat)], _ width: CGFloat, _ tint: NSColor) {
    let path = NSBezierPath()
    for (i, p) in points.enumerated() {
        let point = NSPoint(x: p.0, y: p.1)
        if i == 0 { path.move(to: point) } else { path.line(to: point) }
    }
    path.lineJoinStyle = .round
    path.lineCapStyle = .round
    path.lineWidth = width
    tint.setStroke()
    path.stroke()
}

func drawIcon() {
    let shape = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                             xRadius: 190, yRadius: 190)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -18)
    shadow.shadowBlurRadius = 28
    shadow.shadowColor = color(0x0D244F, 0.27)
    shadow.set()
    color(0x2342B9).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0x152884), color(0x2658DD), color(0x329AFD)])!
        .draw(in: shape, angle: 65)
    shape.lineWidth = 7
    color(0xFFFFFF, 0.25).setStroke()
    shape.stroke()
    stroke([(285, 735), (739, 735)], 73, color(0x75FFDF))
    stroke([(512, 283), (512, 569)], 82, .white)
    stroke([(338, 423), (512, 597), (686, 423)], 82, .white)
}

func label(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, ink: Int) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(ink)
    ]
    let line = NSAttributedString(string: text, attributes: attrs)
    let bounds = line.size()
    line.draw(at: NSPoint(x: ((640 - bounds.width) / 2).rounded(), y: y - bounds.height / 2))
}

func drawInstaller() {
    let rect = NSRect(x: 0, y: 0, width: 640, height: 380)
    NSGradient(starting: color(0xE5EFFE), ending: color(0xFAFCFF))!.draw(in: rect, angle: 90)
    label("ChromeTopGuard", y: 334, size: 28, weight: .bold, ink: 0x132E57)
    label("将左侧应用拖到右侧「应用程序」文件夹", y: 296, size: 16, weight: .medium, ink: 0x354F71)
    label("Drag the app to the Applications folder", y: 273, size: 13, weight: .regular, ink: 0x476487)
    stroke([(280, 191), (359, 191)], 6, color(0x2666D5))
    stroke([(342, 208), (359, 191), (342, 174)], 6, color(0x2666D5))
    stroke([(64, 85), (576, 85)], 1, color(0xBFD1EB))
    label("从「应用程序」打开，按提示授予辅助功能权限", y: 56, size: 14, weight: .medium, ink: 0x233F66)
    label("Open from Applications and allow Accessibility access when prompted.",
          y: 33, size: 12, weight: .regular, ink: 0x476487)
}

for pointSize in [16, 32, 128, 256, 512] {
    for multiplier in [1, 2] {
        let suffix = multiplier == 1 ? "" : "@2x"
        let url = icons.appendingPathComponent("icon_\(pointSize)x\(pointSize)\(suffix).png")
        let edge = CGFloat(pointSize * multiplier)
        let side = CGFloat(pointSize)
        try render(url, size: NSSize(width: 1024, height: 1024), scale: edge / 1024,
                   pointSize: NSSize(width: side, height: side), draw: drawIcon)
    }
}

for multiplier in [1, 2] {
    let suffix = multiplier == 1 ? "" : "@2x"
    try render(root.appendingPathComponent("Install\(suffix).png"),
               size: NSSize(width: 640, height: 380), scale: CGFloat(multiplier), draw: drawInstaller)
}
