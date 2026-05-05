import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class AppState {
    let payment = PaymentState()
    let tyi: TYIClient
    let terminal: TerminalManager
    let bridge: BridgeClient
    let coordinator: PaymentCoordinator

    var bridgeConnected: Bool = false

    private let log = Logger(subsystem: "com.tap2feed.terminal", category: "AppState")

    init() {
        let tyi = TYIClient()
        let payment = self.payment
        let terminal = TerminalManager(tyi: tyi, payment: payment)
        let bridge = BridgeClient()
        let coordinator = PaymentCoordinator(bridge: bridge, tyi: tyi, terminal: terminal, payment: payment)
        self.tyi = tyi
        self.terminal = terminal
        self.bridge = bridge
        self.coordinator = coordinator
    }

    func start() async {
        bridge.onMessage = { [weak self] msg in self?.coordinator.handle(msg) }
        bridge.onConnectionChange = { [weak self] connected in
            self?.bridgeConnected = connected
        }
        bridge.start()

        if !Config.demoMode {
            do {
                try await tyi.fetchKioskToken()
            } catch {
                log.error("TYI kiosk auth failed: \(error.localizedDescription)")
            }

            terminal.initialize()
            do {
                try await terminal.connectSimulatedReader()
            } catch {
                log.error("Terminal connect failed: \(error.localizedDescription)")
                payment.phase = .error("Terminal setup failed: \(error.localizedDescription)")
            }
        } else {
            log.notice("Demo mode ON — skipping Stripe Terminal init.")
        }
    }
}
