import AppKit

@main
struct IconTests {
    static func main() throws {
        for dark in [false, true] {
            let active = ControllerIcon.status(state: 0, problem: false, gameActive: true, darkBar: dark)
            precondition(active == .game(darkBar: dark) && !active.image.isTemplate)
            precondition(ControllerIcon.status(state: 1, problem: false, gameActive: true, darkBar: dark) == .laptop)
            precondition(ControllerIcon.status(state: 0, problem: false, gameActive: false, darkBar: dark) == .filled)
            precondition(ControllerIcon.status(state: 0, problem: true, gameActive: true, darkBar: dark) == .warning)
            precondition(ControllerIcon.status(state: -1, problem: false, gameActive: false, darkBar: dark) == .warning)
        }
        print("Menu icon states and template settings passed.")
        if CommandLine.arguments.contains("--preview") { try render() }
    }

    static func render() throws {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 732, pixelsHigh: 184,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: 2, y: 2)
        for dark in [false, true] {
            let y: CGFloat = dark ? 0 : 46
            let fg = NSColor(white: dark ? 0.96 : 0.09, alpha: 1)
            NSColor(white: dark ? 0.14 : 0.95, alpha: 1).setFill()
            NSRect(x: 0, y: y, width: 366, height: 46).fill()
            let icons: [ControllerIcon] = [.laptop, .game(darkBar: dark), .filled]
            let labels = ["AWDL on", "Game mode", "Keep off"]
            for (i, icon) in icons.enumerated() {
                let x = CGFloat([14, 124, 255][i])
                let image = icon.image
                let rect = NSRect(x: x, y: y + 13, width: 22, height: 20)
                ctx.beginTransparencyLayer(auxiliaryInfo: nil)
                image.draw(in: rect)
                if image.isTemplate {
                    fg.setFill()
                    rect.fill(using: .sourceAtop)
                }
                ctx.endTransparencyLayer()
                (labels[i] as NSString).draw(at: NSPoint(x: x + 29, y: y + 15), withAttributes: [
                    .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: fg
                ])
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/icons.png"))
    }
}
