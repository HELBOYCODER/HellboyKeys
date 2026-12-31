import Foundation

/// Languages HellboyKeys supports with the bundled tinyasr `en-fa` model.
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
    case modelMissing(String)
    case modelLoadFailed(String)
    case transcriptionFailed(String)
    case noSpeechRecognized
    case unsupportedSampleRate(Double)

    var errorDescription: String? {
        switch self {
        case .notAvailableInPhaseOne:
            return "موتور گفتار در این نسخه فعال نیست"
        case .emptyAudio:
            return "صدایی ضبط نشد؛ دوباره تلاش کن"
        case .modelMissing(let detail):
            return "مدل آفلاین پیدا نشد: \(detail)"
        case .modelLoadFailed(let detail):
            return "بارگذاری مدل tinyasr ناموفق بود: \(detail)"
        case .transcriptionFailed(let detail):
            return "رونویسی ناموفق بود: \(detail)"
        case .noSpeechRecognized:
            return "گفتاری در ضبط تشخیص داده نشد"
        case .unsupportedSampleRate(let rate):
            return "نرخ نمونهٔ صدا پشتیبانی نمی‌شود: \(Int(rate)) هرتز"
        }
    }
}

/// Boundary between the app's voice coordinator and the on-device recognizer.
/// Phase 2 links the real `TinyASREngine` (tinyasr + en-fa model). The Phase 1
/// stub stays as an honest development fallback when model resources are not
/// present in the bundle — it never fabricates transcriptions.
protocol SpeechEngineProtocol {
    var displayName: String { get }
    var isReady: Bool { get }
    func prepare() async throws
    func transcribe(samples: [Float], sampleRate: Double, language: SpeechLanguage) async throws -> String
}

/// Honest fallback used only when the bundled model files are missing:
/// `transcribe` throws instead of inventing text.
final class PhaseOneStubSpeechEngine: SpeechEngineProtocol {
    let displayName = "موتور آفلاین غیرفعال (مدل tinyasr در بسته نیست)"
    var isReady: Bool { false }

    func prepare() async throws {}

    func transcribe(samples: [Float], sampleRate: Double, language: SpeechLanguage) async throws -> String {
        throw SpeechEngineError.modelMissing("tinyasr در این ساخت لینک نشده است")
    }
}
