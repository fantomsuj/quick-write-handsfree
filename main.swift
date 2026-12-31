import AppKit
import ApplicationServices

let claudeID = "com.anthropic.claudefordesktop"
// Quick write itself stops at two minutes, so dictation is restarted before that.
// For testing: defaults write local.quick-write-handsfree stretchSeconds 15
let stretchSeconds = UserDefaults.standard.double(forKey: "stretchSeconds")
let stretch = stretchSeconds > 0 ? min(stretchSeconds, 110) : 110
let fnKey: Int64 = 63, spaceKey: Int64 = 49, escKey: Int64 = 53, capsKey: Int64 = 57, vKey: CGKeyCode = 9
let ownEvent: Int64 = 0x51574846  // marks the events this app sends

final class App: NSObject, NSApplicationDelegate {
    var latch = Latch()
    var tap: CFMachPort?
    var relay: Relay?
    var ticker: Timer?
    var holder: Timer?
    var mouseTap: CFMachPort?

    // Text collected while locked. Delivered with the last stretch, or on its own if that one has no text.
    var pieces = Pieces()
    var deliverBy: Double?
    var clipboardCount = 0
    var lastInput: [String: Double] = [:]   // when each kind of input last happened, for the log
    var micOffAt = 0.0, collectedAt = 0.0, userCopiedAt = 0.0
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    func applicationDidFinishLaunching(_ n: Notification) {
        let menu = NSMenu()
        for s in ["Double-tap Fn, or hold Fn and press Space, to lock", "Press Fn once to finish, Fn+Esc to cancel"] {
            menu.addItem(withTitle: s, action: nil, keyEquivalent: "")
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        icon(.waiting)
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        if !AXIsProcessTrustedWithOptions([key: true] as CFDictionary) { log("waiting for Accessibility permission") }
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsLocked"), object: nil,
                                                            queue: .main) { _ in self.end("screen locked") }
        waitForPermission()
    }

    func waitForPermission() {
        if AXIsProcessTrusted() && startTap() { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.waitForPermission() }
    }

