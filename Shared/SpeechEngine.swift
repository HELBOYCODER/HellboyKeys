import Foundation

/// Languages HellboyKeys will support once a real engine is linked (Phase 2).
enum SpeechLanguage: String, CaseIterable, Codable {
    case persian = "fa"
    case english = "en"

    var titleFA: String {
        switch self {
        case .persian: return "فارسی"
        case .english: return "انگلیسی"
        }
    }
}

enum SpeechEngineError: LocalizedError, Equatable {
    case notAvailableInPhaseOne
    case emptyAudio

    var errorDescription: String? {
        switch self {
        case .notAvailableInPhaseOne:
            return "موتور گفتار در فاز ۲ فعال می‌شود"
        case .emptyAudio:
            return "صدایی ضبط نشد؛ دوباره تلاش کن"
        }
    }
}

/// Boundary between the app's voice coordinator and the on-device recognizer.
/// Phase 1 ships only `PhaseOneStubSpeechEngine`; Phase 2 swaps in a tinyasr
/// (or WhisperKit fallback) implementation without touching the UI or IPC layer.
protocol SpeechEngineProtocol {
    var displayName: String { get }
    var isReady: Bool { get }
    func prepare() async throws
    func transcribe(samples: [Float], sampleRate: Double, language: SpeechLanguage) async throws -> String
}

/// Honest Phase 1 stub: it never fabricates transcriptions. Calling `transcribe`
/// throws `SpeechEngineError.notAvailableInPhaseOne`, which the keyboard shows as
/// a short status message instead of inserting fake text.
final class PhaseOneStubSpeechEngine: SpeechEngineProtocol {
    let displayName = "موتور آفلاین فاز ۲ (فعلاً غیرفعال)"
    var isReady: Bool { false }

    func prepare() async throws {}

    func transcribe(samples: [Float], sampleRate: Double, language: SpeechLanguage) async throws -> String {
        throw SpeechEngineError.notAvailableInPhaseOne
    }
}
