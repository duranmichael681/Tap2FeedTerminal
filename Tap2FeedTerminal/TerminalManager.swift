import Foundation
import StripeTerminal

@MainActor
final class TerminalManager: NSObject {
    private let tyi: TYIClient
    private let payment: PaymentState
    private var reader: Reader?
    private var inFlightCancelable: Cancelable?

    init(tyi: TYIClient, payment: PaymentState) {
        self.tyi = tyi
        self.payment = payment
        super.init()
    }

    func initialize() {
        Terminal.initWithTokenProvider(self)
        Terminal.shared.simulatorConfiguration.simulatedCard = SimulatedCard(type: .visa)
    }

    func connectSimulatedReader() async throws {
        let params = try ListLocationsParametersBuilder().setLimit(1).build()
        let locations = try await Terminal.shared.listLocations(parameters: params).0
        guard let location = locations.first else {
            throw TerminalManagerError.noLocation
        }

        let discovery = try TapToPayDiscoveryConfigurationBuilder()
            .setSimulated(Config.useSimulatedReader)
            .build()
        let connection = try TapToPayConnectionConfigurationBuilder(
            delegate: self,
            locationId: location.stripeId
        ).build()
        let easyConfig = TapToPayEasyConnectConfiguration(
            discoveryConfiguration: discovery,
            connectionConfiguration: connection
        )
        self.reader = try await Terminal.shared.easyConnect(easyConfig)
    }

    func collect(clientSecret: String) async throws -> PaymentIntent {
        let pi = try await Terminal.shared.retrievePaymentIntent(clientSecret: clientSecret)
        return try await withCheckedThrowingContinuation { continuation in
            inFlightCancelable = Terminal.shared.collectPaymentMethod(pi) { [weak self] collected, error in
                Task { @MainActor in self?.inFlightCancelable = nil }
                if let error { continuation.resume(throwing: error) }
                else if let collected { continuation.resume(returning: collected) }
                else {
                    continuation.resume(throwing: TerminalManagerError.unexpected("collectPaymentMethod returned no PI"))
                }
            }
        }
    }

    func confirm(paymentIntent: PaymentIntent) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            Terminal.shared.confirmPaymentIntent(paymentIntent) { confirmed, error in
                if let error { continuation.resume(throwing: error) }
                else if let confirmed, let id = confirmed.stripeId {
                    continuation.resume(returning: id)
                } else {
                    continuation.resume(throwing: TerminalManagerError.unexpected("confirmPaymentIntent returned no PI"))
                }
            }
        }
    }

    func runPayment(
        clientSecret: String,
        onProcessing: @MainActor () -> Void
    ) async throws -> String {
        let collected = try await collect(clientSecret: clientSecret)
        onProcessing()
        return try await confirm(paymentIntent: collected)
    }

    func runCollectOnly(
        clientSecret: String,
        onProcessing: @MainActor () -> Void
    ) async throws {
        _ = try await collect(clientSecret: clientSecret)
        onProcessing()
    }

    func cancelInFlight() {
        inFlightCancelable?.cancel { _ in }
        inFlightCancelable = nil
    }
}

enum TerminalManagerError: Error, LocalizedError {
    case noLocation
    case unexpected(String)
    var errorDescription: String? {
        switch self {
        case .noLocation: return "No Stripe Terminal locations found on this account."
        case .unexpected(let msg): return msg
        }
    }
}

extension TerminalManager: ConnectionTokenProvider {
    nonisolated func fetchConnectionToken(
        _ completion: @escaping (String?, (any Error)?) -> Void
    ) {
        Task {
            do {
                let secret = try await tyi.fetchConnectionToken()
                completion(secret, nil)
            } catch {
                completion(nil, error)
            }
        }
    }
}

extension TerminalManager: TapToPayReaderDelegate {
    func tapToPayReader(_ reader: Reader, didStartInstallingUpdate update: ReaderSoftwareUpdate, cancelable: Cancelable?) {}
    func tapToPayReader(_ reader: Reader, didReportReaderSoftwareUpdateProgress progress: Float) {}
    func tapToPayReader(_ reader: Reader, didFinishInstallingUpdate update: ReaderSoftwareUpdate?, error: (any Error)?) {}
    func tapToPayReader(_ reader: Reader, didRequestReaderInput inputOptions: ReaderInputOptions) {}
    func tapToPayReader(_ reader: Reader, didRequestReaderDisplayMessage displayMessage: ReaderDisplayMessage) {}
}
