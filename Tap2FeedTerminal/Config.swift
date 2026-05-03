import Foundation

enum Config {
    static let bridgeURL = URL(string: "wss://tap2feed-bridge.fly.dev")!
    static let bridgeSecret = Secrets.bridgeSecret
    static let tyiBaseURL = URL(string: "http://localhost:3001")!

    static let loginEmail = "emma.wilson@example.com"
    static let loginToken = "dev"

    static let sessionTimeoutSeconds: TimeInterval = 55

    static let demoMode = true

    static let useSimulatedReader = true
}
