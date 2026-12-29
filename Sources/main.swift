import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let model = Model()
    let popover = NSPopover()
    var item: NSStatusItem!
    var lastSymbol: ControllerIcon?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = false
        let panel = Panel(model: model) { [weak self] in
            guard let self else { return }
            popover.close()
            model.addGames()
            show()
        }
        let controller = NSHostingController(rootView: panel)
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
        model.onChange = { [weak self] in self?.updateIcon() }
        model.start()
        if CommandLine.arguments.contains("--register-helper") {
            model.registerHelper(openSettings: false)
        }
        if model.pending || !UserDefaults.standard.bool(forKey: "opened") {
            UserDefaults.standard.set(true, forKey: "opened")
            show()
        }
    }

    func updateIcon() {
        let symbol: ControllerIcon = model.problem != nil || model.state < 0 ? .warning :
            (model.state == 0 ? .filled : .outline)
        if symbol != lastSymbol {
            item.button?.image = symbol.image
            lastSymbol = symbol
        }
        item.button?.toolTip = "AWDL Toggle — " + model.title + " · " + model.detail
    }

    @objc func toggle() {
        if popover.isShown { popover.performClose(nil) } else { show() }
    }

    func show() {
        guard let button = item.button else { return }
        model.login = SMAppService.mainApp.status
        model.refresh()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { model.stop() }
}

if CommandLine.arguments.contains("--helper-status") {
    let service = SMAppService.daemon(plistName: GuardService.name + ".plist")
    print("Helper registration:", service.status.rawValue)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
