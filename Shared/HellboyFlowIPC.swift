import CoreFoundation
import Foundation

/// Shared names and constants for the App <-> Keyboard handoff.
/// No App Group is used: signaling rides on Darwin notifications (payloadless),
/// and the transcribed text is fetched over a loopback-only TCP server.
enum HellboyFlowIPC {
    static let urlScheme = "hellboykeys"
    static let loopbackPort: UInt16 = 48231

    static let start = "ir.kalaqertas.hellboykeys.voice.start"       // keyboard -> app: begin capture
    static let stop = "ir.kalaqertas.hellboykeys.voice.stop"         // keyboard -> app: stop + transcribe
    static let cancel = "ir.kalaqertas.hellboykeys.voice.cancel"     // keyboard -> app: discard capture
    static let done = "ir.kalaqertas.hellboykeys.voice.done"         // app -> keyboard: result ready
    static let fail = "ir.kalaqertas.hellboykeys.voice.fail"         // app -> keyboard: error ready
    static let ping = "ir.kalaqertas.hellboykeys.voice.ping"         // keyboard -> app: is the session live?
    static let pong = "ir.kalaqertas.hellboykeys.voice.pong"         // app -> keyboard: yes, session is live

    // Plain-text requests the keyboard sends to the loopback server before reading.
    static let resultRequest = "GET_RESULT"
    static let settingsRequest = "GET_SETTINGS"
}

/// Darwin notification center wrapper shared by the app and keyboard extension.
/// Handlers run on the main queue. Registering the same name twice replaces the
/// previous handler instead of stacking observers (which would duplicate insertions).
final class HellboyDarwinCenter {
    static let shared = HellboyDarwinCenter()

    private var handlers: [String: () -> Void] = [:]
    private let handlerQueue = DispatchQueue(label: "ir.kalaqertas.hellboykeys.ipc")

    private init() {}

    func post(_ name: String) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(name as CFString),
            nil,
            nil,
            true
        )
    }

    func on(_ name: String, _ handler: @escaping () -> Void) {
        handlerQueue.sync { handlers[name] = handler }
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterRemoveObserver(center, observer, CFNotificationName(name as CFString), nil)
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, cfName, _, _ in
                guard let observer, let cfName else { return }
                let me = Unmanaged<HellboyDarwinCenter>.fromOpaque(observer).takeUnretainedValue()
                let key = cfName.rawValue as String
                me.dispatch(key)
            },
            name as CFString,
            nil,
            .deliverImmediately
        )
    }

    private func dispatch(_ key: String) {
        handlerQueue.async { [weak self] in
            guard let self else { return }
            let handler = self.handlers[key]
            DispatchQueue.main.async {
                handler?()
            }
        }
    }
}
