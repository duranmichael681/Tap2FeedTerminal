import Foundation

enum Config {
    static let bridgeURL = URL(string: "wss://tap2feed-bridge.fly.dev")!
    static let bridgeSecret = Secrets.bridgeSecret
    static let tyiBaseURL = URL(string: "https://v9.api.trackyourimpact.io")!

    static let loginEmail = "emma.wilson@example.com"
    static let loginToken = "dev"

    static let kioskId = Secrets.kioskId
    static let kioskSecret = Secrets.kioskSecret
    static let kioskTokenRefreshLeadSeconds: TimeInterval = 60

    static let sessionTimeoutSeconds: TimeInterval = 55

    static let demoMode = true

    static let useSimulatedReader = true
}
