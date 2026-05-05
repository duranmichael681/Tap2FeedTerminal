import Foundation

enum TYIError: Error, LocalizedError {
    case badStatus(Int, String?)
    case decoding(Error)
    case notAuthenticated

    var errorDescription: String? {
        switch self {
        case .badStatus(let code, let body):
            return "TYI HTTP \(code)" + (body.map { ": \($0)" } ?? "")
        case .decoding(let err): return "Decode failed: \(err.localizedDescription)"
        case .notAuthenticated: return "Not authenticated."
        }
    }
}

struct InitSinglePaymentResponse: Decodable {
    let clientSecret: String
    let ephemeralKey: String?
    let customerId: String?
    let subscriptionId: String?
}

struct ConnectionTokenResponse: Decodable {
    let secret: String
}

struct KioskTokenResponse: Decodable {
    let accessToken: String
    let tokenType: String?
    let expiresIn: Int
    let scope: String?
    let kioskId: String?
}

struct Tap2PayPaymentResponse: Decodable {
    let donationId: Int
    let kioskId: String?
    let stripeId: String
    let amount: Int
    let currency: String
    let numberOfUnits: Int?
    let requestedAmount: Int?
    let requestedCurrency: String?
}

struct Tap2PayNextPendingResponse: Decodable {
    let donationId: Int
    let kioskId: String?
    let stripeId: String
    let clientSecret: String
    let amount: Int
    let currency: String
    let numberOfUnits: Int?
}

struct Tap2PayPaymentByIdResponse: Decodable {
    let donationId: Int
    let kioskId: String?
    let stripeId: String
    let clientSecret: String
    let status: String?
    let stripeStatus: String?
    let amount: Int
    let currency: String
    let numberOfUnits: Int?
}

actor TYIClient {
    private let baseURL: URL
    private let session: URLSession
    private var accessToken: String?
    private var tokenExpiresAt: Date?

    init(baseURL: URL = Config.tyiBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetchKioskToken(
        kioskId: String = Config.kioskId,
        kioskSecret: String = Config.kioskSecret
    ) async throws {
        let url = baseURL.appendingPathComponent("auth/kiosk/token")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "kioskId": kioskId,
            "kioskSecret": kioskSecret
        ])

        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)

        let decoded: KioskTokenResponse
        do { decoded = try JSONDecoder().decode(KioskTokenResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }

        self.accessToken = decoded.accessToken
        self.tokenExpiresAt = Date().addingTimeInterval(TimeInterval(decoded.expiresIn))
    }

    private func ensureValidToken() async throws {
        let lead = Config.kioskTokenRefreshLeadSeconds
        if let token = accessToken,
           let expiresAt = tokenExpiresAt,
           expiresAt.timeIntervalSinceNow > lead {
            _ = token
            return
        }
        try await fetchKioskToken()
    }

    func login(email: String = Config.loginEmail, token: String = Config.loginToken) async throws {
        let url = baseURL.appendingPathComponent("auth/login")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("mobile", forHTTPHeaderField: "apptype")
        req.setValue("firebase", forHTTPHeaderField: "authtype")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "token": token])

        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)

        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TYIError.decoding(NSError(domain: "TYI", code: -1))
        }
        let token =
            (obj["accessToken"] as? String)
            ?? ((obj["data"] as? [String: Any])?["accessToken"] as? String)
            ?? (obj["token"] as? String)
        guard let token else {
            throw TYIError.decoding(NSError(domain: "TYI", code: -2,
                userInfo: [NSLocalizedDescriptionKey: "No accessToken in /auth/login response"]))
        }
        self.accessToken = token
    }

    func initSinglePayment(
        amount: Int,
        currency: String,
        customerid: String?,
        noOfUnits: Int
    ) async throws -> InitSinglePaymentResponse {
        var body: [String: Any] = [
            "amount": amount,
            "currency": currency,
            "isRecurring": false,
            "frequency": "one-time",
            "noOfUnits": noOfUnits
        ]
        if let customerid { body["customerid"] = customerid }

        let data = try await authedRequest(
            path: "payments/stripe/init-single-payment",
            body: body
        )
        do { return try JSONDecoder().decode(InitSinglePaymentResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }
    }

    func fetchConnectionToken() async throws -> String {
        let data = try await authedRequest(
            path: "payments/stripe/connection-token",
            body: nil
        )
        do { return try JSONDecoder().decode(ConnectionTokenResponse.self, from: data).secret }
        catch { throw TYIError.decoding(error) }
    }

    func createTap2PayPayment(
        campaignId: Int,
        amount: Int,
        currency: String
    ) async throws -> Tap2PayPaymentResponse {
        let data = try await authedRequest(
            path: "tap2pay/payments",
            body: [
                "campaignId": campaignId,
                "amount": amount,
                "currency": currency
            ]
        )
        do { return try JSONDecoder().decode(Tap2PayPaymentResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }
    }

    func fetchTap2PayPayment(stripeId: String) async throws -> Tap2PayPaymentByIdResponse {
        let data = try await authedRequest(
            path: "tap2pay/payments/\(stripeId)",
            method: "GET",
            body: nil
        )
        do { return try JSONDecoder().decode(Tap2PayPaymentByIdResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }
    }

    func fetchNextPending() async throws -> Tap2PayNextPendingResponse {
        let data = try await authedRequest(
            path: "tap2pay/payments/next-pending",
            method: "GET",
            body: nil
        )
        do { return try JSONDecoder().decode(Tap2PayNextPendingResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }
    }

    func confirmTap2PayPayment(stripeId: String) async throws {
        _ = try await authedRequest(
            path: "tap2pay/payments/\(stripeId)/confirm",
            body: nil
        )
    }

    private func authedRequest(
        path: String,
        method: String = "POST",
        body: [String: Any]?
    ) async throws -> Data {
        try await ensureValidToken()
        let (data, status) = try await performAuthed(path: path, method: method, body: body)
        if status == 401 {
            try await fetchKioskToken()
            let (retryData, retryStatus) = try await performAuthed(path: path, method: method, body: body)
            guard (200..<300).contains(retryStatus) else {
                throw TYIError.badStatus(retryStatus, String(data: retryData, encoding: .utf8))
            }
            return retryData
        }
        guard (200..<300).contains(status) else {
            throw TYIError.badStatus(status, String(data: data, encoding: .utf8))
        }
        return data
    }

    private func performAuthed(
        path: String,
        method: String,
        body: [String: Any]?
    ) async throws -> (Data, Int) {
        guard let accessToken else { throw TYIError.notAuthenticated }
        let url = baseURL.appendingPathComponent(path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("mobile", forHTTPHeaderField: "apptype")
        req.setValue("firebase", forHTTPHeaderField: "authtype")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, resp) = try await session.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        return (data, status)
    }

    private static func checkStatus(_ resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8)
            throw TYIError.badStatus(http.statusCode, body)
        }
    }
}
