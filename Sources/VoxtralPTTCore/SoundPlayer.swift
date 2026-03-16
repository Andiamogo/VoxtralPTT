import AppKit

// MARK: - SoundPlayer

public enum SoundPlayer {
    /// Light tap — played when recording starts.
    public static func playRecordStart() {
        guard Preferences.soundsEnabled else { return }
        NSSound(named: "Tink")?.play()
    }

    /// Soft pop — played when transcription is received.
    public static func playRecordStop() {
        guard Preferences.soundsEnabled else { return }
        NSSound(named: "Pop")?.play()
    }

    /// Error tone — played on bridge error.
    public static func playError() {
        guard Preferences.soundsEnabled else { return }
        NSSound(named: "Funk")?.play()
    }
}
