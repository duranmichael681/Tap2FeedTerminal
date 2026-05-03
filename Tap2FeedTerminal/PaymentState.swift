import Foundation
import Observation

@MainActor
@Observable
final class PaymentState {
    enum Phase: Equatable {
        case idle
        case collecting(amount: Int)
        case confirming(amount: Int)
        case success(amount: Int)
        case error(String)
    }

    var phase: Phase = .idle
}
