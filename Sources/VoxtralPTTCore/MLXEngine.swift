import AVFoundation
import Foundation
import MLX
@preconcurrency import MLXAudioSTT

// MARK: - MLXEngine

/// Native Swift STT engine using mlx-audio-swift.
/// Long recordings are split into ~4 s chunks (or shorter via VAD silence
/// detection) that are transcribed as they accumulate (live chunking), so
/// perceived latency is bounded by the last short tail rather than the full
/// recording duration. Audio is resampled to 16kHz in the capture tap.
public final class MLXEngine: @unchecked Sendable {
    public weak var delegate: (any STTBridgeDelegate)?

    private var model: VoxtralRealtimeModel?
    private var audioEngine: AVAudioEngine?
    private var capturedSamples: [Float] = []
    private var captureFormat: AVAudioFormat?
    private let samplesLock = NSLock()
    private let modelID: String

    // MARK: Resampling (48kHz→16kHz in tap callback)
    private var audioConverter: AVAudioConverter?
    private let targetSampleRate: Double = 16_000
    private var isCapturing16k = false  // true when tap stores pre-resampled 16kHz

    // MARK: VAD silence tracking (tap callback)
    private let vadSilenceThreshold: Float = 0.005
    private let vadSilenceDuration: TimeInterval = 0.5
    private let vadMinChunkDuration: TimeInterval = 0.5
    private var silentSampleCount: Int = 0
    private var totalSampleCount: Int = 0
    private var tapSampleRate: Double = 48_000  // updated in startCapture

    // MARK: Live-chunk state (main thread + chunkLock)
    private var chunkTimer: Timer?
    private let chunkDuration: TimeInterval = 4.0
    private let chunkLock = NSLock()
    private var chunkResults: [Int: String] = [:]
    private var chunkNextIndex: Int = 0
    private var chunkExpectedTotal: Int? = nil   // set on STOP

    public init() {
        self.modelID = ProcessInfo.processInfo.environment["VOXTRAL_MODEL"]
            ?? "mlx-community/Voxtral-Mini-4B-Realtime-2602-4bit"
    }

    // MARK: - Public API

    /// Load the model in the background. Calls bridgeDidBecomeReady() on success.
    public func start() {
        Task {
            do {
                logBridge.info("Loading model: \(self.modelID, privacy: .public)")
                let m = try await VoxtralRealtimeModel.fromPretrained(self.modelID)
                self.model = m

                // Warmup: trigger MLX Metal JIT so first real transcription
                // doesn't pay the compilation penalty.
                Task.detached(priority: .userInitiated) {
                    logBridge.debug("Warming up MLX inference…")
                    let silence = MLXArray(Array(repeating: Float(0), count: 8_000))
                    _ = m.generate(audio: silence)
                    logBridge.debug("Warmup done")
                    await MainActor.run { self.delegate?.bridgeDidBecomeReady() }
                }
            } catch {
                logBridge.error("Model load failed: \(error, privacy: .public)")
                await MainActor.run {
                    self.delegate?.bridgeDidEncounterError(
                        "Failed to load model: \(error.localizedDescription)"
                    )
                }
            }
        }
    }

    public func stop() { stopCapture() }

    public func send(_ command: String) {
        if command == "START" {
            startCapture()
        } else if command == "STOP" {
            let (samples, format) = drainCapture()
            transcribe(samples: samples, format: format)
        } else if command == "QUIT" {
            stopCapture()
        }
    }

    // MARK: - Audio Capture

    private func startCapture() {
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let hwFormat = inputNode.inputFormat(forBus: 0)

        // Setup resampler: convert from hardware format to 16kHz mono in the tap
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate, channels: 1, interleaved: false
        )!
        if hwFormat.sampleRate != targetSampleRate || hwFormat.channelCount != 1,
           let converter = AVAudioConverter(from: hwFormat, to: targetFormat) {
            audioConverter = converter
            captureFormat = targetFormat
            isCapturing16k = true
            tapSampleRate = targetSampleRate
        } else {
            audioConverter = nil
            captureFormat = hwFormat
            isCapturing16k = false
            tapSampleRate = hwFormat.sampleRate
        }

