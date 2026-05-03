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

actor TYIClient {
    private let baseURL: URL
    private let session: URLSession
    private var accessToken: String?

    init(baseURL: URL = Config.tyiBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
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
        guard let accessToken else { throw TYIError.notAuthenticated }
        let url = baseURL.appendingPathComponent("payments/stripe/init-single-payment")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("mobile", forHTTPHeaderField: "apptype")
        req.setValue("firebase", forHTTPHeaderField: "authtype")

        var body: [String: Any] = [
            "amount": amount,
            "currency": currency,
            "isRecurring": false,
            "frequency": "one-time",
            "noOfUnits": noOfUnits
        ]
        if let customerid { body["customerid"] = customerid }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)
        do { return try JSONDecoder().decode(InitSinglePaymentResponse.self, from: data) }
        catch { throw TYIError.decoding(error) }
    }

    func fetchConnectionToken() async throws -> String {
        guard let accessToken else { throw TYIError.notAuthenticated }
        let url = baseURL.appendingPathComponent("payments/stripe/connection-token")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("mobile", forHTTPHeaderField: "apptype")
        req.setValue("firebase", forHTTPHeaderField: "authtype")

        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)
        do { return try JSONDecoder().decode(ConnectionTokenResponse.self, from: data).secret }
        catch { throw TYIError.decoding(error) }
    }

    private static func checkStatus(_ resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8)
            throw TYIError.badStatus(http.statusCode, body)
        }
    }
}
