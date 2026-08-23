import Foundation

// Real-time WebSocket client for DMs, notifications, and typing
final class WSClient: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    static let shared = WSClient()

    @Published var onEvent: ((WSEvent) -> Void)?

    private var session: URLSession?
    private var task: URLSessionWebSocketTask?
    private var shouldReconnect = true
    private var reconnectDelay = 1.0

    enum WSEvent {
        case notification
        case dm(sender: String, body: String)
        case typing
    }

    func connect() {
        guard let token = APIConfig.token else { return }
        shouldReconnect = true
        let host = APIConfig.base.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
        let url = URL(string: "wss://\(host)/ws?token=\(token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? token)")!
        let config = URLSessionConfiguration.default
        session = URLSession(configuration: config, delegate: self, delegateQueue: OperationQueue.main)
        task = session?.webSocketTask(with: url)
        task?.resume()
        receive()
    }

    func disconnect() {
        shouldReconnect = false
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session = nil
    }

    private func receive() {
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handle(text)
                case .data:
                    break
                @unknown default:
                    break
                }
                self.receive()
            case .failure:
                self.reconnect()
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        guard let type = json["type"] as? String else { return }
        switch type {
        case "notification":
            onEvent?(.notification)
        case "dm":
            let sender = json["sender_username"] as? String ?? "Someone"
            let body = json["body"] as? String ?? "[photo]"
            onEvent?(.dm(sender: sender, body: body))
        case "typing":
            onEvent?(.typing)
        default:
            break
        }
    }

    private func reconnect() {
        guard shouldReconnect else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + reconnectDelay) { [weak self] in
            self?.connect()
        }
        reconnectDelay = min(reconnectDelay * 2, 15)
    }

    func send(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let text = String(data: data, encoding: .utf8) else { return }
        task?.send(.string(text)) { _ in }
    }

    // URLSessionWebSocketDelegate
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        reconnectDelay = 1.0
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        reconnect()
    }
}
