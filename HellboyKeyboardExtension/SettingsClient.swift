import Foundation
import Network

/// Pulls the host app's `KeyboardSettings` JSON over the loopback server when
/// the keyboard opens with Full Access enabled. Without Full Access (or when
/// the app is not open) the keyboard simply keeps its own local copy.
enum SettingsClient {
    static func fetch(_ completion: @escaping @MainActor (KeyboardSettings?) -> Void) {
        guard let port = NWEndpoint.Port(rawValue: HellboyFlowIPC.loopbackPort) else {
            Task { @MainActor in completion(nil) }
            return
        }

        let connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        var buffer = Data()
        var finished = false

        func finish(_ data: Data?) {
            if finished { return }
            finished = true
            connection.cancel()
            let decoded = data.flatMap { KeyboardSettingsStore.decode($0) }
            Task { @MainActor in completion(decoded) }
        }

        func receive() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { data, _, isComplete, error in
                if let data {
                    buffer.append(data)
                }
                if isComplete || error != nil {
                    finish(buffer.isEmpty ? nil : buffer)
                } else {
                    receive()
                }
            }
        }

        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                connection.send(
                    content: Data("\(HellboyFlowIPC.settingsRequest)\n".utf8),
                    completion: .contentProcessed { error in
                        if error != nil {
                            finish(nil)
                        } else {
                            receive()
                        }
                    }
                )
            case .failed, .cancelled:
                finish(nil)
            default:
                break
            }
        }

        connection.start(queue: .global(qos: .userInitiated))

        // Short timeout: the keyboard must never wait on settings.
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.2) {
            finish(nil)
        }
    }
}
