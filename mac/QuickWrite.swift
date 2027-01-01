import AppKit

/// Everything this app assumes about how Claude's quick write behaves.
/// If a Claude update breaks something, the fix should belong here.
enum QuickWrite {
    static let claudeID = "com.anthropic.claudefordesktop"
    static let fnKey: Int64 = 63, capsKey: Int64 = 57
    static let ownEvent: Int64 = 0x51574846   // marks the events this app sends

    /// Quick write stops by itself at two minutes, so a stretch must be shorter than that.
    /// For testing: defaults write local.quick-write-handsfree stretchSeconds 15
    static let stretch: Double = {
        let s = UserDefaults.standard.double(forKey: "stretchSeconds")
        return s > 0 ? min(s, 110) : 110
    }()

    static var claudeOpen: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: claudeID).contains { !$0.isTerminated }
    }

    /// What to fix in Claude's settings, if anything. Claude's file also holds unrelated settings; those are ignored.
    static var setupProblem: String? {
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude_desktop_config.json")
        return (try? Data(contentsOf: file)).flatMap(Setup.problem)
    }

    /// The only sign that quick write is listening. Claude using the microphone for something else looks the same.
    static var micOn: Bool { isRecording(bundlePrefix: claudeID) }

    static var claudePID: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: claudeID).first { !$0.isTerminated }?.processIdentifier
    }

    /// The kind of window quick write shows its live words in. Nothing else in Claude uses it.
    static let panelSubrole = kAXSystemDialogSubrole

    static func isOwn(_ e: CGEvent) -> Bool { e.getIntegerValueField(.eventSourceUserData) == ownEvent }

    /// Quick write inserts text by sending Cmd+V from Claude's own process.
    static func isPaste(_ e: CGEvent) -> Bool {
        let pid = pid_t(e.getIntegerValueField(.eventSourceUnixProcessID))
        return pid > 0 && NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == claudeID
    }

    static func sendFn(down: Bool) {
        guard let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(fnKey), keyDown: down) else { return }
        e.type = .flagsChanged
        e.flags = down ? .maskSecondaryFn : []
        send(e)
    }

    /// Quick write checks four times a second whether Fn still looks held, and every key press resets that.
    /// A scroll of zero distance carrying the Fn flag sets it again without doing anything else.
    static func keepFnHeld() {
        guard !CGEventSource.flagsState(.combinedSessionState).contains(.maskSecondaryFn),
              let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 0, wheel2: 0, wheel3: 0)
        else { return }
        e.flags = .maskSecondaryFn
        send(e)
    }

    /// Quick write stops if any other modifier key changes, such as Cmd for Cmd+Tab or Shift for a capital.
    /// Labelled as Fn events, these still tell apps which modifiers are down. Caps Lock doesn't bother it.
    static func disguiseModifier(_ e: CGEvent) {
        e.flags.insert(.maskSecondaryFn)
        if e.getIntegerValueField(.keyboardEventKeycode) != capsKey { e.setIntegerValueField(.keyboardEventKeycode, value: fnKey) }
    }

    /// Goes straight to the app in front. Quick write would take a key press it can see as a reason to stop.
    static func paste() {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: down) else { return }   // V
            e.flags = .maskCommand
            e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
            e.postToPid(pid)
        }
    }

    static func send(_ e: CGEvent) {
        e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
        e.post(tap: .cgSessionEventTap)
    }
}
