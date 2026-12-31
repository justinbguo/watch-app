import Foundation

/// Thin Phoenix socket for Supabase Realtime postgres_changes.
/// The HTTP client stays the source of truth; a change just asks the store to refresh.
final class MessagingRealtimeClient: NSObject, URLSessionWebSocketDelegate {
    var onChange: (() -> Void)?

    private let configuration: SupabaseConfiguration
    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var heartbeat: Timer?
    private var ref = 0
    private var accessToken: String?
    private var isRunning = false

    init(configuration: SupabaseConfiguration) {
        self.configuration = configuration
    }

    func start(accessToken: String) {
        self.accessToken = accessToken
        guard !isRunning else {
            sendAccessToken()
            return
        }
        isRunning = true
        connect()
    }

    func stop() {
        isRunning = false
        heartbeat?.invalidate()
        heartbeat = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func connect() {
        guard isRunning, let token = accessToken else { return }
        var components = URLComponents(url: configuration.url, resolvingAgainstBaseURL: false)
        components?.scheme = configuration.url.scheme == "https" ? "wss" : "ws"
        components?.path = "/realtime/v1/websocket"
        components?.queryItems = [
            URLQueryItem(name: "apikey", value: configuration.anonKey),
            URLQueryItem(name: "vsn", value: "1.0.0")
        ]
        guard let url = components?.url else { return }

        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        self.session = session
        let socket = session.webSocketTask(with: url)
        self.socket = socket
        socket.resume()
        listen()
        join(token: token)
        startHeartbeat()
    }

    private func join(token: String) {
        send([
            "topic": "realtime:timebox-messages",
            "event": "phx_join",
            "payload": [
                "config": [
                    "postgres_changes": [
                        ["event": "*", "schema": "public", "table": "direct_messages"],
                        ["event": "*", "schema": "public", "table": "message_reactions"],
                        ["event": "*", "schema": "public", "table": "message_threads"]
                    ]
                ],
                "access_token": token
            ],
            "ref": nextRef()
        ])
    }

    private func sendAccessToken() {
        guard let token = accessToken else { return }
        send([
            "topic": "realtime:timebox-messages",
            "event": "access_token",
            "payload": ["access_token": token],
            "ref": nextRef()
        ])
    }

    private func startHeartbeat() {
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 25, repeats: true) { [weak self] _ in
            self?.send([
                "topic": "phoenix",
                "event": "heartbeat",
                "payload": [:] as [String: String],
                "ref": self?.nextRef() ?? "0"
            ])
        }
    }

    private func listen() {
        socket?.receive { [weak self] result in
            guard let self, self.isRunning else { return }
            switch result {
            case .success(let message):
                self.handle(message)
                self.listen()
            case .failure:
                self.reconnectSoon()
            }
        }
    }

    private func handle(_ message: URLSessionWebSocketTask.Message) {
        let data: Data?
        switch message {
        case .data(let value): data = value
        case .string(let value): data = value.data(using: .utf8)
        @unknown default: data = nil
        }
        guard let data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let event = json["event"] as? String else { return }
        if event == "postgres_changes" || event == "INSERT" || event == "UPDATE" || event == "DELETE" {
            DispatchQueue.main.async { self.onChange?() }
        }
        if let payload = json["payload"] as? [String: Any],
           payload["type"] as? String == "postgres_changes" {
            DispatchQueue.main.async { self.onChange?() }
        }
    }

    private func reconnectSoon() {
        guard isRunning else { return }
        socket = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.connect()
        }
    }

    private func send(_ payload: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        socket?.send(.string(text)) { _ in }
    }

    private func nextRef() -> String {
        ref += 1
        return String(ref)
    }
}
