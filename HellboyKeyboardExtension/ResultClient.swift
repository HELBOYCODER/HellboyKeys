import Foundation
import Network

/// Fetches the latest text/reason from the host app's loopback server.
/// The completion handler is always called on the main queue.
enum ResultClient {
    static func fetch(_ completion: @escaping (String?) -> Void) {
        guard let port = NWEndpoint.Port(rawValue: HellboyFlowIPC.loopbackPort) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        let connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        var buffer = Data()
        var finished = false

        func finish(_ text: String?) {
            if finished { return }
            finished = true
            connection.cancel()
            let cleaned = text?.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = (cleaned?.isEmpty ?? true) ? nil : cleaned
            DispatchQueue.main.async {
                completion(value)
            }
        }

        func receive() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                if let data {
                    buffer.append(data)
                }
                if isComplete || error != nil {
                    finish(String(data: buffer, encoding: .utf8))
                } else {
                    receive()
                }
            }
        }

        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                receive()
            case .failed, .cancelled:
                finish(nil)
            default:
                break
            }
        }

        connection.start(queue: .global(qos: .userInitiated))

        // Hard timeout so the keyboard never waits forever.
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
            finish(nil)
        }
    }
}