        samplesLock.lock()
        capturedSamples = []
        samplesLock.unlock()

        // Reset VAD silence tracking
        silentSampleCount = 0
        totalSampleCount = 0

        // Reset chunk state for this recording
        chunkLock.lock()
        chunkResults = [:]
        chunkNextIndex = 0
        chunkExpectedTotal = nil
        chunkLock.unlock()

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: hwFormat) { [weak self] buffer, _ in
            guard let self else { return }

            // Resample to 16kHz mono if converter is available
            let samples: [Float]
            if let converter = self.audioConverter {
                let inputCount = buffer.frameLength
                let ratio = self.targetSampleRate / buffer.format.sampleRate
                let outputCount = AVAudioFrameCount(Double(inputCount) * ratio)
                guard let outBuf = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: outputCount) else { return }
                var done = false
                var convError: NSError?
                converter.convert(to: outBuf, error: &convError) { _, outStatus in
                    if done { outStatus.pointee = .noDataNow; return nil }
                    done = true
                    outStatus.pointee = .haveData
                    return buffer
                }
                if convError != nil { return }
                samples = Array(UnsafeBufferPointer(
                    start: outBuf.floatChannelData![0],
                    count: Int(outBuf.frameLength)
                ))
            } else {
                let channelData = buffer.floatChannelData![0]
                samples = Array(UnsafeBufferPointer(start: channelData, count: Int(buffer.frameLength)))
            }

            // VAD: track silence using RMS over 20ms windows
            let windowSize = max(1, Int(self.tapSampleRate * 0.02))
            var allSilent = true
            var i = 0
            while i + windowSize <= samples.count {
                let slice = samples[i ..< i + windowSize]
                let rms = sqrt(slice.reduce(0) { $0 + $1 * $1 } / Float(windowSize))
                if rms > self.vadSilenceThreshold {
                    allSilent = false
                    self.silentSampleCount = 0
                } else {
                    self.silentSampleCount += windowSize
                }
                i += windowSize
            }
            if allSilent {
                // Count remaining samples as silent too
                self.silentSampleCount += samples.count % windowSize
            }
            self.totalSampleCount += samples.count

            self.samplesLock.lock()
            self.capturedSamples.append(contentsOf: samples)
            self.samplesLock.unlock()

            // VAD-triggered early chunk: silence > 0.5s and enough audio accumulated
            let silenceDur = Double(self.silentSampleCount) / self.tapSampleRate
            let totalDur = Double(self.totalSampleCount) / self.tapSampleRate
            if silenceDur >= self.vadSilenceDuration && totalDur >= self.vadMinChunkDuration {
                self.silentSampleCount = 0
                self.totalSampleCount = 0
                DispatchQueue.main.async { [weak self] in
                    self?.resetChunkTimerAndFlush()
                }
            }
        }

        do {
            try engine.start()
            audioEngine = engine
            logBridge.debug("Audio capture started @ \(hwFormat.sampleRate, format: .fixed(precision: 0)) Hz → \(self.tapSampleRate, format: .fixed(precision: 0)) Hz")

            // Live-chunk timer: fallback every chunkDuration seconds
            chunkTimer = Timer.scheduledTimer(withTimeInterval: chunkDuration, repeats: true) { [weak self] _ in
                self?.transcribeLiveChunk()
            }

            DispatchQueue.main.async { self.delegate?.bridgeDidStartRecording() }
        } catch {
            logBridge.error("AVAudioEngine start failed: \(error, privacy: .public)")
            DispatchQueue.main.async {
                self.delegate?.bridgeDidEncounterError(
                    "Microphone error: \(error.localizedDescription)"
                )
            }
        }
    }

    /// Reset the chunk timer and flush current samples (called on VAD silence detection)
    private func resetChunkTimerAndFlush() {
        chunkTimer?.invalidate()
        transcribeLiveChunk()
        chunkTimer = Timer.scheduledTimer(withTimeInterval: chunkDuration, repeats: true) { [weak self] _ in
            self?.transcribeLiveChunk()
        }
    }

    private func stopCapture() {
        chunkTimer?.invalidate()
        chunkTimer = nil
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        audioConverter = nil
        isCapturing16k = false
    }

    private func drainCapture() -> ([Float], AVAudioFormat?) {
        chunkTimer?.invalidate()
        chunkTimer = nil

        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil

        audioConverter = nil
        isCapturing16k = false

        samplesLock.lock()
        let samples = capturedSamples
        let format = captureFormat
        capturedSamples = []
        captureFormat = nil
        samplesLock.unlock()

        return (samples, format)
    }

    // MARK: - Live Chunk (called by timer on main thread)

    private func transcribeLiveChunk() {
        guard model != nil else { return }

        samplesLock.lock()
        let chunk = capturedSamples
        guard !chunk.isEmpty else {
            samplesLock.unlock()
            return
        }
        capturedSamples = []
        let format = captureFormat
        samplesLock.unlock()

        chunkLock.lock()
        let idx = chunkNextIndex
        chunkNextIndex += 1
        chunkLock.unlock()

        logBridge.debug("Live chunk \(idx, privacy: .public): \(chunk.count, privacy: .public) samples")

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let text = try self.transcribeChunk(chunk, format: format, index: idx)
                self.chunkCompleted(index: idx, text: text)
            } catch {
                logBridge.error("Live chunk \(idx, privacy: .public) failed: \(error, privacy: .public)")
                self.chunkCompleted(index: idx, text: "")
            }
        }
    }

    // MARK: - Transcription (called on STOP)

    private func transcribe(samples: [Float], format: AVAudioFormat?) {
        guard model != nil else {
            delegate?.bridgeDidEncounterError("Model not loaded")
            return
        }

        DispatchQueue.main.async { self.delegate?.bridgeDidStartTranscribing() }

        chunkLock.lock()
        let idx = chunkNextIndex
        chunkNextIndex += 1
        chunkExpectedTotal = chunkNextIndex
        chunkLock.unlock()

        // Empty tail (timer fired right before STOP drained everything)
        guard !samples.isEmpty else {
            chunkCompleted(index: idx, text: "")
            return
        }

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let text = try self.transcribeChunk(samples, format: format, index: idx)
                self.chunkCompleted(index: idx, text: text)
            } catch {
                logBridge.error("Final chunk \(idx, privacy: .public) failed: \(error, privacy: .public)")
                self.chunkCompleted(index: idx, text: "")
            }
        }
    }

    // MARK: - Chunk transcription

    private func transcribeChunk(_ samples: [Float], format: AVAudioFormat?, index: Int) throws -> String {
        guard let model else {
            throw NSError(domain: "MLXEngine", code: 0,
                userInfo: [NSLocalizedDescriptionKey: "Model not loaded"])
        }

        let sampleRate = format?.sampleRate ?? 16_000
        let trimmed = trimSilence(samples, sampleRate: sampleRate)
        guard trimmed.count > Int(sampleRate * 0.3) else {
            logBridge.debug("Chunk \(index, privacy: .public): too short after VAD — skipping")
            return ""
        }

        // Skip resampling if already at 16kHz (pre-resampled in tap callback)
        let audio: MLXArray
        if sampleRate == 16_000 {
            audio = MLXArray(trimmed)
        } else {
            audio = try resampleTo16k(samples: trimmed, from: format)
        }
        logBridge.debug("Chunk \(index, privacy: .public): transcribing \(audio.shape[0], privacy: .public) samples")

        let params = STTGenerateParameters(
            maxTokens: 256,
            temperature: 0.0
        )

        let t0 = Date()
        let output = model.generate(audio: audio, generationParameters: params)
        let elapsed = Date().timeIntervalSince(t0)
        logBridge.info(
            "Chunk \(index, privacy: .public): \(output.generationTokens, privacy: .public) tokens @ \(output.generationTps, format: .fixed(precision: 1), privacy: .public) tok/s in \(elapsed, format: .fixed(precision: 2), privacy: .public)s"
        )
        return output.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Chunk assembly

    private func chunkCompleted(index: Int, text: String) {
        chunkLock.lock()
        chunkResults[index] = text
        guard let total = chunkExpectedTotal, chunkResults.count == total else {
            chunkLock.unlock()
            return
        }
        let snapshot = chunkResults
        chunkLock.unlock()

        let parts = (0 ..< total)
            .compactMap { snapshot[$0] }
            .filter { !$0.isEmpty }
        let combined = TextCorrector.correct(parts.joined(separator: " "))
        logBridge.info("All \(total, privacy: .public) chunk(s) assembled: \(combined.count, privacy: .public) chars")

        Task { @MainActor in
            self.delegate?.bridgeDidReceiveTranscription(combined)
        }
    }

    // MARK: - VAD

    /// Trim leading/trailing silence using RMS energy per 20 ms window.
    private func trimSilence(_ samples: [Float], sampleRate: Double) -> [Float] {
        let windowSize = max(1, Int(sampleRate * 0.02))
        let padding    = Int(sampleRate * 0.15)
        let threshold: Float = 0.005

        var first: Int? = nil
        var last  = 0
        var i = 0
        while i + windowSize <= samples.count {
            let slice = samples[i ..< i + windowSize]
            let rms = sqrt(slice.reduce(0) { $0 + $1 * $1 } / Float(windowSize))
            if rms > threshold {
                if first == nil { first = i }
                last = i + windowSize
            }
            i += windowSize
        }
        guard let start = first else { return [] }
        let lo = max(0,              start - padding)
        let hi = min(samples.count, last  + padding)
        return Array(samples[lo ..< hi])
    }

    // MARK: - Resampling

    private func resampleTo16k(samples: [Float], from format: AVAudioFormat?) throws -> MLXArray {
        guard let srcFormat = format,
              srcFormat.sampleRate != 16_000 || srcFormat.channelCount != 1 else {
            return MLXArray(samples)
        }

        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16_000, channels: 1, interleaved: false
        )!

        guard let converter = AVAudioConverter(from: srcFormat, to: targetFormat) else {
            throw NSError(domain: "MLXEngine", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Cannot create audio converter"])
        }

        let sourceCount = AVAudioFrameCount(samples.count)
        guard let sourceBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: sourceCount) else {
            throw NSError(domain: "MLXEngine", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Cannot create source buffer"])
        }
        sourceBuffer.frameLength = sourceCount
        samples.withUnsafeBufferPointer { ptr in
            sourceBuffer.floatChannelData![0].initialize(from: ptr.baseAddress!, count: samples.count)
        }

        let targetCount = AVAudioFrameCount(Double(samples.count) * 16_000.0 / srcFormat.sampleRate)
        guard let targetBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetCount) else {
            throw NSError(domain: "MLXEngine", code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Cannot create target buffer"])
        }

        var done = false
        var convError: NSError?
        converter.convert(to: targetBuffer, error: &convError) { _, outStatus in
            if done { outStatus.pointee = .noDataNow; return nil }
            done = true
            outStatus.pointee = .haveData
            return sourceBuffer
        }
        if let err = convError { throw err }

        let out = Array(UnsafeBufferPointer(
            start: targetBuffer.floatChannelData![0],
            count: Int(targetBuffer.frameLength)
        ))
        return MLXArray(out)
    }
}
