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
        case .transcribing: return "تبدیل با tinyasr"
        case .ready: return "آماده"
        case .unavailable: return "خطا"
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
        /// Normalized microphone level (0...1) pushed ~5×/second while recording
        /// to drive the live waveform bars. 0 in non-recording phases.
        public var level: Double

        public init(phase: HellboyVoicePhase, detail: String, startedAt: Date, level: Double = 0) {
            self.phase = phase
            self.detail = detail
            self.startedAt = startedAt
            self.level = level
        }
    }

    public var language: String

    public init(language: String = "fa") {
        self.language = language
    }
}
