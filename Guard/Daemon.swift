import Foundation
import Darwin

// All interface changes and session lifetimes are serialized on the main queue.
final class GuardServer: NSObject, NSXPCListenerDelegate {
    private var clients = Set<UUID>()
    private var holds = [UUID: TimeInterval]()
    private var idleSince = ProcessInfo.processInfo.systemUptime
    private var timer: DispatchSourceTimer?
    private var signals = [DispatchSourceSignal]()

    func start(listener: NSXPCListener) {
        listener.delegate = self
        #if !TESTING
        listener.setConnectionCodeSigningRequirement(GuardService.requirement(GuardService.app))
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let signalSource = DispatchSource.makeSignalSource(signal: number, queue: .main)
            signalSource.setEventHandler { self.stop() }
            signalSource.resume()
            signals.append(signalSource)
        }
        #endif
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
        listener.resume()
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        #if !TESTING
        var console = stat()
        guard stat("/dev/console", &console) == 0, console.st_uid != 0,
              connection.effectiveUserIdentifier == console.st_uid else { return false }
        connection.setCodeSigningRequirement(GuardService.requirement(GuardService.app))
        #endif
        let id = UUID()
        connection.exportedInterface = NSXPCInterface(with: GuardProtocol.self)
        connection.exportedObject = Client(server: self, id: id)
        DispatchQueue.main.async { self.clients.insert(id) }
        connection.invalidationHandler = { [weak self] in
            DispatchQueue.main.async { self?.remove(id) }
        }
        connection.interruptionHandler = { [weak connection] in connection?.invalidate() }
        connection.resume()
        return true
    }

    func update(_ id: UUID, hold: Bool) -> Int32 {
        guard clients.contains(id) else { return ENOTCONN }
        holds[id] = hold ? ProcessInfo.processInfo.systemUptime + 12 : nil
        return setSuppression(!holds.isEmpty)
    }

    private func remove(_ id: UUID) {
        clients.remove(id)
        holds[id] = nil
        if clients.isEmpty { idleSince = ProcessInfo.processInfo.systemUptime }
        _ = setSuppression(!holds.isEmpty)
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        holds = holds.filter { $0.value > now }
        _ = setSuppression(!holds.isEmpty)
        #if !TESTING
        if clients.isEmpty && now - idleSince > 3 { stop() }
        #endif
    }

    private func stop() -> Never {
        for _ in 0..<5 {
            if setSuppression(false) == 0 { exit(0) }
            usleep(200000)
        }
        exit(1)
    }
}

private final class Client: NSObject, GuardProtocol {
    let server: GuardServer
    let id: UUID
    init(server: GuardServer, id: UUID) {
        self.server = server
        self.id = id
    }
    func setSuppressed(_ hold: Bool, reply: @escaping (Int32) -> Void) {
        DispatchQueue.main.async { reply(self.server.update(self.id, hold: hold)) }
    }
}

#if !TESTING
@main struct Daemon {
    static func main() {
        guard geteuid() == 0 else { exit(1) }
        let server = GuardServer()
        let listener = NSXPCListener(machServiceName: GuardService.name)
        server.start(listener: listener)
        withExtendedLifetime((server, listener)) { dispatchMain() }
    }
}
#endif
