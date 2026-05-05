import Foundation
import OSLog

@MainActor
final class PaymentCoordinator {
    private let bridge: BridgeClient
    private let tyi: TYIClient
    private let terminal: TerminalManager
    private let payment: PaymentState

    private var activeSessionId: String?
    private var activeTask: Task<Void, Never>?

    private let log = Logger(subsystem: "com.tap2feed.terminal", category: "Coordinator")

    init(bridge: BridgeClient, tyi: TYIClient, terminal: TerminalManager, payment: PaymentState) {
        self.bridge = bridge
        self.tyi = tyi
        self.terminal = terminal
        self.payment = payment
    }

    func handle(_ message: BridgeMessage) {
        switch message {
        case .paymentRequest(let req):
            startSession(req)
        case .cancel(let sessionId):
            cancelSession(sessionId)
        case .presence, .unknown:
            break
        }
    }

    private func startSession(_ req: BridgeMessage.PaymentRequest) {
        if activeSessionId != nil {
            log.warning("Ignoring payment_request \(req.sessionId) — session \(self.activeSessionId ?? "?") still active")
            bridge.send(.failed(sessionId: req.sessionId, error: "another session is in progress"))
            return
        }
        activeSessionId = req.sessionId
        let cents = Int((req.amount * 100).rounded())
        payment.phase = .collecting(amount: cents)

        activeTask = Task { [weak self] in
            guard let self else { return }
            await self.run(req: req, cents: cents)
        }
    }

    private func run(req: BridgeMessage.PaymentRequest, cents: Int) async {
        let timeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Config.sessionTimeoutSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.timeoutFire(sessionId: req.sessionId)
        }
        defer { timeout.cancel() }

        do {
            bridge.send(.status(sessionId: req.sessionId, phase: "ready_for_tap"))

            if Config.demoMode {
                try await Task.sleep(nanoseconds: 800_000_000)
                guard activeSessionId == req.sessionId else { return }
                bridge.send(.status(sessionId: req.sessionId, phase: "collecting"))

                try await Task.sleep(nanoseconds: 700_000_000)
                guard activeSessionId == req.sessionId else { return }
                payment.phase = .confirming(amount: cents)
                bridge.send(.status(sessionId: req.sessionId, phase: "processing"))

                try await Task.sleep(nanoseconds: 600_000_000)
                guard activeSessionId == req.sessionId else { return }
                let fakePI = "pi_demo_\(UUID().uuidString.prefix(16))"
                finish(req: req, cents: cents, paymentIntentId: String(fakePI))
            } else {
                let payment1 = try await tyi.createTap2PayPayment(
                    campaignId: req.campaignId,
                    amount: cents,
                    currency: req.currency
                )
                guard activeSessionId == req.sessionId else { return }

                let detail = try await tyi.fetchTap2PayPayment(stripeId: payment1.stripeId)
                guard activeSessionId == req.sessionId else { return }

                bridge.send(.status(sessionId: req.sessionId, phase: "collecting"))
                try await terminal.runCollectOnly(clientSecret: detail.clientSecret) {
                    self.payment.phase = .confirming(amount: cents)
                    self.bridge.send(.status(sessionId: req.sessionId, phase: "processing"))
                }
                guard activeSessionId == req.sessionId else { return }

                try await tyi.confirmTap2PayPayment(stripeId: payment1.stripeId)
                guard activeSessionId == req.sessionId else { return }

                finish(req: req, cents: cents, paymentIntentId: payment1.stripeId)
            }
        } catch {
            guard activeSessionId == req.sessionId else { return }
            log.error("Session \(req.sessionId) failed: \(error.localizedDescription)")
            bridge.send(.failed(sessionId: req.sessionId, error: error.localizedDescription))
            payment.phase = .error(error.localizedDescription)
            clearSession(req.sessionId)
        }
    }

    private func finish(req: BridgeMessage.PaymentRequest, cents: Int, paymentIntentId: String) {
        bridge.send(.succeeded(
            sessionId: req.sessionId,
            paymentIntentId: paymentIntentId,
            amount: req.amount,
            currency: req.currency
        ))
        payment.phase = .success(amount: cents)
        clearSession(req.sessionId)

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard let self else { return }
            if case .success = self.payment.phase { self.payment.phase = .idle }
        }
    }

    private func cancelSession(_ sessionId: String) {
        guard activeSessionId == sessionId else { return }
        activeTask?.cancel()
        terminal.cancelInFlight()
        bridge.send(.canceled(sessionId: sessionId))
        payment.phase = .idle
        clearSession(sessionId)
    }

    private func timeoutFire(sessionId: String) {
        guard activeSessionId == sessionId else { return }
        log.notice("Session \(sessionId) timed out")
        activeTask?.cancel()
        terminal.cancelInFlight()
        bridge.send(.failed(sessionId: sessionId, error: "session timed out"))
        payment.phase = .error("Session timed out")
        clearSession(sessionId)
    }

    private func clearSession(_ sessionId: String) {
        if activeSessionId == sessionId {
            activeSessionId = nil
            activeTask = nil
        }
    }
}
