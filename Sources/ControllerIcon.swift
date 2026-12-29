import AppKit

// Draw at the menu bar’s backing scale. Only the active game uses explicit color.
enum ControllerIcon: Equatable {
    case laptop, outline, filled, warning
    case game(darkBar: Bool)

    static func status(state: Int32, problem: Bool, gameActive: Bool, darkBar: Bool) -> Self {
        if problem || state < 0 { return .warning }
        if state != 0 { return .laptop }
        return gameActive ? .game(darkBar: darkBar) : .filled
    }

    private var ink: NSColor? {
        guard case .game(let darkBar) = self else { return nil }
        return darkBar ? NSColor(srgbRed: 0.27, green: 0.94, blue: 0.48, alpha: 1)
                       : NSColor(srgbRed: 0.0, green: 0.53, blue: 0.22, alpha: 1)
    }

    var image: NSImage {
        let icon = NSImage(size: NSSize(width: 22, height: 20), flipped: false) { _ in
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            (self.ink ?? .black).set()
            for radius in [4.3, 7.2] {
                let wave = NSBezierPath()
                wave.appendArc(withCenter: NSPoint(x: 11, y: 11.4), radius: radius,
                               startAngle: 49, endAngle: 131)
                wave.lineWidth = 1.55
                wave.lineCapStyle = .round
                wave.stroke()
            }

            if self == .laptop {
                let display = NSBezierPath(roundedRect: NSRect(x: 3.25, y: 2.35, width: 15.5, height: 9.5),
                                           xRadius: 1.5, yRadius: 1.5)
                display.lineWidth = 1.5
                display.stroke()
                let base = NSBezierPath(roundedRect: NSRect(x: 0.5, y: 0.9, width: 21, height: 1.9),
                                        xRadius: 0.95, yRadius: 0.95)
                base.fill()
                return true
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
        icon.isTemplate = ink == nil
        icon.accessibilityDescription = ink == nil ? "AWDL Toggle" : "AWDL Toggle, game mode active"
        return icon
    }
}
