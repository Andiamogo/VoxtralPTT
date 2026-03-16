import Cocoa

// MARK: - AppDelegate

public class AppDelegate: NSObject, NSApplicationDelegate, STTBridgeDelegate {
    private var statusItem: NSStatusItem!
    private var engine: MLXEngine!
    private var state: AppState = .loading
    private var isRecording = false
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var pulseTimer: Timer?
    private var loadingTimeoutWork: DispatchWorkItem?
    private var restartAttempts = 0
    let maxRestartAttempts = 5
    private var transcriptionTimeoutWork: DispatchWorkItem?
    private var recordingStartTime: Date?
    private let maxRecordingDuration: TimeInterval = 120
    let transcriptionTimeout: TimeInterval = 30

    // MARK: Lifecycle

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Single-instance guard via PID lock file.
        // Works for both .app bundles and `xcrun swift run`.
        let lockURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("voxtral-ptt.lock")
        let myPID = ProcessInfo.processInfo.processIdentifier
        if let existing = try? String(contentsOf: lockURL, encoding: .utf8),
           let pid = Int32(existing.trimmingCharacters(in: .whitespacesAndNewlines)),
           pid != myPID,
           kill(pid, 0) == 0 {            // A process with that PID is still alive
            logBridge.warning("Another instance (PID \(pid)) is already running — quitting")
            NSApp.terminate(nil)
            return
        }
        try? String(myPID).write(to: lockURL, atomically: true, encoding: .utf8)

        NSApp.setActivationPolicy(.accessory)
        setupStatusItem()
        OnboardingWindowController.showIfNeeded {
            self.setupEngine()
            self.setupHotkey()
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        if let gm = globalMonitor { NSEvent.removeMonitor(gm) }
        if let lm = localMonitor { NSEvent.removeMonitor(lm) }
        engine?.stop()
    }

    // MARK: Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateIcon()

        let menu = NSMenu()

        let statusMenuItem = NSMenuItem(
            title: "Loading model\u{2026}", action: nil, keyEquivalent: ""
        )
        statusMenuItem.tag = 100
        menu.addItem(statusMenuItem)

        menu.addItem(NSMenuItem.separator())

        let prefsItem = NSMenuItem(
            title: "Preferences\u{2026}", action: #selector(openPreferences), keyEquivalent: ","
        )
        prefsItem.tag = 200
        menu.addItem(prefsItem)

        menu.addItem(NSMenuItem.separator())

        let hotkeyHint = NSMenuItem(
            title: "Hold Right \u{2325} to record", action: nil, keyEquivalent: ""
        )
        hotkeyHint.isEnabled = false
        menu.addItem(hotkeyHint)

        menu.addItem(NSMenuItem.separator())

        menu.addItem(
            NSMenuItem(title: "Quit VoxtralPTT", action: #selector(quit), keyEquivalent: "q")
        )

        statusItem.menu = menu
    }

    private func updateIcon() {
        pulseTimer?.invalidate()
        pulseTimer = nil

        if state == .recording {
            // Pulse between filled and outline to signal active recording
            var filled = true
            pulseTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
                let name = filled ? "mic.circle.fill" : "mic.circle"
                self?.statusItem.button?.image = NSImage(
                    systemSymbolName: name, accessibilityDescription: "VoxtralPTT"
                )
                filled.toggle()
            }
            pulseTimer?.fire()
            return
        }

