import AppKit

/// A small panel with the status and a Stop button, shown while dictation is locked on.
/// It never takes focus, so the text still goes where you were typing.
final class StopPanel {
    private final class Button: NSButton {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let label = NSTextField(labelWithString: "")
    private let stack: NSStackView
    private let onStop: () -> Void

    init(onStop: @escaping () -> Void) {
        self.onStop = onStop
        let button = Button(title: "Stop", target: nil, action: #selector(pressed))
        button.bezelStyle = .rounded
        button.setAccessibilityLabel("Stop dictation and insert the text")
        stack = NSStackView(views: [label, button])
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 10)
        button.target = self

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
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    func show(_ text: String) {
        label.stringValue = text
        let size = stack.fittingSize
        // Stays on the screen it opened on.
        let screen = panel.isVisible ? panel.screen : NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrame(NSRect(x: area.midX - size.width / 2, y: area.maxY - size.height - 8, width: size.width, height: size.height), display: true)
        stack.frame = NSRect(origin: .zero, size: size)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }

    @objc private func pressed() { onStop() }
}
