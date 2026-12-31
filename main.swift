import AppKit
import ApplicationServices

let claudeID = "com.anthropic.claudefordesktop"
let maxSeconds = 115.0            // quick write itself stops at two minutes
let fnKey: Int64 = 63, spaceKey: Int64 = 49, escKey: Int64 = 53
let ownEvent: Int64 = 0x51574846  // marks the release this app sends

final class App: NSObject, NSApplicationDelegate {
    var latch = Latch()
    var tap: CFMachPort?
    var limit: Timer?
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    func applicationDidFinishLaunching(_ n: Notification) {
        let menu = NSMenu()
        for s in ["Double-tap Fn, or hold Fn and press Space, to lock", "Press Fn once to finish, Esc to cancel"] {
            menu.addItem(withTitle: s, action: nil, keyEquivalent: "")
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        icon("mic.slash")
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        if !AXIsProcessTrustedWithOptions([key: true] as CFDictionary) { log("waiting for Accessibility permission") }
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
        icon("mic")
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
            if latch.latched { e.flags.insert(.maskSecondaryFn) } else { latch.otherKeyDown() }
        case (.keyDown, spaceKey):
            let others: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
            verdict = latch.spaceDown(canLatch: claudeRunning, otherModifiers: !e.flags.isDisjoint(with: others))
        case (.keyUp, spaceKey): verdict = latch.spaceUp()
        case (.keyDown, escKey) where latch.latched:
            // Let quick write see Esc first, then the release.
            DispatchQueue.main.async { self.end("cancelled") }
        case (.keyDown, _): latch.otherKeyDown()
        default: break
        }
        if was != latch.latched { changed(latch.latched ? "locked on" : "finished") }
        return verdict == .pass ? pass : nil
    }

    func end(_ why: String) {
        guard latch.latched else { return }
        if latch.cancel() { sendRelease() }
        changed(why)
    }

    func sendRelease() {
        guard let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(fnKey), keyDown: false) else { return }
        e.type = .flagsChanged
        e.flags = []
        e.setIntegerValueField(.eventSourceUserData, value: ownEvent)
        e.post(tap: .cgSessionEventTap)
    }

    func changed(_ what: String) {
        limit?.invalidate()
        limit = nil
        if latch.latched {
            limit = Timer.scheduledTimer(withTimeInterval: maxSeconds, repeats: false) { _ in self.end("time limit") }
        }
        icon(latch.latched ? "mic.fill" : "mic")
        log(what)
    }

    func applicationWillTerminate(_ n: Notification) { end("quit") }

    var now: Double { ProcessInfo.processInfo.systemUptime }
    var claudeRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: claudeID).isEmpty }
    func icon(_ name: String) {
        item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "Quick write hands-free")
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
