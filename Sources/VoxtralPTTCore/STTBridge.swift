import Foundation

// MARK: - STTBridgeDelegate

public protocol STTBridgeDelegate: AnyObject {
    func bridgeDidBecomeReady()
    func bridgeDidStartRecording()
    func bridgeDidStartTranscribing()
    func bridgeDidReceiveTranscription(_ text: String)
    func bridgeDidEncounterError(_ message: String)
}
