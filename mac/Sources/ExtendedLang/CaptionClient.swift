import Foundation

/// WebSocket link to the local Whisper server. Reconnects on its own.
final class CaptionClient {
    var onCaption: ((String, Bool) -> Void)?
    var onStatus: ((String) -> Void)?
    var onConnection: ((Bool) -> Void)?

    private let url: URL
    private let q = DispatchQueue(label: "extendedlang.ws")
    private var task: URLSessionWebSocketTask?
    private var running = false
    private var connected = false
    private var pending = Data()
    private var target = "en"
    private var source = "auto"

    init(url: URL) { self.url = url }

    func start() { q.async { self.running = true; self.open() } }

    func stop() {
        q.async {
            self.running = false
            self.task?.cancel(with: .normalClosure, reason: nil)
            self.task = nil
            self.setConnected(false)
        }
    }

    func setLanguages(target: String, source: String) {
        q.async {
            self.target = target
            self.source = source
            self.sendConfig()
        }
    }

    /// Batches audio into ~100 ms frames before sending.
    func sendAudio(_ data: Data) {
        q.async {
            guard self.connected, let task = self.task else { self.pending.removeAll(); return }
            self.pending.append(data)
            if self.pending.count >= 3200 {
                let chunk = self.pending
                self.pending.removeAll(keepingCapacity: true)
                task.send(.data(chunk)) { _ in }
            }
        }
    }

    private func open() {
        guard running else { return }
        let t = URLSession.shared.webSocketTask(with: url)
        task = t
        t.resume()
        receive(on: t)
    }

    private func sendConfig() {
        guard let task, connected else { return }
        let msg = #"{"type":"config","target":"\#(target)","source":"\#(source)"}"#
        task.send(.string(msg)) { _ in }
    }

    private func setConnected(_ value: Bool) {
        guard connected != value else { return }
        connected = value
        DispatchQueue.main.async { self.onConnection?(value) }
    }

    private func receive(on t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            guard let self else { return }
            self.q.async {
                guard t === self.task else { return }
                switch result {
                case .failure:
                    self.task = nil
                    self.setConnected(false)
                    if self.running {
                        self.q.asyncAfter(deadline: .now() + 2) { if self.task == nil { self.open() } }
                    }
                case .success(let message):
                    if !self.connected {
                        self.setConnected(true)
                        self.sendConfig()
                    }
                    if case .string(let text) = message { self.handle(text) }
                    self.receive(on: t)
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        switch obj["type"] as? String {
        case "caption":
            let caption = obj["text"] as? String ?? ""
            let final = obj["final"] as? Bool ?? false
            DispatchQueue.main.async { self.onCaption?(caption, final) }
        case "status":
            let message = obj["message"] as? String ?? ""
            DispatchQueue.main.async { self.onStatus?(message) }
        default:
            break
        }
    }
}
