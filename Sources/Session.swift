import Foundation
import ServiceManagement

@MainActor
final class Session {
    let service = SMAppService.daemon(plistName: GuardService.name + ".plist")
    private var channel: NSXPCConnection?
    private var lastRequest: Bool?
    private var generation = 0
    private var sequence = 0
    private var awaitingSince: TimeInterval?
    private(set) var failure: String?
    private(set) var connected = false
    private(set) var confirmedHold = false

    func shutdown() {
        generation += 1
        channel?.invalidate()
        channel = nil
        lastRequest = nil
        connected = false
        confirmedHold = false
        awaitingSince = nil
    }

    func retry() {
        shutdown()
        failure = nil
    }

    private func failed(_ current: Int, _ message: String) {
        guard generation == current else { return }
        shutdown()
        failure = message
    }

    // launchd starts the helper on demand. Each active hold is also a heartbeat.
    func update(hold: Bool) {
        guard failure == nil else { return }
        let current = generation
        let now = ProcessInfo.processInfo.systemUptime
        if let start = awaitingSince, now - start > 8 {
            failed(current, "The helper didn’t respond. Check Login Items & Extensions.")
            return
        }
        if channel == nil {
            let connection = NSXPCConnection(machServiceName: GuardService.name, options: .privileged)
            connection.setCodeSigningRequirement(GuardService.requirement(GuardService.name))
            connection.remoteObjectInterface = NSXPCInterface(with: GuardProtocol.self)
            connection.invalidationHandler = { [weak self] in
                Task { @MainActor in self?.failed(current, "Couldn’t connect to the AWDL helper.") }
            }
            connection.interruptionHandler = { [weak self] in
                Task { @MainActor in
                    guard let self, self.generation == current else { return }
                    self.shutdown()
                }
            }
            connection.resume()
            channel = connection
        }
        if hold == lastRequest && (!hold || awaitingSince != nil) { return }
        if lastRequest != hold { confirmedHold = false }
        lastRequest = hold
        awaitingSince = now
        sequence += 1
        let request = sequence
        let proxy = channel?.remoteObjectProxyWithErrorHandler { [weak self] _ in
            Task { @MainActor in self?.failed(current, "The AWDL helper is unavailable.") }
        } as? GuardProtocol
        proxy?.setSuppressed(hold) { [weak self] result in
            Task { @MainActor in
                guard let self, self.generation == current, self.sequence == request else { return }
                self.awaitingSince = nil
                if result == 0 {
                    self.connected = true
                    self.confirmedHold = hold
                } else {
                    self.failed(current, "Couldn’t update awdl0 (error \(result)).")
                }
            }
        }
    }
}
