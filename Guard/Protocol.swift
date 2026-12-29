import Foundation

@objc(AWDLControlProtocol)
protocol GuardProtocol {
    func setSuppressed(_ hold: Bool, reply: @escaping (Int32) -> Void)
}

enum GuardService {
    static let app = "local.nicolas.AWDLToggle"
    static let name = app + ".Guard"

    static func requirement(_ identifier: String) -> String {
        "anchor apple generic and certificate leaf[subject.OU] = \"\(signingTeam)\" and identifier \"\(identifier)\""
    }
}
