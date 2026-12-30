// Render vector artwork directly at all sizes for iconutil.
import AppKit

func rgb(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: radius, yRadius: radius)
}

func artwork() {
    let base = rounded(100, 100, 824, 824, 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -17)
    shadow.shadowBlurRadius = 24
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.set()
    rgb(0x102525).setFill()
    base.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(starting: rgb(0x203E44), ending: rgb(0x071318))!.draw(in: base, angle: -72)
    NSColor.white.withAlphaComponent(0.17).setStroke()
    base.lineWidth = 6
    base.stroke()

    let shell = NSBezierPath()
    shell.move(to: NSPoint(x: 512, y: 795))
    shell.curve(
        to: NSPoint(x: 327, y: 690), controlPoint1: NSPoint(x: 430, y: 843),
        controlPoint2: NSPoint(x: 309, y: 803))
    shell.curve(
        to: NSPoint(x: 308, y: 410), controlPoint1: NSPoint(x: 342, y: 562),
        controlPoint2: NSPoint(x: 306, y: 536))
    shell.curve(
        to: NSPoint(x: 716, y: 410), controlPoint1: NSPoint(x: 308, y: 138),
        controlPoint2: NSPoint(x: 716, y: 138))
    shell.curve(
        to: NSPoint(x: 697, y: 690), controlPoint1: NSPoint(x: 718, y: 536),
        controlPoint2: NSPoint(x: 682, y: 562))
    shell.curve(
        to: NSPoint(x: 512, y: 795), controlPoint1: NSPoint(x: 715, y: 803),
        controlPoint2: NSPoint(x: 594, y: 843))
    shell.close()
    NSGradient(starting: rgb(0xF5FFF5), ending: rgb(0x90AEB9))!.draw(in: shell, angle: -72)
    rgb(0x13292E).setFill()
    rounded(503, 548, 18, 252, 9).fill()
    rounded(478, 590, 68, 166, 34).fill()
    rgb(0x47F5B0).setFill()
    rounded(493, 615, 38, 118, 19).fill()

    let bolt = NSBezierPath()
    bolt.move(to: NSPoint(x: 540, y: 536))
    for (x, y) in [(407, 389), (494, 389), (465, 274), (625, 442), (529, 442), (568, 536)] {
        bolt.line(to: NSPoint(x: x, y: y))
    }
    bolt.close()
    rgb(0x10272C).setFill()
    bolt.fill()

    for i in 0..<3 {
        let arc = NSBezierPath()
        arc.appendArc(
            withCenter: NSPoint(x: 510, y: 607), radius: 260 + CGFloat(i) * 49,
            startAngle: 3, endAngle: 33)
        arc.lineWidth = 25
        arc.lineCapStyle = .round
        rgb(0x4FF8B0).setStroke()
        arc.stroke()
    }
}

let output = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
        artwork()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = output.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try bitmap.representation(using: .png, properties: [:])!.write(to: file)
    }
}
