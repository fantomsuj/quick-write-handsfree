import AppKit

/// A small panel shown while dictation is locked on: how long you've been heard, what happened to your words,
/// and which keys finish and cancel.
/// It never takes focus, and clicks go through it.
final class TimerPanel {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")
    private let hints: NSStackView
    private let stack: NSStackView

    init() {
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)   // digits keep their width as time passes
        note.font = .systemFont(ofSize: 12)   // full contrast: it's about your words, while the keys are only a reminder
        hints = NSStackView(views: [Self.keycap("fn"), Self.word("finish"), Self.keycap("esc"), Self.word("cancel")])
        hints.spacing = 5
        hints.setCustomSpacing(10, after: hints.views[1])
        stack = NSStackView(views: [icon, label, note, hints])
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)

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

    func show(_ text: String, _ glyph: Glyph, note extra: String?, hints showHints: Bool) {
        guard !panel.isVisible || label.stringValue != text || note.stringValue != extra ?? "" || hints.isHidden == showHints else { return }
        if let extra, extra != note.stringValue { Self.announce(extra) }
        if !showHints && label.stringValue != text { Self.announce(text) }
        label.stringValue = text
        note.stringValue = extra ?? ""
        note.isHidden = extra == nil
        hints.isHidden = !showHints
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

    /// For VoiceOver, since the panel never takes focus.
    private static func announce(_ text: String) {
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }

    private static func word(_ text: String) -> NSView {
        let t = NSTextField(labelWithString: text)
        t.font = .systemFont(ofSize: 12)
        t.textColor = .secondaryLabelColor
        return t
    }

    private static func keycap(_ key: String) -> NSView {
        let text = NSTextField(labelWithString: key)
        text.font = .systemFont(ofSize: 11, weight: .medium)
        text.textColor = .secondaryLabelColor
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
