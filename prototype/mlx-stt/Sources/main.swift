import AVFoundation
import Foundation
import MLX
import MLXAudioSTT

// MARK: - Audio Loading

/// Load a WAV/audio file and resample to 16 kHz mono float32 MLXArray.
func loadAudio(from url: URL) throws -> MLXArray {
    let audioFile = try AVAudioFile(forReading: url)
    let inputFormat = audioFile.processingFormat

    let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 16_000,
        channels: 1,
        interleaved: false
    )!

    // Read source
    let sourceCount = AVAudioFrameCount(audioFile.length)
    let sourceBuffer = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: sourceCount)!
    try audioFile.read(into: sourceBuffer)

    // Convert
    guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
        throw NSError(domain: "AudioError", code: 1,
                      userInfo: [NSLocalizedDescriptionKey: "Cannot create audio converter"])
    }

    let targetCount = AVAudioFrameCount(
        Double(sourceCount) * 16_000.0 / inputFormat.sampleRate
    )
    let targetBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetCount)!

    var done = false
    var convError: NSError?
    converter.convert(to: targetBuffer, error: &convError) { _, outStatus in
        if done {
            outStatus.pointee = .noDataNow
            return nil
        }
        done = true
        outStatus.pointee = .haveData
        return sourceBuffer
    }
    if let err = convError { throw err }

    let samples = Array(UnsafeBufferPointer(
        start: targetBuffer.floatChannelData![0],
        count: Int(targetBuffer.frameLength)
    ))
    return MLXArray(samples)
}

// MARK: - Entry Point

let wavPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "../../libs/voxtral.c/samples/jfk.wav"

let wavURL = URL(fileURLWithPath: wavPath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)).standardizedFileURL

print("Audio: \(wavURL.lastPathComponent)")
let audio: MLXArray
do {
    audio = try loadAudio(from: wavURL)
} catch {
    print("Failed to load audio: \(error)")
    exit(1)
}
print("Samples: \(audio.shape[0]) @ 16 kHz (\(String(format: "%.1f", Double(audio.shape[0]) / 16_000))s)")

print("\nLoading model (mlx-community/Voxtral-Mini-4B-Realtime-6bit)...")
let modelID = "mlx-community/Voxtral-Mini-4B-Realtime-2602-4bit"
let t0 = Date()
let model: VoxtralRealtimeModel
do {
    model = try await VoxtralRealtimeModel.fromPretrained(modelID)
} catch {
    print("Failed to load model: \(error)")
    exit(1)
}
print("Model loaded in \(String(format: "%.1f", -t0.timeIntervalSinceNow))s")

print("\nTranscribing...")
let t1 = Date()
let output = model.generate(audio: audio)
let elapsed = -t1.timeIntervalSinceNow

print("\n--- Result ---")
print(output.text)
print("\n--- Timing ---")
print(String(format: "Transcription : %.2fs", elapsed))
print(String(format: "Speed         : %.1f tok/s", output.generationTps))
print(String(format: "Tokens        : %d", output.generationTokens))
print(String(format: "Peak memory   : %.2f GB", output.peakMemoryUsage))
