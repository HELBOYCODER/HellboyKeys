import Darwin
import Foundation

/// Real on-device speech engine: the GPL-3.0-or-later `tinyasr` Rust library
/// (vendored under `vendor/tinyasr`, built for `aarch64-apple-ios` in CI and
/// linked statically into the app target) with the bundled `en-fa` TZF7 model
/// and Silero VAD. Nothing here fabricates text: every failure surfaces as a
/// typed `SpeechEngineError`.
final class TinyASREngine: SpeechEngineProtocol {
    let displayName = "tinyasr آفلاین — مدل en-fa (فارسی + انگلیسی)"

    private var models: OpaquePointer?
    private var loadedLanguages: [String] = []
    private let stateLock = NSLock()
    private let runLock = NSLock()

    private static let asrResource = ("en-fa", "tzf")
    private static let vadResource = ("silero_vad", "onnx")

    /// True only when both model files were compiled into the app bundle.
    static var hasBundledModels: Bool {
        Bundle.main.url(forResource: asrResource.0, withExtension: asrResource.1) != nil &&
        Bundle.main.url(forResource: vadResource.0, withExtension: vadResource.1) != nil
    }

    var isReady: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return models != nil
    }

    var languages: [String] {
        stateLock.lock()
        defer { stateLock.unlock() }
        return loadedLanguages
    }

    // MARK: - SpeechEngineProtocol

    func prepare() async throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard models == nil else { return }

        guard let asrURL = Bundle.main.url(forResource: Self.asrResource.0, withExtension: Self.asrResource.1) else {
            throw SpeechEngineError.modelMissing("فایل مدل en-fa.tzf در بستهٔ برنامه نیست")
        }
        guard let vadURL = Bundle.main.url(forResource: Self.vadResource.0, withExtension: Self.vadResource.1) else {
            throw SpeechEngineError.modelMissing("فایل silero_vad.onnx در بستهٔ برنامه نیست")
        }

        let asrData: Data
        let vadData: Data
        do {
            asrData = try Data(contentsOf: asrURL, options: .mappedIfSafe)
            vadData = try Data(contentsOf: vadURL, options: .mappedIfSafe)
        } catch {
            throw SpeechEngineError.modelLoadFailed(error.localizedDescription)
        }

        var errorBuffer = [CChar](repeating: 0, count: 256)
        let loaded: OpaquePointer? = asrData.withUnsafeBytes { asrRaw in
            vadData.withUnsafeBytes { vadRaw in
                guard let asrBase = asrRaw.bindMemory(to: UInt8.self).baseAddress,
                      let vadBase = vadRaw.bindMemory(to: UInt8.self).baseAddress else {
                    return nil
                }
                return tinyasr_load(
                    asrBase,
                    asrData.count,
                    vadBase,
                    vadData.count,
                    &errorBuffer,
                    errorBuffer.count
                )
            }
        }

        guard let loaded else {
            let reason = Self.cString(errorBuffer)
            throw SpeechEngineError.modelLoadFailed(
                reason.isEmpty ? "بارگذاری مدل tinyasr ناموفق بود" : reason
            )
        }

        models = loaded
        tinyasr_set_threads(loaded, UInt32(Self.performanceThreadCount()))

        var codes: [String] = []
        let count = tinyasr_lang_count(loaded)
        if count > 0 {
            for index in 0..<count {
                if let pointer = tinyasr_lang(loaded, index) {
                    codes.append(String(cString: pointer))
                }
            }
        }
        loadedLanguages = codes
    }

    func transcribe(samples: [Float], sampleRate: Double, language: SpeechLanguage) async throws -> String {
        if !isReady {
            try await prepare()
        }
        guard !samples.isEmpty else {
            throw SpeechEngineError.emptyAudio
        }
        guard abs(sampleRate - 16_000) < 0.5 else {
            throw SpeechEngineError.unsupportedSampleRate(sampleRate)
        }

        stateLock.lock()
        let loaded = models
        stateLock.unlock()
        guard let loaded else {
            throw SpeechEngineError.modelLoadFailed("مدل tinyasr بارگذاری نشده است")
        }

        // One transcription at a time: the C API keeps per-call buffers inside
        // each file object, and the models are read-only once loaded.
        runLock.lock()
        defer { runLock.unlock() }

        let text = try Self.runFileTranscription(models: loaded, samples: samples, language: language.rawValue)
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            throw SpeechEngineError.noSpeechRecognized
        }
        return cleaned
    }

    // MARK: - C bridge

    private static func runFileTranscription(
        models: OpaquePointer,
        samples: [Float],
        language: String
    ) throws -> String {
        let file: OpaquePointer? = samples.withUnsafeBufferPointer { buffer in
            language.withCString { langC in
                tinyasr_file_new(models, buffer.baseAddress, buffer.count, langC, 4)
            }
        }
        guard let file else {
            throw SpeechEngineError.transcriptionFailed("ساخت نشست رونویسی ناموفق بود")
        }
        defer { tinyasr_file_free(file) }

        var output = ""
        while let piecePointer = tinyasr_file_next(file) {
            let json = String(cString: piecePointer)
            output += parseWords(from: json, appendingTo: output.isEmpty)
        }
        return output
    }

    /// Each piece is a JSON array of `{"text","start","end","join"}` words.
    /// Words are appended in order; `join == true` means "no space before it".
    static func parseWords(from json: String, appendingTo isEmpty: Bool) -> String {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let words = object as? [[String: Any]] else {
            return ""
        }
        var result = ""
        for word in words {
            guard let text = word["text"] as? String, !text.isEmpty else { continue }
            let join = (word["join"] as? Bool) ?? false
            if result.isEmpty && isEmpty {
                result = text
            } else if join {
                result += text
            } else if result.isEmpty {
                result = " " + text
            } else {
                result += " " + text
            }
        }
        return result
    }

    // MARK: - Helpers

    private static func cString(_ buffer: [CChar]) -> String {
        var bytes: [UInt8] = []
        for byte in buffer {
            if byte == 0 { break }
            bytes.append(UInt8(bitPattern: byte))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Apple platforms expose performance-core count as `hw.perflevel0.physicalcpu`;
    /// tinyasr's header recommends one thread per performance core.
    private static func performanceThreadCount() -> Int {
        var perf: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.perflevel0.physicalcpu", &perf, &size, nil, 0) == 0, perf > 0 {
            return min(Int(perf), 4)
        }
        var cores: Int32 = 0
        size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.ncpu", &cores, &size, nil, 0) == 0, cores > 0 {
            return min(Int(cores), 4)
        }
        return 2
    }
}
