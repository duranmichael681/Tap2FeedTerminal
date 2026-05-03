import Foundation
import OSLog

@MainActor
final class BridgeClient {
    private let url: URL
    private let session: URLSession
    private var task: URLSessionWebSocketTask?
    private var reconnectAttempts = 0
    private var connected = false
    private var stopped = false

    private let log = Logger(subsystem: "com.tap2feed.terminal", category: "Bridge")

    var onMessage: ((BridgeMessage) -> Void)?
    var onConnectionChange: ((Bool) -> Void)?

    init(url: URL = Config.bridgeURL, session: URLSession = .shared) {
        self.url = url
        self.session = session
    }

    func start() {
        stopped = false
        connect()
    }

    func stop() {
        stopped = true
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        setConnected(false)
    }

    func send(_ message: OutboundMessage) {
        guard
            let data = message.encode(),
            let text = String(data: data, encoding: .utf8),
            let task
        else {
            log.warning("Drop send: not connected or encode failed")
            return
        }
        task.send(.string(text)) { [weak self] err in
            if let err {
                Task { @MainActor in self?.log.error("Send failed: \(err.localizedDescription)") }
            }
        }
    }

    private func connect() {
        guard !stopped else { return }
        let task = session.webSocketTask(with: url)
        self.task = task
        task.resume()
        send(.hello)
        receiveLoop()
    }

    private func receiveLoop() {
        guard let task else { return }
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let msg):
                    if !self.connected { self.setConnected(true) }
                    self.handle(msg)
                    self.receiveLoop()
                case .failure(let err):
                    self.log.notice("WS dropped: \(err.localizedDescription)")
                    self.setConnected(false)
                    self.scheduleReconnect()
                }
            }
        }
    }

    private func handle(_ msg: URLSessionWebSocketTask.Message) {
        let data: Data?
        switch msg {
        case .data(let d): data = d
        case .string(let s): data = s.data(using: .utf8)
        @unknown default: data = nil
        }
        guard let data, let decoded = BridgeMessage.decode(data) else { return }
        onMessage?(decoded)
    }

    private func setConnected(_ value: Bool) {
        guard connected != value else { return }
        connected = value
        if value { reconnectAttempts = 0 }
        onConnectionChange?(value)
    }

    private func scheduleReconnect() {
        guard !stopped else { return }
        task = nil
        reconnectAttempts += 1
        let delay = min(pow(2.0, Double(min(reconnectAttempts, 4))), 10.0)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            self?.connect()
        }
    }
}
