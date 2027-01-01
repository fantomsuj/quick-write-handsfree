import AppKit
import ApplicationServices

/// Connects the pieces: key events go to the latch, time goes to the relay, and the facts become a status.
final class App: NSObject, NSApplicationDelegate {
    private let spaceKey: Int64 = 49, escKey: Int64 = 53
    private var latch = Latch()
    private var relay: Relay?
    private var session: Session?
    private let delivery = Delivery()
    private var menuBar: MenuBar!
    private let timerPanel = TimerPanel()
    private let lockSound = NSSound(named: "Tink")

    private var tap: CFMachPort?, mouseTap: CFMachPort?
    private var heart: Timer?, ticker: Timer?, holder: Timer?
    private var lastInput: [String: Double] = [:]   // when each kind of input last happened, for the log

    private var micOn = false
    private var problem: String?, setup: String?
    private var status: Status?

    func applicationDidFinishLaunching(_ n: Notification) {
        menuBar = MenuBar()
        menuBar.onClose = { self.problem = nil; self.refresh() }   // seen, so stop showing it
        menuBar.onOption = { self.showPanel() }
        lockSound?.volume = 0.4
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsLocked"), object: nil,
                                                            queue: .main) { _ in self.end(.screenLocked) }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil,
                                                          queue: .main) { _ in self.end(.slept) }
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in self.beat() }
        }
        heart = repeating(1) { self.beat() }
        beat()
    }

    func applicationWillTerminate(_ n: Notification) { end(.quit) }

    // MARK: Status

    /// Checks what can change without a key press: the permission, whether Claude is open, and its settings.
    private func beat() {
        if !AXIsProcessTrusted() {
            if tap != nil { end(.permissionRemoved); stopTaps() }
        } else if tap == nil { startTaps() }
        if latch.latched && !QuickWrite.claudeOpen { end(.claudeQuit) }
        setup = QuickWrite.setupProblem
        refresh()
    }

    /// The only place the status is worked out and shown.
    private func refresh() {
        let new = Status(.init(permitted: tap != nil, claudeOpen: QuickWrite.claudeOpen, locked: latch.latched,
                               holdingFn: relay?.wantsFn ?? false, micOn: micOn, heard: session?.heard ?? false,
                               delivering: delivery.isWaiting, setup: setup, problem: problem))
        guard new != status else { return }
        status = new
        menuBar.show(new)
        showPanel()
        log("status: \(new.text)")
    }

    private func showPanel() {
        guard latch.latched, Option.timerPanel.isOn, let status, let session else { return timerPanel.hide() }
        // The time stands for "listening", so anything else is spelled out.
        timerPanel.show(status == .listening ? session.clock : status.text, Glyph(status))
    }

    // MARK: Dictation

    private func locked() {
        if Option.lockSound.isOn { lockSound?.stop(); lockSound?.play() }
        problem = nil
        relay = Relay(at: now, stretch: QuickWrite.stretch)
        session = Session(at: latch.pressedAt)   // counts what you said while holding Fn, before Space
        micOn = QuickWrite.micOn
        lastInput = [:]
        delivery.locked()
        holder = repeating(0.01) { if self.relay?.wantsFn == true { QuickWrite.keepFnHeld() } }
        ticker?.invalidate()
        ticker = repeating(0.1) { self.tick() }
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: true) }
        refresh()
    }

    private func end(_ why: Session.End) {
        guard latch.latched else { return }
        if latch.cancel() { QuickWrite.sendFn(down: false) }
        ended(why)
    }

    private func ended(_ why: Session.End) {
        holder?.invalidate()
        relay = nil
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: false) }
        if let session {
            log(session.summary(why, at: now))
            problem = session.problem(why, at: now)
        }
        session = nil
        if problem != nil && why != .screenLocked && why != .slept { NSSound.beep() }
        delivery.ended(why, now)
        if !delivery.isWaiting { ticker?.invalidate() }
        refresh()
    }

    private func tick() {
        micOn = QuickWrite.micOn
        session?.tick(now, listening: micOn && relay?.wantsFn == true)
        if delivery.tick(now, micOn: micOn) { session?.heldBack += 1 }
        if latch.latched {
            switch relay?.tick(now, micOn: micOn) {
            case .release:
                if relay?.phase == .stopping {
                    session?.scheduledRestarts += 1
                    log("restarting on schedule")
                } else {
                    session?.earlyRestarts += 1
                    log("restarting, quick write stopped early; \(recentInput)")
                }
                QuickWrite.sendFn(down: false)
            case .press: QuickWrite.sendFn(down: true)
            case .giveUp: end(.gaveUp)
            default: break
            }
        } else if !delivery.isWaiting { ticker?.invalidate() }
        refresh()
        showPanel()
    }

    private var recentInput: String {
        let recent = lastInput.filter { now - $0.value < 3 }.sorted { $0.value > $1.value }
            .map { "\($0.key) \(String(format: "%.1f", now - $0.value))s ago" }
        return recent.isEmpty ? "no recent input" : recent.joined(separator: ", ")
    }

    // MARK: Events

    private func startTaps() {
        tap = makeTap([.flagsChanged, .keyDown, .keyUp]) { _, type, event, _ in app.key(type, event) }
        guard tap != nil else { return }
        // Off until dictation is locked, so the mouse is untouched the rest of the time.
        mouseTap = makeTap([.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                            .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel]) { _, type, event, _ in
            app.mouse(type, event)
            return Unmanaged.passUnretained(event)
        }
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: false) }
    }

    private func stopTaps() {
        for t in [tap, mouseTap].compactMap({ $0 }) { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
        tap = nil; mouseTap = nil
        latch = Latch()
    }

    private func makeTap(_ types: [CGEventType], _ callback: @escaping CGEventTapCallBack) -> CFMachPort? {
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: types.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) },
                                        callback: callback, userInfo: nil) else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        return t
    }

    private func mouse(_ type: CGEventType, _ e: CGEvent) {
        if relay?.wantsFn == true { e.flags.insert(.maskSecondaryFn) }
        if type == .leftMouseDown { lastInput["click"] = now }
    }

    private func key(_ type: CGEventType, _ e: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(e)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            end(.listenerPaused)
            latch = Latch()   // an Fn release may have been missed
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        if QuickWrite.isOwn(e) { return pass }

        let key = e.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyDown && e.flags.contains(.maskCommand) {
            if QuickWrite.isPaste(e) {
                if delivery.paste(locked: latch.latched, now) { return pass }
                session?.heldBack += 1
                return nil
            }
            if [7, 8].contains(key) { delivery.userCopiedAt = now }   // X and C
        }

        let was = latch.latched
        if was && type == .keyDown { lastInput["key"] = now }
        var verdict = Latch.Verdict.pass
        switch (type, key) {
        case (.flagsChanged, QuickWrite.fnKey):
            verdict = e.flags.contains(.maskSecondaryFn)
                ? latch.fnDown(time(of: e), canLatch: QuickWrite.claudeOpen) : latch.fnUp(time(of: e))
        case (.flagsChanged, _):
            if latch.latched { QuickWrite.disguiseModifier(e); lastInput["modifier"] = now }
            latch.otherKeyDown()
        case (.keyDown, spaceKey):
            let others: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
            verdict = latch.spaceDown(canLatch: QuickWrite.claudeOpen, otherModifiers: !e.flags.isDisjoint(with: others))
        case (.keyUp, spaceKey): verdict = latch.spaceUp()
        case (.keyDown, escKey) where latch.latched:
            // Let quick write see Esc first, then the release. Fn should look held until then.
            e.flags.insert(.maskSecondaryFn)
            latch.otherKeyDown()
            DispatchQueue.main.async { self.end(.cancelled) }
        case (.keyDown, _): latch.otherKeyDown()
        default: break
        }
        if was != latch.latched { if latch.latched { locked() } else { ended(.finished) } }
        return verdict == .pass ? pass : nil
    }

    // MARK: Time

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    /// When the key really moved, on the same clock as `now`, so a delay here can't change how long a tap looks.
    /// Timestamps are in nanoseconds. Events made by software can have none.
    private func time(of e: CGEvent) -> Double { e.timestamp > 0 ? Double(e.timestamp) / 1e9 : now }

    private func repeating(_ interval: Double, _ block: @escaping () -> Void) -> Timer {
        let t = Timer(timeInterval: interval, repeats: true) { _ in block() }
        RunLoop.main.add(t, forMode: .common)   // keeps running while the menu is open
        return t
    }
}
