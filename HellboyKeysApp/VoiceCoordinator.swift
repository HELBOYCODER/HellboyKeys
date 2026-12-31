import AVFoundation
import Foundation
import UIKit

/// Owns the microphone, the loopback server, the speech-engine boundary and the
/// Live Activity. The keyboard never touches the mic: it sends Darwin
/// notifications and pulls the result over loopback.
@MainActor
final class VoiceCoordinator: ObservableObject {
    @Published private(set) var sessionActive = false
    @Published private(set) var capturing = false
    @Published private(set) var busy = false
    @Published private(set) var statusText = "جلسهٔ صوتی خاموش است."
    @Published private(set) var lastTranscript = ""
    @Published private(set) var engineName: String
    @Published private(set) var liveActivityEnabled: Bool

    private let audio = AudioCapture()
    private let server = LocalResultServer()
    private let engine: SpeechEngineProtocol = PhaseOneStubSpeechEngine()
    private let liveActivity = HellboyLiveActivityController()
    private var ipcWired = false

    init() {
        engineName = engine.displayName
        liveActivityEnabled = liveActivity.isEnabled
    }

    // MARK: - Session lifecycle

    func startSessionIfNeeded() {
        guard !sessionActive else { return }
        requestMicrophoneAndStart()
    }

    func toggleSession() {
        if sessionActive {
            stopSession()
        } else {
            startSessionIfNeeded()
        }
    }

    private func requestMicrophoneAndStart() {
        let audioSession = AVAudioSession.sharedInstance()
        audioSession.requestRecordPermission { [weak self] granted in
            Task { @MainActor in
                guard let self else { return }
                guard granted else {
                    self.statusText = "دسترسی میکروفون داده نشد. در تنظیمات iOS اجازهٔ میکروفون HellboyKeys را روشن کن."
                    return
                }
                self.beginSession()
            }
        }
    }

    private func beginSession() {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers]
            )
            try audioSession.setActive(true)
            try audio.startEngine()
            guard server.start() else {
                statusText = "پورت داخلی اشغال است؛ برنامه را دوباره باز کن."
                audio.stopEngine()
                return
            }
            wireIPC()
            sessionActive = true
            busy = false
            liveActivityEnabled = liveActivity.isEnabled
            statusText = "جلسه فعال است؛ کیبورد می‌تواند ضبط را شروع کند."
        } catch {
            statusText = "راه‌اندازی جلسهٔ صوتی ناموفق بود: \(error.localizedDescription)"
            audio.stopEngine()
            server.stop()
        }
    }

    func stopSession() {
        audio.stopEngine()
        server.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        sessionActive = false
        capturing = false
        busy = false
        liveActivity.end()
        statusText = "جلسهٔ صوتی خاموش شد."
    }

    // MARK: - IPC wiring

    private func wireIPC() {
        guard !ipcWired else { return }
        ipcWired = true
        let center = HellboyDarwinCenter.shared

        center.on(HellboyFlowIPC.ping) { [weak self] in
            Task { @MainActor in
                guard let self, self.sessionActive else { return }
                center.post(HellboyFlowIPC.pong)
            }
        }
        center.on(HellboyFlowIPC.start) { [weak self] in
            Task { @MainActor in self?.handleStart() }
        }
        center.on(HellboyFlowIPC.stop) { [weak self] in
            Task { @MainActor in self?.handleStop() }
        }
        center.on(HellboyFlowIPC.cancel) { [weak self] in
            Task { @MainActor in self?.handleCancel() }
        }
    }

    // MARK: - Voice capture

    private func handleStart() {
        guard sessionActive else { return }
        if !audio.isRunning {
            try? audio.startEngine()
        }
        audio.beginCapture()
        capturing = true
        busy = false
        statusText = "در حال ضبط صدا…"
        liveActivity.startRecording(language: SpeechLanguage.persian.rawValue)
    }

    private func handleStop() {
        guard sessionActive else {
            fail("جلسهٔ صوتی در برنامه فعال نیست")
            return
        }
        guard capturing else {
            fail("ضبط شروع نشده بود")
            return
        }
        capturing = false
        let samples = audio.endCapture()
        guard !samples.isEmpty else {
            fail(SpeechEngineError.emptyAudio.errorDescription ?? "صدایی ضبط نشد")
            return
        }

        busy = true
        let seconds = Double(samples.count) / 16_000.0
        statusText = String(format: "در حال پردازش صدا… (%.1f ثانیه)", seconds)
        liveActivity.update(phase: .transcribing, detail: "پردازش صدا…")

        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.engine.prepare()
                let text = try await self.engine.transcribe(
                    samples: samples,
                    sampleRate: 16_000,
                    language: .persian
                )
                self.finishSuccess(text)
            } catch {
                self.fail(error.localizedDescription)
            }
        }
    }

    private func handleCancel() {
        capturing = false
        busy = false
        _ = audio.endCapture()
        liveActivity.end()
        statusText = "ضبط لغو شد."
    }

    private func finishSuccess(_ text: String) {
        busy = false
        lastTranscript = text
        server.setResult(text)
        UIPasteboard.general.string = text
        statusText = "متن آماده شد و به کیبورد فرستاده شد."
        liveActivity.finish(phase: .ready, detail: "متن آماده شد")
        HellboyDarwinCenter.shared.post(HellboyFlowIPC.done)
    }

    private func fail(_ reason: String) {
        busy = false
        statusText = "خطا: \(reason)"
        server.setResult(reason)
        liveActivity.finish(phase: .unavailable, detail: reason)
        HellboyDarwinCenter.shared.post(HellboyFlowIPC.fail)
    }
}
