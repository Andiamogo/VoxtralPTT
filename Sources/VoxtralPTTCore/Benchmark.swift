import Foundation

// MARK: - Benchmark

/// Tracks per-transcription timing. All methods must be called on the main thread.
final class Benchmark {
    static let shared = Benchmark()
    private init() {}

    private var recordingStart: Date?
    private var stopSent: Date?
    private var transcribingReceived: Date?

    // MARK: Events

    func didStartRecording() {
        recordingStart = Date()
    }

    func didSendStop() {
        stopSent = Date()
    }

    func didReceiveTranscribing() {
        transcribingReceived = Date()
    }

    /// Returns a short summary string suitable for display in the status menu.
    func didReceiveText(charCount: Int) -> String {
        let now = Date()
        var lines: [String] = ["[Benchmark]"]
        var summary = ""

        if let rs = recordingStart, let ss = stopSent {
            let audioDuration = ss.timeIntervalSince(rs)
            lines.append(String(format: "  audio duration     : %.2f s", audioDuration))

            if let tr = transcribingReceived {
                let stopToTranscribing = tr.timeIntervalSince(ss)
                let transcriptionTime = now.timeIntervalSince(tr)
                let totalTurnaround = now.timeIntervalSince(ss)
                let rtf = audioDuration > 0 ? transcriptionTime / audioDuration : 0

                lines.append(String(format: "  STOP→TRANSCRIBING  : %.0f ms", stopToTranscribing * 1000))
                lines.append(String(format: "  transcription time : %.0f ms", transcriptionTime * 1000))
                lines.append(String(format: "  real-time factor   : %.2fx", rtf))
                lines.append(String(format: "  total turnaround   : %.0f ms", totalTurnaround * 1000))

                summary = String(format: "%.1f s audio \u{2014} %.0f ms", audioDuration, totalTurnaround * 1000)
            }
        }

        lines.append(String(format: "  output             : %d chars", charCount))
        logBridge.info("\(lines.joined(separator: "\n"), privacy: .public)")
        reset()
        return summary
    }

    func didEncounterError() {
        reset()
    }

    // MARK: Private

    private func reset() {
        recordingStart = nil
        stopSent = nil
        transcribingReceived = nil
    }
}
