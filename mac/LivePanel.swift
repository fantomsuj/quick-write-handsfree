import AppKit
import ApplicationServices

/// Reads the words quick write shows while you talk, through the same Accessibility permission used for Fn.
/// Runs off the main thread: a slow answer from Claude must never hold up the keyboard.
final class LivePanel {
    struct Look { var words: String?; var showing = false }   // showing: the panel is up, listening or finishing

    private let queue = DispatchQueue(label: "live-panel", qos: .userInitiated)
    private var busy = false

    /// Calls back on the main thread. Skips a turn if the last look hasn't come back.
    func look(_ done: @escaping (Look) -> Void) {
        guard !busy, let pid = QuickWrite.claudePID else { return }
        busy = true
        queue.async {
            let look = Self.read(pid)
            DispatchQueue.main.async { self.busy = false; done(look) }
        }
    }

    private static func read(_ pid: pid_t) -> Look {
        let claude = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(claude, 0.25)
        var look = Look()
        for window in children(claude, kAXWindowsAttribute) where string(window, kAXSubroleAttribute) == QuickWrite.panelSubrole {
            for group in children(window, kAXChildrenAttribute) {
                let items = children(group, kAXChildrenAttribute)
                if !items.isEmpty { look.showing = true }
                for item in items where look.words == nil && string(item, kAXRoleAttribute) == kAXStaticTextRole {
                    look.words = string(item, kAXValueAttribute)
                }
            }
        }
        return look
    }

    private static func value(_ e: AXUIElement, _ name: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
    }
    private static func string(_ e: AXUIElement, _ name: String) -> String? { value(e, name) as? String }
    private static func children(_ e: AXUIElement, _ name: String) -> [AXUIElement] { value(e, name) as? [AXUIElement] ?? [] }
}
