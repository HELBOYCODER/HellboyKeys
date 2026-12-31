import AVFoundation
import Foundation

/// Captures microphone audio in the host app and stores 16 kHz mono Float32
/// samples — the exact format the Phase 2 tinyasr / WhisperKit engines will eat.
/// Phase 1 uses this real capture path so the app can prove the mic + IPC loop
/// works, while the speech engine itself stays an honest stub.
final class AudioCapture {
    private let engine = AVAudioEngine()
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 16_000,
        channels: 1,
        interleaved: false
    )!
    private let lock = NSLock()
    private var storedSamples: [Float] = []
    private var isCapturing = false
    private var tapInstalled = false

    private(set) var isRunning = false

    func startEngine() throws {
        if !tapInstalled {
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                self?.process(buffer)
            }
            tapInstalled = true
        }
        engine.prepare()
        try engine.start()
        isRunning = true
    }

    func stopEngine() {
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
    }

    func beginCapture() {
        lock.lock()
        storedSamples.removeAll(keepingCapacity: true)
        isCapturing = true
        lock.unlock()
    }

    func endCapture() -> [Float] {
        lock.lock()
        isCapturing = false
        let result = storedSamples
        storedSamples.removeAll(keepingCapacity: true)
        lock.unlock()
        return result
    }

    private func process(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let capturing = isCapturing
        lock.unlock()
        guard capturing, buffer.frameLength > 0 else { return }

        guard let converter = AVAudioConverter(from: buffer.format, to: targetFormat) else { return }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
            if supplied {
                inputStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            inputStatus.pointee = .haveData
            return buffer
        }

        guard status != .error,
              output.frameLength > 0,
              let channel = output.floatChannelData?[0] else { return }
        let chunk = Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
        lock.lock()
        if isCapturing {
            storedSamples.append(contentsOf: chunk)
        }
        lock.unlock()
    }
}
