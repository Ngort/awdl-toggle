import AppKit

let folder = URL(fileURLWithPath: "build/AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let factor = Double(size) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let bg = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
        NSGradient(starting: NSColor(srgbRed: 0.06, green: 0.34, blue: 0.51, alpha: 1),
                   ending: NSColor(srgbRed: 0.04, green: 0.09, blue: 0.19, alpha: 1))!.draw(in: bg, angle: -75)
        NSColor(srgbRed: 0.40, green: 1, blue: 0.85, alpha: 1).setStroke()
        for radius in [110.0, 196.0] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: 512, y: 596), radius: radius, startAngle: 49, endAngle: 131)
            arc.lineWidth = 46
            arc.lineCapStyle = .round
            arc.stroke()
        }
        let controller = NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: nil)!
            .withSymbolConfiguration(.init(paletteColors: [.white]))!
        let height = 600 * controller.size.height / controller.size.width
        controller.draw(in: NSRect(x: 212, y: 412 - height/2, width: 600, height: height))
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(filename))
    }
}
