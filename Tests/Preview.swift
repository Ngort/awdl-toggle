import SwiftUI
import AppKit
@main struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let model = Model()
        model.registration = .requiresApproval
        let ids = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        model.running = model.library.running(in: ids)
        model.conflict = ids.contains(Game.awdlControlID)
        print("AWDL Control open:", model.conflict, "Remote Play open:", model.running.contains(.remote))
        let view = NSHostingView(rootView: Panel(model: model, choose: {}).background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        for n in 1...3 {
            if n == 2 {
                window.appearance = NSAppearance(named: .darkAqua)
                model.registration = .enabled
                model.connected = true
                model.gameActive = true
                model.conflict = false
                model.running = [.remote]
                model.state = 0
            }
            if n == 3 {
                window.appearance = NSAppearance(named: .aqua)
                model.running = []
                model.detected = Game(id: "demo.game", name: "Demo Game", path: "/Demo.app")
                model.onWiFi = true
                model.state = 0
                precondition(model.holding)
            }
            window.setContentSize(view.fittingSize)
            window.displayIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
            let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: image)
            try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath:"build/preview\(n).png"))
        }
    }
}
