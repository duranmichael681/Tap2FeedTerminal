import Foundation

enum BridgeMessage {
    case presence(roles: [String])
    case paymentRequest(PaymentRequest)
    case cancel(sessionId: String)
    case unknown(type: String)

    struct PaymentRequest {
        let sessionId: String
        let amount: Double
        let currency: String
        let meals: Int
        let campaignId: Int
        let donorId: Int
        let label: String?
    }
}

extension BridgeMessage {
    static func decode(_ data: Data) -> BridgeMessage? {
        guard
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = obj["type"] as? String
        else { return nil }

        switch type {
        case "presence":
            let roles = obj["roles"] as? [String] ?? []
            return .presence(roles: roles)

        case "payment_request":
            guard
                let sessionId = obj["sessionId"] as? String,
                let amount = (obj["amount"] as? NSNumber)?.doubleValue,
                let currency = obj["currency"] as? String,
                let meals = obj["meals"] as? Int,
                let campaignId = obj["campaignId"] as? Int,
                let donorId = obj["donorId"] as? Int
            else { return .unknown(type: type) }
            return .paymentRequest(.init(
                sessionId: sessionId,
                amount: amount,
                currency: currency,
                meals: meals,
                campaignId: campaignId,
                donorId: donorId,
                label: obj["label"] as? String
            ))

        case "cancel":
            guard let sessionId = obj["sessionId"] as? String else { return .unknown(type: type) }
            return .cancel(sessionId: sessionId)

        default:
            return .unknown(type: type)
        }
    }
}

enum OutboundMessage {
    case hello
    case status(sessionId: String, phase: String)
    case succeeded(sessionId: String, paymentIntentId: String, amount: Double, currency: String)
    case failed(sessionId: String, error: String)
    case canceled(sessionId: String)

    func encode() -> Data? {
        let obj: [String: Any]
        switch self {
        case .hello:
            obj = ["type": "hello", "role": "ios", "secret": Config.bridgeSecret]
        case .status(let sessionId, let phase):
            obj = ["type": "payment_status", "sessionId": sessionId, "phase": phase]
        case .succeeded(let sessionId, let pi, let amount, let currency):
            obj = [
                "type": "payment_result",
                "sessionId": sessionId,
                "status": "succeeded",
                "paymentIntentId": pi,
                "stripeSessionId": NSNull(),
                "amount": amount,
                "currency": currency
            ]
        case .failed(let sessionId, let error):
            obj = [
                "type": "payment_result",
                "sessionId": sessionId,
                "status": "failed",
                "error": error
            ]
        case .canceled(let sessionId):
            obj = [
                "type": "payment_result",
                "sessionId": sessionId,
                "status": "canceled"
            ]
        }
        return try? JSONSerialization.data(withJSONObject: obj)
    }
}
