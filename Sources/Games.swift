import Foundation

enum Mode: String, CaseIterable {
    case automatic = "Automatic"
    case off = "Keep off"
    case disabled = "Disabled"

    func shouldHold(running: Bool, detectedOnWiFi: Bool = false, conflict: Bool = false) -> Bool {
        !conflict && (self == .off || (self == .automatic && (running || detectedOnWiFi)))
    }
}

struct Game: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let path: String

    static let awdlControlID = "com.jh.AWDLControl"
    static let remote = Game(id: "com.playstation.RemotePlay", name: "PS Remote Play",
                             path: "/Applications/RemotePlay.app")

    init(id: String, name: String, path: String) {
        self.id = id
        self.name = name
        self.path = path
    }

    static func isGame(_ info: [String: Any]) -> Bool {
        if info["LSApplicationCategoryType"] as? String == "public.app-category.games" { return true }
        let support = info["LSSupportsGameMode"]
        return (support as? NSNumber)?.boolValue ?? (support as? NSString)?.boolValue ?? false
    }

    static func detected(at url: URL, name: String?) -> Game? {
        let plist = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              isGame(info) else { return nil }
        return Game(id: info["CFBundleIdentifier"] as? String ?? url.path,
                    name: name ?? url.deletingPathExtension().lastPathComponent, path: url.path)
    }

    init?(url: URL) {
        guard url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url),
              let id = bundle.bundleIdentifier, !id.isEmpty, bundle.executableURL != nil,
              id != Bundle.main.bundleIdentifier else { return nil }
        self.id = id
        path = url.path
        name = id == Self.remote.id ? Self.remote.name :
            (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ??
             url.deletingPathExtension().lastPathComponent)
    }
}

struct Library {
    private let defaults: UserDefaults
    private(set) var games: [Game]
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        games = defaults.data(forKey: "games").flatMap {
            try? JSONDecoder().decode([Game].self, from: $0)
        } ?? [.remote]
    }
    mutating func add(_ game: Game) {
        games.removeAll { $0.id == game.id }
        games.append(game)
        save()
    }
    mutating func remove(_ id: String) {
        games.removeAll { $0.id == id }
        save()
    }
    private func save() {
        defaults.set(try? JSONEncoder().encode(games), forKey: "games")
    }
    func running(in identifiers: Set<String>) -> [Game] {
        games.filter { identifiers.contains($0.id) }
    }
}
