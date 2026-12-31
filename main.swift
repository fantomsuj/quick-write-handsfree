import AppKit
import ApplicationServices

let claudeID = "com.anthropic.claudefordesktop"
// Quick write itself stops at two minutes, so dictation is restarted before that.
// For testing: defaults write local.quick-write-handsfree stretchSeconds 15
let stretchSeconds = UserDefaults.standard.double(forKey: "stretchSeconds")
let stretch = stretchSeconds > 0 ? min(stretchSeconds, 110) : 110
let fnKey: Int64 = 63, spaceKey: Int64 = 49, escKey: Int64 = 53
let ownEvent: Int64 = 0x51574846  // marks the events this app sends

final class App: NSObject, NSApplicationDelegate {
    var latch = Latch()
    var tap: CFMachPort?
    var relay: Relay?
    var ticker: Timer?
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

        let key = e.getIntegerValueField(.keyboardEventKeycode)
        let was = latch.latched
        var verdict = Latch.Verdict.pass
        switch (type, key) {
        case (.flagsChanged, fnKey):
            verdict = e.flags.contains(.maskSecondaryFn)
                ? latch.fnDown(now, canLatch: claudeRunning) : latch.fnUp(now)
        case (.flagsChanged, _):
            // Keep Fn looking held if another modifier is pressed while locked.
            if latch.latched { e.flags.insert(.maskSecondaryFn) }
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
        ticker = nil
        relay = nil
        if latch.latched {
            relay = Relay(at: now, stretch: stretch)
            let t = Timer(timeInterval: 0.1, repeats: true) { _ in self.tick() }
            RunLoop.main.add(t, forMode: .common)   // keeps running while the menu is open
            ticker = t
        }
        icon(latch.latched ? .listening : .ready)
        log(what)
    }

    func tick() {
        switch relay?.tick(now, micOn: isRecording(bundlePrefix: claudeID)) {
        case .release: log("restarting"); sendFn(down: false)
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

/// Records lock and unlock only, never keys.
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
