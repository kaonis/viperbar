import AppKit
import ViperCore

/// Template artwork. A glyph remains recognizable on tinted menu bars and in
/// increased contrast mode. Status marks use shape, never just color.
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

    var image: NSImage {
        let icon = NSImage(size: NSSize(width: 20, height: 18), flipped: true) { _ in
            draw()
            return true
        }
        icon.isTemplate = true
        return icon
    }

    private func draw() {
        NSColor.black.set()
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
        body.lineWidth = 1.4
        body.stroke()
        NSBezierPath(
            roundedRect: NSRect(x: 6.35, y: 3.35, width: 2.3, height: 4.1),
            xRadius: 1.1, yRadius: 1.1
        ).fill()
        line([(7.5, 7), (7.5, 9.7)], width: 1.15)
        switch self {
        case .charging:
            let bolt = NSBezierPath()
            for (i, p) in [
                (19.3, 5.6), (14.2, 11.7), (16.9, 11.7), (15.5, 17.1),
                (20, 10.1), (17.7, 10.1),
            ].enumerated() {
                let point = NSPoint(x: p.0, y: p.1)
                if i == 0 { bolt.move(to: point) } else { bolt.line(to: point) }
            }
            bolt.close()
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
            line([(1.2, 1.3), (14.4, 16.7)], width: 3.2, clear: true)
            line([(1.2, 1.3), (14.4, 16.7)])
        case .checking: break
        }
    }

    private func line(_ points: [(CGFloat, CGFloat)], width: CGFloat = 1.4, clear: Bool = false) {
        let path = NSBezierPath()
        for (index, p) in points.enumerated() {
            let point = NSPoint(x: p.0, y: p.1)
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        NSGraphicsContext.saveGraphicsState()
        if clear { NSGraphicsContext.current?.compositingOperation = .clear }
        path.lineWidth = width
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }
}
