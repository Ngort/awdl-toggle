import AppKit

// Monochrome menu-bar template. Draw in points so AppKit can rasterize it
// at the current display scale, including after moving between displays.
enum ControllerIcon: Equatable {
    case outline, filled, warning

    var image: NSImage {
        let icon = NSImage(size: NSSize(width: 22, height: 20), flipped: false) { _ in
            NSColor.black.set()
            for radius in [4.3, 7.2] {
                let wave = NSBezierPath()
                wave.appendArc(withCenter: NSPoint(x: 11, y: 11.4), radius: radius,
                               startAngle: 49, endAngle: 131)
                wave.lineWidth = 1.55
                wave.lineCapStyle = .round
                wave.stroke()
            }

            let body = NSBezierPath()
            body.move(to: NSPoint(x: 6.8, y: 11.8))
            body.line(to: NSPoint(x: 15.2, y: 11.8))
            body.curve(to: NSPoint(x: 19.7, y: 7.9), controlPoint1: NSPoint(x: 17.6, y: 11.8), controlPoint2: NSPoint(x: 19.1, y: 10.4))
            body.line(to: NSPoint(x: 20.5, y: 4.1))
            body.curve(to: NSPoint(x: 16.2, y: 2.0), controlPoint1: NSPoint(x: 21.1, y: 1.3), controlPoint2: NSPoint(x: 18.1, y: 0.1))
            body.line(to: NSPoint(x: 14.0, y: 4.4))
            body.line(to: NSPoint(x: 8.0, y: 4.4))
            body.line(to: NSPoint(x: 5.8, y: 2.0))
            body.curve(to: NSPoint(x: 1.5, y: 4.1), controlPoint1: NSPoint(x: 3.9, y: 0.1), controlPoint2: NSPoint(x: 0.9, y: 1.3))
            body.line(to: NSPoint(x: 2.3, y: 7.9))
            body.curve(to: NSPoint(x: 6.8, y: 11.8), controlPoint1: NSPoint(x: 2.9, y: 10.4), controlPoint2: NSPoint(x: 4.4, y: 11.8))
            body.close()
            body.lineJoinStyle = .round
            body.lineWidth = 1.45
            body.stroke()
            if self != .outline {
                body.fill()
                NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
            }
            if self == .warning {
                NSBezierPath(roundedRect: NSRect(x: 10, y: 7.5, width: 2, height: 4.1), xRadius: 1, yRadius: 1).fill()
                NSBezierPath(ovalIn: NSRect(x: 10, y: 4.5, width: 2, height: 2)).fill()
            } else {
                let pad = NSBezierPath()
                pad.lineWidth = 1.45
                pad.lineCapStyle = .round
                pad.move(to: NSPoint(x: 5, y: 8))
                pad.line(to: NSPoint(x: 8.4, y: 8))
                pad.move(to: NSPoint(x: 6.7, y: 6.3))
                pad.line(to: NSPoint(x: 6.7, y: 9.7))
                pad.stroke()
                for (x,y) in [(13.0,6.1), (15.5,8.1)] {
                    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 2, height: 2)).fill()
                }
            }
            return true
        }
        icon.isTemplate = true
        icon.accessibilityDescription = "AWDL Toggle"
        return icon
    }
}
