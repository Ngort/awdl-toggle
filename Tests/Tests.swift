import Foundation
import Darwin

@main struct Tests {
    static func main() throws {
        try testDetection()
        let suite = "local.nicolas.awdltest." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var library = Library(defaults: defaults)
        precondition(library.games == [.remote])
        let sony = URL(fileURLWithPath: Game.remote.path)
        if FileManager.default.fileExists(atPath: sony.path) {
            let installed = Game(url: sony)
            precondition(installed == Game.remote)
            print("Matched installed Sony PS Remote Play by bundle ID.")
        }
        let second = Game(id: "test.player", name: "Another Player", path: "/Another Player.app")
        library.add(second)
        library.add(second)
        precondition(Library(defaults: defaults).games == [.remote, second])
        let sets: [Set<String>] = [[], ["unrelated"], [Game.remote.id], [Game.remote.id, second.id], [second.id], []]
        let decisions = sets.map { Mode.automatic.shouldHold(running: !library.running(in: $0).isEmpty) }
        precondition(decisions == [false, false, true, true, true, false])
        precondition(!Mode.disabled.shouldHold(running: true) && Mode.off.shouldHold(running: false))
        precondition(!Mode.automatic.shouldHold(running: true, conflict: true))
        precondition(!Mode.off.shouldHold(running: false, conflict: true))
        library.remove(second.id)
        library.remove(Game.remote.id)
        precondition(Library(defaults: defaults).games.isEmpty)
        print("Registration, deduplication, persistence, multi-game and override policies passed.")
        if CommandLine.arguments.contains("--session") {
            try testSession()
        }
    }

    static func testDetection() throws {
        let fixture = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathComponent("Demo.app")
        let contents = fixture.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: fixture.deletingLastPathComponent()) }
        let url = contents.appendingPathComponent("Info.plist")
        precondition(Game.detected(at: fixture, name: nil) == nil)
        for (metadata, expected): ([String: Any], Bool) in [
            (["LSApplicationCategoryType": "public.app-category.games"], true),
            (["LSSupportsGameMode": true], true),
            (["LSSupportsGameMode": "YES"], true),
            (["LSApplicationCategoryType": "public.app-category.entertainment", "LSSupportsGameMode": false], false),
            ([:], false)
        ] {
            let data = try PropertyListSerialization.data(fromPropertyList: metadata, format: .binary, options: 0)
            try data.write(to: url)
            let detected = Game.detected(at: fixture, name: nil)
            precondition(detected?.name == (expected ? "Demo" : nil))
        }
        let automatic = Mode.automatic
        let transitions = [(true, true, false), (false, true, false), (true, false, false),
                           (false, false, true), (true, true, true), (true, true, false), (false, true, false)]
        let holds = transitions.map { focused, wifi, registered in
            automatic.shouldHold(running: registered, detectedOnWiFi: focused && wifi)
        }
        precondition(holds == [true, false, false, true, true, true, false])
        precondition(!automatic.shouldHold(running: false, detectedOnWiFi: true, conflict: true))
        precondition(!Mode.disabled.shouldHold(running: false, detectedOnWiFi: true))
        print("Game category, Game Mode flag, app focus, Wi-Fi and manual overrides passed.")
    }

    static func testSession() throws {
        let listener = NSXPCListener.anonymous()
        #if COMMUNITY_RELEASE && TESTING
        let requirement = GuardService.requirement(GuardService.app + ".ConnectionTest")
        listener.setConnectionCodeSigningRequirement(requirement)
        #endif
        let server = GuardServer()
        server.start(listener: listener)
        defer { listener.invalidate() }
        func waitUntil(_ condition: () -> Bool) {
            let deadline = Date().addingTimeInterval(3)
            while !condition() && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            precondition(condition(), "XPC timed out")
        }
        for _ in 0..<2 {
            let channel = NSXPCConnection(listenerEndpoint: listener.endpoint)
            #if COMMUNITY_RELEASE && TESTING
            channel.setCodeSigningRequirement(requirement)
            #endif
            channel.remoteObjectInterface = NSXPCInterface(with: GuardProtocol.self)
            channel.resume()
            let helper = channel.remoteObjectProxy as! GuardProtocol
            for hold in [false, true, true, false, true] {
                var result: Int32?
                helper.setSuppressed(hold) { code in
                    DispatchQueue.main.async { result = code }
                }
                waitUntil { result != nil }
                precondition(result == 0 && simulatedUp() == !hold)
            }
            channel.invalidate()
            waitUntil { simulatedUp() }
        }
        print("XPC hold, release, restore on disconnect and reconnect passed.")
    }
}
