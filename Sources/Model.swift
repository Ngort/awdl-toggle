import AppKit
import Network
import ServiceManagement
import SwiftUI

@MainActor
final class Model: NSObject, ObservableObject {
    @Published var library = Library()
    @Published var detected: Game?
    @Published var onWiFi = false
    private let network = NWPathMonitor()
    private var frontmost: NSRunningApplication?
    @Published var running: [Game] = []
    @Published var mode: Mode = UserDefaults.standard.bool(forKey: "disabled") ? .disabled : .automatic {
        didSet {
            UserDefaults.standard.set(mode == .disabled, forKey: "disabled")
            if mode != .disabled { session.retry() }
            refresh()
        }
    }
    @Published var state = awdlState()
    @Published var conflict = false
    @Published var registration: SMAppService.Status = .notRegistered
    @Published var connected = false
    @Published var gameActive = false
    private var nextCheck: TimeInterval = 0
    var pending: Bool { registration != .enabled }
    @Published var problem: String?
    @Published var login = SMAppService.mainApp.status
    @Published var message: String?
    var onChange: (() -> Void)?
    private let session = Session()
    private var activity: NSObjectProtocol?
    private var timer: Timer?
    private var previous = false

    var holding: Bool {
        mode.shouldHold(running: !running.isEmpty, detectedOnWiFi: detected != nil && onWiFi, conflict: conflict)
    }
    var title: String { state < 0 ? "AWDL unavailable" : (state == 0 ? "AWDL is off" : "AWDL is on") }
    var detail: String {
        if conflict && mode != .disabled { return "Standing by while AWDL Control is open" }
        if registration == .requiresApproval { return "Allow the helper in System Settings" }
        if pending { return "One-time setup required" }
        if problem != nil { return "Helper needs attention" }
        if !connected { return "Connecting to helper…" }
        if state < 0 { return "No awdl0 interface found" }
        if mode == .disabled { return "Automatic control is disabled" }
        if holding && problem == nil {
            if state == 1 { return "Turning AWDL off…" }
            if mode == .off { return "Keeping AWDL off until you switch modes" }
            if running.isEmpty, let detected { return "Detected " + detected.name }
            return running.map(\.name).joined(separator: ", ") + " running"
        }
        if let detected, !onWiFi { return detected.name + " detected · Wi-Fi inactive" }
        return "Waiting for a game to open"
    }

    func start() {
        network.pathUpdateHandler = { [weak self] path in
            let wifi = path.usesInterfaceType(.wifi)
            Task { @MainActor [weak self] in
                guard let self, self.onWiFi != wifi else { return }
                self.onWiFi = wifi
                self.refresh()
            }
        }
        network.start(queue: .main)
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didActivateApplicationNotification, NSWorkspace.didWakeNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        let timer = Timer(timeInterval: 1, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
        refresh()
    }

    func stop() {
        network.cancel()
        timer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        session.shutdown()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
    }

    @objc func refresh() {
        let workspace = NSWorkspace.shared
        let active = workspace.frontmostApplication
        // Read metadata only on a change of focus. Inspecting the menu should
        // not itself end an active game session.
        if active != frontmost && active?.processIdentifier != getpid() {
            frontmost = active
            let game = active?.bundleURL.flatMap { Game.detected(at: $0, name: active?.localizedName) }
            if detected != game { detected = game }
        } else if frontmost?.isTerminated == true {
            frontmost = nil
            detected = nil
        }
        let ids = Set(workspace.runningApplications.filter { !$0.isTerminated }.compactMap(\.bundleIdentifier))
        let blocked = ids.contains(Game.awdlControlID)
        if conflict != blocked { conflict = blocked }
        let matches = library.running(in: ids)
        if matches != running { running = matches }
        let actual = awdlState()
        if actual != state { state = actual }
        let now = ProcessInfo.processInfo.systemUptime
        if now >= nextCheck {
            let status = session.service.status
            if status != registration {
                session.retry()
                registration = status
            }
            nextCheck = now + (pending ? 2 : 10)
        }
        let hold = !pending && holding && state >= 0
        if hold != previous {
            if hold {
                if !running.isEmpty { session.retry() }
                activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                                 reason: "Keep AWDL off while gaming")
            } else if let activity {
                ProcessInfo.processInfo.endActivity(activity)
                self.activity = nil
            }
            previous = hold
        }
        if !pending { session.update(hold: hold) }
        if connected != session.connected { connected = session.connected }
        let activeGame = mode == .automatic && hold && state == 0 && session.confirmedHold
        if gameActive != activeGame { gameActive = activeGame }
        if problem != session.failure { problem = session.failure }
        onChange?()
    }

    func registerHelper(openSettings: Bool = true) {
        message = nil
        if session.service.status != .requiresApproval && session.service.status != .enabled {
            do { try session.service.register() }
            catch {
                if session.service.status != .requiresApproval && session.service.status != .enabled {
                    message = "Helper registration failed. " + error.localizedDescription
                }
            }
        }
        nextCheck = 0
        refresh()
        if openSettings && registration == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    func unregisterHelper() {
        session.shutdown()
        do { try session.service.unregister() }
        catch { message = error.localizedDescription }
        nextCheck = 0
        refresh()
    }

    func retry() {
        session.retry()
        refresh()
    }

    func addGames() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        panel.message = "Choose apps that should turn AWDL off while they’re open."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        message = nil
        for url in panel.urls {
            if let game = Game(url: url) { library.add(game) }
            else { message = "Couldn’t register \(url.lastPathComponent). Choose another app." }
        }
        refresh()
    }

    func remove(_ game: Game) {
        library.remove(game.id)
        refresh()
    }

    func loginChanged(_ enable: Bool) {
        do {
            if enable { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { message = error.localizedDescription }
        login = SMAppService.mainApp.status
        if login == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}
