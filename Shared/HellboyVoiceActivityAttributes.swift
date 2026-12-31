import ActivityKit
import Foundation

/// Voice recording phases shown in the Live Activity / Dynamic Island.
public enum HellboyVoicePhase: String, Codable, Hashable {
    case recording
    case transcribing
    case ready
    case unavailable

    public var titleFA: String {
        switch self {
        case .recording: return "در حال ضبط"
        case .transcribing: return "پردازش صدا"
        case .ready: return "آماده"
        case .unavailable: return "غیرفعال"
        }
    }

    public var symbolName: String {
        switch self {
        case .recording: return "mic.fill"
        case .transcribing: return "waveform"
        case .ready: return "checkmark"
        case .unavailable: return "exclamationmark.triangle.fill"
        }
    }
}

/// ActivityKit attributes shared by the host app and the widget extension.
/// All state lives in `ContentState`, so no App Group is needed.
public struct HellboyVoiceActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var phase: HellboyVoicePhase
        public var detail: String
        public var startedAt: Date

        public init(phase: HellboyVoicePhase, detail: String, startedAt: Date) {
            self.phase = phase
            self.detail = detail
            self.startedAt = startedAt
        }
    }

    public var language: String

    public init(language: String = "fa") {
        self.language = language
    }
}
