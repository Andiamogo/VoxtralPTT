import Cocoa
import AVFoundation

// MARK: - OnboardingWindowController

public final class OnboardingWindowController: NSWindowController {

    // MARK: - Step

    private enum Step { case welcome, microphone, accessibility, done }

    // MARK: - State

    private var step: Step = .welcome
    private var completion: (() -> Void)?
    private var axPollTimer: Timer?
    private var activationObserver: Any?

    // Retained because NSWindow.windowController is weak.
    private static var current: OnboardingWindowController?

    // MARK: - UI

    private let container   = NSView()
    private let iconView    = NSImageView()
    private let titleLabel  = NSTextField(labelWithString: "")
    private let bodyLabel   = NSTextField(wrappingLabelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let actionButton = NSButton()

    // MARK: - Public API

    public static func showIfNeeded(then completion: @escaping () -> Void) {
        guard !allPermissionsGranted() else { completion(); return }
        NSApp.setActivationPolicy(.regular)
        let wc = OnboardingWindowController(completion: completion)
        current = wc
        wc.showWindow(nil)
        wc.window?.center()
        wc.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public static func allPermissionsGranted() -> Bool { micGranted() && axGranted() }

    // MARK: - Permission checks

    static func micGranted() -> Bool {
        AVAudioApplication.shared.recordPermission == .granted
    }

    static func axGranted() -> Bool { AXIsProcessTrusted() }

    // MARK: - Init

    private init(completion: @escaping () -> Void) {
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 460),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        w.title = "VoxtralPTT — Setup"
        w.isReleasedWhenClosed = false
        self.completion = completion
        super.init(window: w)
        buildLayout()
        observeActivation()

        // Pick the right starting screen
        if Self.micGranted() {
            transition(to: .accessibility, animated: false)
        } else {
            transition(to: .welcome, animated: false)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit {
        axPollTimer?.invalidate()
        if let obs = activationObserver { NotificationCenter.default.removeObserver(obs) }
    }

    // MARK: - Layout

    private func buildLayout() {
        guard let cv = window?.contentView else { return }

        container.translatesAutoresizingMaskIntoConstraints = false
        cv.addSubview(container)

        for sub in [iconView, titleLabel, bodyLabel, statusLabel, actionButton] as [NSView] {
            sub.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(sub)
        }

        titleLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        titleLabel.alignment = .center

        bodyLabel.font = .systemFont(ofSize: 13)
        bodyLabel.textColor = .secondaryLabelColor
        bodyLabel.alignment = .center

        statusLabel.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        statusLabel.alignment = .center

        actionButton.bezelStyle = .rounded
        actionButton.keyEquivalent = "\r"
        actionButton.target = self
        actionButton.action = #selector(actionTapped)

        iconView.imageScaling = .scaleProportionallyDown

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: cv.topAnchor),
            container.bottomAnchor.constraint(equalTo: cv.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: cv.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: cv.trailingAnchor),

            iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            iconView.topAnchor.constraint(equalTo: container.topAnchor, constant: 44),
            iconView.widthAnchor.constraint(equalToConstant: 96),
            iconView.heightAnchor.constraint(equalToConstant: 96),

            titleLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),

            bodyLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            bodyLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 36),
            bodyLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -36),

            statusLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            statusLabel.topAnchor.constraint(equalTo: bodyLabel.bottomAnchor, constant: 20),
            statusLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),

            actionButton.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            actionButton.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -36),
            actionButton.widthAnchor.constraint(equalToConstant: 200),
        ])
    }

    // MARK: - Step transitions

    private func transition(to newStep: Step, animated: Bool = true) {
        axPollTimer?.invalidate()
        axPollTimer = nil
        step = newStep

        let apply = { [weak self] in self?.applyStep(newStep) }

        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.15
                container.animator().alphaValue = 0
            }) {
                apply()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.15
                    self.container.animator().alphaValue = 1
                }
            }
        } else {
            apply()
        }
    }

    private func applyStep(_ s: Step) {
        switch s {
        case .welcome:
            setIcon(appIcon())
            titleLabel.stringValue = "Welcome to VoxtralPTT"
            bodyLabel.stringValue = "Before we start, VoxtralPTT needs two permissions: microphone access to record your voice, and accessibility access to paste transcribed text."
            statusLabel.stringValue = ""
            actionButton.title = "Set Up \u{2192}"
            actionButton.isEnabled = true

        case .microphone:
            setIcon(symbol("mic.circle", color: .systemBlue))
            titleLabel.stringValue = "Microphone Access"
            bodyLabel.stringValue = "Required to capture your voice when you hold Right \u{2325}."
            if Self.micGranted() {
                setStatus("✓ Already granted", color: .systemGreen)
                actionButton.title = "Continue \u{2192}"
            } else {
                statusLabel.stringValue = ""
                actionButton.title = "Grant Access"
            }
            actionButton.isEnabled = true

        case .accessibility:
            setIcon(symbol("keyboard", color: .systemPurple))
            titleLabel.stringValue = "Accessibility Access"
            bodyLabel.stringValue = "Required to paste text into any app.\n\nEnable VoxtralPTT in:\nSystem Settings → Privacy & Security → Accessibility"
            if Self.axGranted() {
                setStatus("✓ Already granted", color: .systemGreen)
                actionButton.title = "Continue \u{2192}"
                actionButton.isEnabled = true
            } else {
                setStatus("Waiting for permission\u{2026}", color: .secondaryLabelColor)
                actionButton.title = "Open System Settings"
                actionButton.isEnabled = true
                startPollingAX()
            }

        case .done:
            setIcon(symbol("checkmark.circle.fill", color: .systemGreen))
            titleLabel.stringValue = "All Set!"
            bodyLabel.stringValue = "VoxtralPTT is ready.\n\nHold Right \u{2325} to record — release to transcribe and paste."
            statusLabel.stringValue = ""
            actionButton.title = "Launch \u{2192}"
            actionButton.isEnabled = true
        }
    }

    // MARK: - AX polling

    private func startPollingAX() {
        axPollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, Self.axGranted() else { return }
            self.axPollTimer?.invalidate()
            self.axPollTimer = nil
            DispatchQueue.main.async {
                self.setStatus("✓ Granted", color: .systemGreen)
                self.actionButton.title = "Continue \u{2192}"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self.transition(to: .done)
                }
            }
        }
    }

    // MARK: - Activation observer

    private func observeActivation() {
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            switch self.step {
            case .microphone where Self.micGranted():
                self.transition(to: .accessibility)
            case .accessibility where Self.axGranted():
                self.transition(to: .done)
            default:
                break
            }
        }
    }

    // MARK: - Button action

    @objc private func actionTapped() {
        switch step {
        case .welcome:
            transition(to: Self.micGranted() ? .accessibility : .microphone)

        case .microphone:
            if Self.micGranted() { transition(to: .accessibility); return }
            switch AVAudioApplication.shared.recordPermission {
            case .undetermined:
                actionButton.isEnabled = false
                AVAudioApplication.requestRecordPermission { [weak self] granted in
                    DispatchQueue.main.async {
                        self?.actionButton.isEnabled = true
                        if granted {
                            self?.transition(to: .accessibility)
                        } else {
                            self?.setStatus("Denied — open System Settings to enable.", color: .systemOrange)
                            self?.actionButton.title = "Open System Settings"
                            self?.actionButton.action = #selector(self?.openMicSettings)
                        }
                    }
                }
            case .denied:
                openMicSettings()
            default:
                transition(to: .accessibility)
            }

        case .accessibility:
            if Self.axGranted() { transition(to: .done); return }
            // Show system prompt first
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
            AXIsProcessTrustedWithOptions(opts)
            // Open System Settings as fallback after a brief delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                NSWorkspace.shared.open(
                    URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                )
            }

        case .done:
            finish()
        }
    }

    @objc private func openMicSettings() {
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!
        )
    }

    private func finish() {
        axPollTimer?.invalidate()
        window?.close()
        NSApp.setActivationPolicy(.accessory)
        let cb = completion
        completion = nil
        Self.current = nil
        cb?()
    }

    // MARK: - Helpers

    private func setStatus(_ text: String, color: NSColor) {
        statusLabel.stringValue = text
        statusLabel.textColor = color
    }

    private func setIcon(_ image: NSImage?) {
        iconView.image = image
        iconView.contentTintColor = nil
    }

    private func symbol(_ name: String, color: NSColor) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: 56, weight: .thin)
        let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
        iconView.contentTintColor = color
        return img
    }

    private func appIcon() -> NSImage? {
        let img = NSImage(named: NSImage.applicationIconName)
        iconView.contentTintColor = nil
        return img
    }
}
