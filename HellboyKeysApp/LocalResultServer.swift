import Foundation
import Network

/// Loopback-only TCP server owned by the host app.
///
/// Two tiny plain-text requests are served on `127.0.0.1:48231`:
/// - `GET_RESULT\n`   → the single-use transcript/error payload (short TTL).
/// - `GET_SETTINGS\n` → the app's current `KeyboardSettings` JSON, so settings
///   changed in the host app reach the keyboard when it opens (no App Group).
///
/// Binding uses `.requiredInterfaceType = .loopback`, and each payload is
/// single-use with a short TTL so text is not left readable on the port.
final class LocalResultServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "ir.kalaqertas.hellboykeys.localserver")
    private var payload = Data()
    private var expiresAt: Date?

    /// Snapshot of the app's keyboard settings, encoded as JSON. Read on the
    /// server queue when a `GET_SETTINGS` request arrives.
    var settingsSnapshot: (() -> Data?)?

    func start() -> Bool {
        if listener != nil { return true }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredInterfaceType = .loopback
        guard let port = NWEndpoint.Port(rawValue: HellboyFlowIPC.loopbackPort),
              let newListener = try? NWListener(using: parameters, on: port) else {
            return false
        }
        newListener.newConnectionHandler = { [weak self] connection in
            self?.serve(connection)
        }
        newListener.start(queue: queue)
        listener = newListener
        return true
    }

    func stop() {
        listener?.cancel()
        listener = nil
        queue.async {
            self.payload = Data()
            self.expiresAt = nil
        }
    }

    func setResult(_ text: String, ttl: TimeInterval = 20) {
        queue.async {
            self.payload = Data(text.utf8)
            self.expiresAt = Date().addingTimeInterval(ttl)
        }
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 512) { [weak self, weak connection] data, _, _, _ in
            guard let self else {
                connection?.cancel()
                return
            }
            guard let connection else { return }
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            self.queue.async {
                self.respond(to: request, on: connection)
            }
        }
    }

    private func respond(to request: String, on connection: NWConnection) {
        if request.hasPrefix(HellboyFlowIPC.settingsRequest) {
            let json = settingsSnapshot?() ?? Data("{}".utf8)
            send(json, on: connection)
            return
        }

        let now = Date()
        let isValid = expiresAt.map { $0 > now } ?? false
        let data = isValid ? payload : Data()
        if isValid {
            payload = Data()
            expiresAt = nil
        }
        send(data, on: connection)
    }

    private func send(_ data: Data, on connection: NWConnection) {
        connection.send(content: data, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
