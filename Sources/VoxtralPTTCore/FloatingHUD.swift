import AppKit

// MARK: - FloatingHUD

public final class FloatingHUD {
    public static let shared = FloatingHUD()

    private var panel: NSPanel?
    private var imageView: NSImageView?
    private var label: NSTextField?

    private init() {}

    // MARK: Public API

    public func show(for state: AppState) {
        guard Preferences.hudEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            self?.setupWindowIfNeeded()
            self?.update(for: state)
            self?.fadeIn()
        }
    }

    public func hide() {
        DispatchQueue.main.async { [weak self] in
            self?.fadeOut()
        }
    }

    // MARK: Private

    private func setupWindowIfNeeded() {
        guard panel == nil else { return }

        let size = NSSize(width: 200, height: 50)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 12
        effect.layer?.masksToBounds = true
        panel.contentView = effect

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyDown
        effect.addSubview(imageView)

        let label = NSTextField(labelWithString: "")
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        label.textColor = .labelColor
        label.alignment = .left
        effect.addSubview(label)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 14),
            imageView.centerYAnchor.constraint(equalTo: effect.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 18),
            imageView.heightAnchor.constraint(equalToConstant: 18),

            label.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: effect.centerYAnchor),
        ])

        self.panel = panel
        self.imageView = imageView
        self.label = label

        position()
    }

    private func update(for state: AppState) {
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        switch state {
        case .recording:
            let img = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
            imageView?.image = img
            imageView?.contentTintColor = .systemRed
            label?.stringValue = "Recording\u{2026}"
        case .transcribing:
            let img = NSImage(systemSymbolName: "ellipsis", accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
            imageView?.image = img
            imageView?.contentTintColor = .labelColor
            label?.stringValue = "Transcribing\u{2026}"
        default:
            break
        }
    }

    private func position() {
        guard let panel, let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let x = screenFrame.midX - panel.frame.width / 2
        let y = screenFrame.minY + 80
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func fadeIn() {
        guard let panel else { return }
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFront(nil)
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 1
        }
    }

    private func fadeOut() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }
}