    func startTap() -> Bool {
        let types: [CGEventType] = [.flagsChanged, .keyDown, .keyUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                eventsOfInterest: mask,
                                callback: { _, type, event, _ in app.handle(type, event) }, userInfo: nil)
        guard let tap else { return false }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        // Off until dictation is locked, so the mouse is untouched the rest of the time.
        let mouse: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                                    .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel]
        mouseTap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                     eventsOfInterest: mouse.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) },
                                     callback: { _, type, event, _ in
                                         if app.relay?.wantsFn == true { event.flags.insert(.maskSecondaryFn) }
                                         if type == .leftMouseDown { app.lastInput["click"] = app.now }
                                         return Unmanaged.passUnretained(event)
                                     }, userInfo: nil)
        if let mouseTap {
            CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, mouseTap, 0), .commonModes)
            CGEvent.tapEnable(tap: mouseTap, enable: false)
        }
        icon(.ready)
        log("listening")
        return true
    }

    func handle(_ type: CGEventType, _ e: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(e)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            end("listener was paused by macOS")
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        if e.getIntegerValueField(.eventSourceUserData) == ownEvent { return pass }

        if type == .keyDown && e.flags.contains(.maskCommand) {
            if isFromClaude(e) { return paste(e) }
            if [7, 8].contains(e.getIntegerValueField(.keyboardEventKeycode)) { userCopiedAt = now }   // X and C
        }

        let key = e.getIntegerValueField(.keyboardEventKeycode)
        let was = latch.latched
        if was && type == .keyDown { lastInput["key"] = now }
        var verdict = Latch.Verdict.pass
        switch (type, key) {
        case (.flagsChanged, fnKey):
            verdict = e.flags.contains(.maskSecondaryFn)
                ? latch.fnDown(now, canLatch: claudeRunning) : latch.fnUp(now)
        case (.flagsChanged, _):
            // Quick write stops if any other modifier key changes, such as Cmd for Cmd+Tab or Shift for a capital.
            // Labelled as Fn events, these still tell apps which modifiers are down. Caps Lock doesn't bother it.
            if latch.latched {
                e.flags.insert(.maskSecondaryFn)
                if key != capsKey { e.setIntegerValueField(.keyboardEventKeycode, value: fnKey) }
                lastInput["modifier"] = now
            }
            latch.otherKeyDown()
        case (.keyDown, spaceKey):
            let others: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
            verdict = latch.spaceDown(canLatch: claudeRunning, otherModifiers: !e.flags.isDisjoint(with: others))
        case (.keyUp, spaceKey): verdict = latch.spaceUp()
        case (.keyDown, escKey) where latch.latched && !latch.fnHeld, (.keyUp, escKey) where latch.latched && !latch.fnHeld:
            // Quick write cancels on Esc, so hand a plain Esc straight to the app in front instead.
            if let front = NSWorkspace.shared.frontmostApplication, let copy = e.copy() {
                copy.postToPid(front.processIdentifier)
                verdict = .swallow
            }
        case (.keyDown, escKey) where latch.latched:
            // Fn+Esc: let quick write see Esc first, then the release.
            latch.otherKeyDown()
            DispatchQueue.main.async { self.end("cancelled") }
        case (.keyDown, _): latch.otherKeyDown()
        default: break
        }
        if was != latch.latched { changed(latch.latched ? "locked on" : "finished") }
        return verdict == .pass ? pass : nil
    }

    func end(_ why: String) {
        guard latch.latched else { return }
        if latch.cancel() { sendFn(down: false) }
        changed(why)
    }

    func sendFn(down: Bool) {
        guard let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(fnKey), keyDown: down) else { return }
        e.type = .flagsChanged
        e.flags = down ? .maskSecondaryFn : []
        e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
        e.post(tap: .cgSessionEventTap)
    }

    func changed(_ what: String) {
        ticker?.invalidate()
        holder?.invalidate()
        relay = nil
        deliverBy = nil
        if latch.latched {
            relay = Relay(at: now, stretch: stretch)
            clipboardCount = NSPasteboard.general.changeCount
            micOffAt = 0
            lastInput = [:]
            holder = repeating(0.01) { self.keepFnHeld() }
        } else if !pieces.isEmpty {
            if what == "finished" { deliverBy = now + 5 } else { saveToClipboard() }
        }
        if latch.latched || deliverBy != nil { ticker = repeating(0.1) { self.tick() } }
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: latch.latched) }
        icon(latch.latched ? .listening : .ready)
        log(what)
    }

    func repeating(_ interval: Double, _ block: @escaping () -> Void) -> Timer {
        let t = Timer(timeInterval: interval, repeats: true) { _ in block() }
        RunLoop.main.add(t, forMode: .common)   // keeps running while the menu is open
        return t
    }

    /// Quick write checks four times a second whether Fn still looks held, and every key press resets that.
    /// A scroll of zero distance carrying the Fn flag sets it again without doing anything else.
    func keepFnHeld() {
        guard relay?.wantsFn == true, !CGEventSource.flagsState(.combinedSessionState).contains(.maskSecondaryFn),
              let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 0, wheel2: 0, wheel3: 0)
        else { return }
        e.flags = .maskSecondaryFn
        e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
        e.post(tap: .cgSessionEventTap)
    }

    func isFromClaude(_ e: CGEvent) -> Bool {
        let pid = pid_t(e.getIntegerValueField(.eventSourceUnixProcessID))
        return pid > 0 && NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == claudeID
    }

    /// Quick write is pasting a stretch. Hold it back while locked; add what was held back once finished.
    func paste(_ e: CGEvent) -> Unmanaged<CGEvent>? {
        guard latch.latched || !pieces.isEmpty else { return Unmanaged.passUnretained(e) }
        pieces.add(NSPasteboard.general.string(forType: .string))
        collectedAt = now
        if latch.latched { log("collected"); return nil }
        saveToClipboard()
        deliverBy = nil
        log("delivered")
        return Unmanaged.passUnretained(e)
    }

    /// With no text field active, quick write copies a stretch instead of pasting it.
    func collectCopied() {
        let board = NSPasteboard.general
        guard board.changeCount != clipboardCount else { return }
        clipboardCount = board.changeCount
        let types = board.types?.map(\.rawValue) ?? []
        guard now - micOffAt < 3, now - collectedAt > 3, now - userCopiedAt > 1,
              !types.contains("org.nspasteboard.TransientType"), !types.contains("org.nspasteboard.ConcealedType") else { return }
        pieces.add(board.string(forType: .string))
        collectedAt = now
        log("collected a copy")
        if deliverBy != nil { saveToClipboard(); deliverBy = nil }
    }

    func saveToClipboard() {
        guard !pieces.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pieces.take(), forType: .string)
        clipboardCount = NSPasteboard.general.changeCount
    }

    func sendPaste() {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: nil, virtualKey: vKey, keyDown: down) else { return }
            e.flags = .maskCommand
            e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
            e.post(tap: .cgSessionEventTap)
        }
    }

    func tick() {
        let micOn = isRecording(bundlePrefix: claudeID)
        if !micOn { micOffAt = now }
        collectCopied()
        if !latch.latched {
            // The last stretch had no text of its own, so deliver what was held back.
            if let by = deliverBy, now >= by { deliverBy = nil; saveToClipboard(); sendPaste(); log("delivered late") }
            if deliverBy == nil { ticker?.invalidate() }
            return
        }
        switch relay?.tick(now, micOn: micOn) {
        case .release:
            let recent = lastInput.filter { now - $0.value < 3 }.sorted { $0.value > $1.value }
                .map { "\($0.key) \(String(format: "%.1f", now - $0.value))s ago" }
            log("restarting" + (relay?.phase == .stopping ? " on schedule" : ", stopped early; " + (recent.isEmpty ? "no recent input" : recent.joined(separator: ", "))))
            sendFn(down: false)
        case .press: sendFn(down: true)
        case .giveUp: end("quick write would not restart"); NSSound.beep()
        default: break
        }
    }

    func applicationWillTerminate(_ n: Notification) { end("quit") }

    var now: Double { ProcessInfo.processInfo.systemUptime }
    var claudeRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: claudeID).isEmpty }
    func icon(_ glyph: Glyph) {
        item.button?.image = glyph.image
        item.button?.setAccessibilityLabel("Quick write hands-free, \(glyph)")
    }
}

/// Records lock, unlock and restarts, and how recently a key, modifier or click happened. Never which key.
func log(_ s: String) {
    let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/quick-write-handsfree.log")
    let line = Data("\(Date().formatted(.iso8601)) \(s)\n".utf8)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line); try? h.close() }
    else { try? line.write(to: url) }
}

let app = App()
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.delegate = app
NSApplication.shared.run()
