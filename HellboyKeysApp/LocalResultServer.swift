import Foundation
import Network

/// Loopback-only TCP server owned by the host app.
/// The keyboard fetches the latest result from 127.0.0.1:<loopbackPort>.
/// Binding uses `.requiredInterfaceType = .loopback`, and each payload is
/// single-use with a short TTL so text is not left readable on the port.
final class LocalResultServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "ir.kalaqertas.hellboykeys.localserver")
    private var payload = Data()
    private var expiresAt: Date?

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
        queue.async {
            let now = Date()
            let isValid = self.expiresAt.map { $0 > now } ?? false
            let data = isValid ? self.payload : Data()
            if isValid {
                self.payload = Data()
                self.expiresAt = nil
            }
            connection.send(content: data, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }
}
