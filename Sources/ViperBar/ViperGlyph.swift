import AppKit
import ViperCore

enum ShellColor: String, CaseIterable, Sendable {
    case black = "Black"
    case white = "White"
}

/// The two-tone outline stays visible on light and dark wallpapers.
/// The badge conveys state by shape as well as color.
enum ViperGlyph: CaseIterable {
    case wireless, wired, charging, full, low, offline, checking

    init(_ reading: Battery) {
        if reading.percent == 100 {
            self = .full
        } else if reading.charging == true {
            self = .charging
        } else if reading.percent <= 20 && reading.charging == false {
            self = .low
        } else {
            self = reading.connection == .wireless ? .wireless : .wired
        }
    }

    func image(shell: ShellColor, grips: Bool, scale: CGFloat = 1) -> NSImage {
        NSImage(size: NSSize(width: 20 * scale, height: 18 * scale), flipped: true) { _ in
            NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
            draw(shell: shell, grips: grips)
            return true
        }
    }

    private var accent: NSColor {
        switch self {
        case .full, .charging: .init(srgbRed: 0.06, green: 0.84, blue: 0.45, alpha: 1)
        case .low: .systemOrange
        case .wireless: .init(srgbRed: 0.13, green: 0.66, blue: 1, alpha: 1)
        case .wired: .systemPurple
        case .offline, .checking: .systemGray
        }
    }

    private func draw(shell: ShellColor, grips: Bool) {
        let body = NSBezierPath()
        body.move(to: NSPoint(x: 7.5, y: 1.65))
        body.curve(
            to: NSPoint(x: 2.6, y: 3.8), controlPoint1: NSPoint(x: 5.7, y: 0.6),
            controlPoint2: NSPoint(x: 2.3, y: 1.8))
        body.curve(
            to: NSPoint(x: 2.1, y: 11.6), controlPoint1: NSPoint(x: 3.1, y: 8),
            controlPoint2: NSPoint(x: 2.1, y: 8.6))
        body.curve(
            to: NSPoint(x: 12.9, y: 11.6), controlPoint1: NSPoint(x: 2.1, y: 18.7),
            controlPoint2: NSPoint(x: 12.9, y: 18.7))
        body.curve(
            to: NSPoint(x: 12.4, y: 3.8), controlPoint1: NSPoint(x: 12.9, y: 8.6),
            controlPoint2: NSPoint(x: 11.9, y: 8))
        body.curve(
            to: NSPoint(x: 7.5, y: 1.65), controlPoint1: NSPoint(x: 12.7, y: 1.8),
            controlPoint2: NSPoint(x: 9.3, y: 0.6))
        body.close()
        let dark = NSColor(white: 0.10, alpha: 1)
        let light = NSColor(white: 0.97, alpha: 1)
        let ink = shell == .black ? light : dark
        ink.setStroke()
        body.lineWidth = 1.65
        body.stroke()
        NSGradient(
            starting: shell == .black ? NSColor(white: 0.26, alpha: 1) : light,
            ending: shell == .black ? dark : NSColor(white: 0.82, alpha: 1)
        )?.draw(in: body, angle: 90)
        if grips {
            for x: CGFloat in [3.25, 9.3] {
                let tape = NSBezierPath(
                    roundedRect: NSRect(x: x, y: 2.55, width: 2.45, height: 5.4),
                    xRadius: 0.85, yRadius: 0.85)
                NSColor(white: 0.07, alpha: 1).setFill()
                tape.fill()
                NSColor(white: 0.55, alpha: 1).setStroke()
                for y: CGFloat in [3.9, 5.25, 6.6] {
                    line([(x + 0.45, y), (x + 2, y - 0.65)], width: 0.45)
                }
            }
        }
        ink.set()
        line([(7.5, 1.7), (7.5, 9.4)], width: 0.65)
        let wheel = NSBezierPath(
            roundedRect: NSRect(x: 6.5, y: 3.3, width: 2, height: 4.2),
            xRadius: 1, yRadius: 1)
        wheel.lineWidth = 0.55
        wheel.stroke()
        accent.setFill()
        wheel.fill()
        accent.set()
        switch self {
        case .charging:
            let bolt = NSBezierPath()
            for (i, p) in [
                (19.3, 5.6), (14.2, 11.7), (16.9, 11.7), (15.5, 17.1),
                (19.6, 10.1), (17.7, 10.1),
            ].enumerated() {
                let point = NSPoint(x: p.0, y: p.1)
                if i == 0 { bolt.move(to: point) } else { bolt.line(to: point) }
            }
            bolt.close()
            NSColor(white: 0.08, alpha: 0.65).setStroke()
            bolt.lineJoinStyle = .round
            bolt.lineWidth = 0.75
            bolt.stroke()
            bolt.fill()
        case .wireless:
            for r in [2.4, 5.0] {
                let wave = NSBezierPath()
                wave.appendArc(
                    withCenter: NSPoint(x: 13.6, y: 5.4), radius: r,
                    startAngle: -44, endAngle: 36)
                wave.lineWidth = 1.25
                wave.lineCapStyle = .round
                wave.stroke()
            }
        case .wired:
            line([(15.5, 4), (15.5, 6), (18.5, 6), (18.5, 4)])
            line([(17, 6), (17, 10)])
        case .full:
            line([(5.3, 12.2), (7, 13.7), (9.9, 10.8)])
        case .low:
            line([(17, 6.2), (17, 11.3)], width: 1.9)
            NSBezierPath(ovalIn: NSRect(x: 15.9, y: 13.1, width: 2.2, height: 2.2)).fill()
        case .offline:
            light.setStroke()
            line([(1.2, 1.3), (14.4, 16.7)], width: 3.0)
            dark.setStroke()
            line([(1.2, 1.3), (14.4, 16.7)])
        case .checking: break
        }
    }

    private func line(_ points: [(CGFloat, CGFloat)], width: CGFloat = 1.4) {
        let path = NSBezierPath()
        for (index, p) in points.enumerated() {
            let point = NSPoint(x: p.0, y: p.1)
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.lineWidth = width
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()
    }
}
