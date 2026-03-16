import AppKit

// MARK: - PreferencesWindowController

public final class PreferencesWindowController: NSWindowController {
    public static weak var shared: PreferencesWindowController?

    private var soundsSwitch: NSSwitch!
    private var hudSwitch: NSSwitch!
    private var loginSwitch: NSSwitch!

    public static func showPreferences() {
        if let existing = shared {
            existing.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let wc = PreferencesWindowController()
        shared = wc
        wc.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "VoxtralPTT Preferences"
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)

        setupContent()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Layout

    private func setupContent() {
        guard let contentView = window?.contentView else { return }

        // FEEDBACK section label
        let feedbackLabel = sectionLabel("FEEDBACK")

        // Sounds row
        let soundsLabel = rowLabel("Sound effects")
        soundsSwitch = NSSwitch()
        soundsSwitch.state = Preferences.soundsEnabled ? .on : .off
        soundsSwitch.target = self
        soundsSwitch.action = #selector(soundsToggled)

        let soundsRow = hstack([soundsLabel, NSView(), soundsSwitch])

        // HUD row
        let hudLabel = rowLabel("Show recording overlay")
        hudSwitch = NSSwitch()
        hudSwitch.state = Preferences.hudEnabled ? .on : .off
        hudSwitch.target = self
        hudSwitch.action = #selector(hudToggled)

        let hudRow = hstack([hudLabel, NSView(), hudSwitch])

        // SYSTEM section
        let systemLabel = sectionLabel("SYSTEM")

        let loginLabel = rowLabel("Launch at login")
        loginSwitch = NSSwitch()
        loginSwitch.state = Preferences.launchAtLogin ? .on : .off
        loginSwitch.target = self
        loginSwitch.action = #selector(loginToggled)

        let loginRow = hstack([loginLabel, NSView(), loginSwitch])

        // ABOUT section
        let aboutLabel = sectionLabel("ABOUT")
        let versionLabel = NSTextField(labelWithString: "Version 1.0.0 (Phase 2)")
        versionLabel.font = NSFont.systemFont(ofSize: 12)
        versionLabel.textColor = .secondaryLabelColor

        // Main stack
        let stack = NSStackView(views: [
            feedbackLabel,
            soundsRow,
            hudRow,
            spacer(height: 8),
            systemLabel,
            loginRow,
            spacer(height: 8),
            aboutLabel,
            versionLabel,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
        ])
    }

    // MARK: Actions

    @objc private func soundsToggled(_ sender: NSSwitch) {
        Preferences.soundsEnabled = sender.state == .on
    }

    @objc private func hudToggled(_ sender: NSSwitch) {
        Preferences.hudEnabled = sender.state == .on
    }

    @objc private func loginToggled(_ sender: NSSwitch) {
        Preferences.launchAtLogin = sender.state == .on
        // Sync back in case SMAppService rejected the change
        sender.state = Preferences.launchAtLogin ? .on : .off
    }

    // MARK: Helpers

    private func sectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func rowLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 13)
        label.textColor = .labelColor
        return label
    }

    private func hstack(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        // Make plain NSView spacers expand
        for view in views where type(of: view) == NSView.self {
            view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        }
        return stack
    }

    private func spacer(height: CGFloat) -> NSView {
        let v = NSView()
        v.heightAnchor.constraint(equalToConstant: height).isActive = true
        return v
    }
}
