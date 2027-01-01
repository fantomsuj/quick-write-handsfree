import AppKit

/// A small panel shown while dictation is locked on: how long you've been heard, and that Esc cancels.
/// It never takes focus, and clicks go through it.
final class TimerPanel {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let stack: NSStackView

    init() {
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)   // digits keep their width as time passes
        stack = NSStackView(views: [icon, label, Self.keycap("esc")])
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 10)

        let back = NSVisualEffectView()
        back.material = .popover
        back.state = .active
        back.wantsLayer = true
        back.layer?.cornerRadius = 12
        back.layer?.masksToBounds = true
        stack.autoresizingMask = [.width, .height]
        back.addSubview(stack)

        panel.contentView = back
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    func show(_ text: String, _ glyph: Glyph) {
        guard !panel.isVisible || label.stringValue != text else { return }
        label.stringValue = text
        icon.image = glyph.image
        let size = stack.fittingSize
        // Stays on the screen it opened on.
        let screen = panel.isVisible ? panel.screen : NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrame(NSRect(x: area.midX - size.width / 2, y: area.maxY - size.height - 8, width: size.width, height: size.height), display: true)
        stack.frame = NSRect(origin: .zero, size: size)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }

    private static func keycap(_ key: String) -> NSView {
        let text = NSTextField(labelWithString: key)
        text.font = .systemFont(ofSize: 11, weight: .medium)
        text.textColor = .secondaryLabelColor
        text.setAccessibilityLabel("Press Escape to cancel")
        let cap = NSBox()
        cap.boxType = .custom
        cap.cornerRadius = 4
        cap.borderColor = .tertiaryLabelColor
        cap.contentViewMargins = NSSize(width: 5, height: 1)
        cap.contentView = text
        text.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: cap.leadingAnchor, constant: 6),
            text.trailingAnchor.constraint(equalTo: cap.trailingAnchor, constant: -6),
            text.topAnchor.constraint(equalTo: cap.topAnchor, constant: 2),
            text.bottomAnchor.constraint(equalTo: cap.bottomAnchor, constant: -2),
        ])
        return cap
    }
}