        let symbolName: String
        switch state {
        case .loading:      symbolName = "ellipsis.circle"
        case .ready:        symbolName = "mic.circle"
        case .recording:    symbolName = "mic.circle.fill" // unreachable, handled above
        case .transcribing: symbolName = "text.bubble"
        }
        statusItem.button?.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "VoxtralPTT"
        )
    }

    private func updateStatus(_ text: String) {
        if let item = statusItem.menu?.item(withTag: 100) {
            item.title = text
        }
    }

    // MARK: Engine

    private func setupEngine() {
        engine = MLXEngine()
        engine.delegate = self
        engine.start()
        scheduleLoadingTimeout()
    }

    /// Exponential backoff: 1, 2, 4, 8, 16, capped at 30 seconds.
    /// Kept for test compatibility (CrashRecoveryTests).
    static func backoffDelay(attempt: Int) -> Double {
        return min(Double(1 << (attempt - 1)), 30.0)
    }

    private func scheduleLoadingTimeout() {
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.state == .loading else { return }
            logBridge.error("Model loading timed out after 60s")
            self.updateStatus("Model loading timed out — check logs")
        }
        loadingTimeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 60, execute: work)
    }

    // MARK: Global Hotkey

    private func setupHotkey() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) {
            [weak self] event in
            self?.handleFlagsChanged(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) {
            [weak self] event in
            self?.handleFlagsChanged(event)
            return event
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        guard event.keyCode == 61 else { return }

        let optionPressed = event.modifierFlags.contains(.option)

        if optionPressed && !isRecording && state == .ready {
            logHotkey.debug("Right ⌥ pressed — starting recording")
            isRecording = true
            recordingStartTime = Date()
            engine.send("START")

            DispatchQueue.main.asyncAfter(deadline: .now() + maxRecordingDuration) { [weak self] in
                guard let self, self.isRecording else { return }
                logHotkey.warning("Max recording duration reached — auto-stopping")
                self.isRecording = false
                self.engine.send("STOP")
            }
        } else if !optionPressed && isRecording {
            logHotkey.debug("Right ⌥ released — stopping recording")
            isRecording = false
            recordingStartTime = nil
            Benchmark.shared.didSendStop()
            engine.send("STOP")
        }
    }

    // MARK: Paste

    private func pasteText(_ text: String) {
        logPaste.info("Pasting \(text.count, privacy: .public) chars")
        let pasteboard = NSPasteboard.general
        let previousContents = pasteboard.string(forType: .string)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        let source = CGEventSource(stateID: .hidSystemState)
        let vKeyCode: CGKeyCode = 0x09

        guard let keyDown = CGEvent(keyboardEventSource: source,
                                     virtualKey: vKeyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source,
                                   virtualKey: vKeyCode, keyDown: false) else {
            logPaste.error("Failed to create CGEvent for paste")
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            pasteboard.clearContents()
            if let prev = previousContents {
                pasteboard.setString(prev, forType: .string)
            }
        }
    }

    // MARK: STTBridgeDelegate

    public func bridgeDidBecomeReady() {
        loadingTimeoutWork?.cancel()
        loadingTimeoutWork = nil
        restartAttempts = 0
        logBridge.info("Bridge ready")
        state = .ready
        updateIcon()
        updateStatus("Ready \u{2014} hold Right \u{2325} to record")
        FloatingHUD.shared.hide()
    }

    public func bridgeDidStartRecording() {
        Benchmark.shared.didStartRecording()
        state = .recording
        updateIcon()
        updateStatus("Recording\u{2026}")
        SoundPlayer.playRecordStart()
        FloatingHUD.shared.show(for: .recording)
    }

    public func bridgeDidStartTranscribing() {
        Benchmark.shared.didReceiveTranscribing()
        state = .transcribing
        updateIcon()
        updateStatus("Transcribing\u{2026}")
        FloatingHUD.shared.show(for: .transcribing)

        let work = DispatchWorkItem { [weak self] in
            guard let self, self.state == .transcribing else { return }
            logBridge.error("Transcription timed out after \(self.transcriptionTimeout, format: .fixed(precision: 0))s")
            self.state = .ready
            self.updateIcon()
            self.updateStatus("Error: transcription timed out")
        }
        transcriptionTimeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + transcriptionTimeout, execute: work)
    }

    public func bridgeDidReceiveTranscription(_ text: String) {
        transcriptionTimeoutWork?.cancel()
        transcriptionTimeoutWork = nil
        let summary = Benchmark.shared.didReceiveText(charCount: text.count)
        logBridge.info("Transcription received: \(text.count, privacy: .public) chars")
        state = .ready
        updateIcon()
        let statusText = summary.isEmpty
            ? "Ready \u{2014} hold Right \u{2325} to record"
            : "Ready \u{2014} \(summary)"
        updateStatus(statusText)
        SoundPlayer.playRecordStop()
        FloatingHUD.shared.hide()
        pasteText(text)
    }

    public func bridgeDidEncounterError(_ message: String) {
        transcriptionTimeoutWork?.cancel()
        transcriptionTimeoutWork = nil
        Benchmark.shared.didEncounterError()
        logBridge.error("Bridge error: \(message, privacy: .public)")
        state = .ready
        updateIcon()
        updateStatus("Error: \(message)")
        SoundPlayer.playError()
        FloatingHUD.shared.hide()
    }

    // MARK: Actions

    @objc private func openPreferences() {
        PreferencesWindowController.showPreferences()
    }

    @objc private func quit() {
        engine?.stop()
        NSApp.terminate(nil)
    }
}
