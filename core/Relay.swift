import Foundation

/// Keeps dictation going past quick write's own limit by finishing one stretch and starting the next.
/// Told whether Claude is using the microphone; answers with the key event to send. No system calls here.
struct Relay {
    enum Action { case none, release, press, giveUp }
    enum Phase { case starting, listening, stopping, settling }

    static let startWait = 2.5    // how long to wait for the microphone to come on
    static let stopWait = 4.0     // how long to wait for it to go off
    static let settle = 0.3       // pause between a release and the next press
    static let dropout = 0.5      // microphone off for this long means quick write stopped by itself
    static let maxFailures = 15

    let stretch: Double
    private(set) var phase = Phase.starting
    private var since: Double
    private var micSeenAt: Double
    private var failures = 0

    init(at t: Double, stretch: Double) { since = t; micSeenAt = t; self.stretch = stretch }

    /// Whether quick write should currently think Fn is down.
    var wantsFn: Bool { phase == .starting || phase == .listening }

    /// `textPending`: quick write is still working on the stretch that just ended. Starting again now would make it drop that text.
    mutating func tick(_ t: Double, micOn: Bool, textPending: Bool = false) -> Action {
        if micOn { micSeenAt = t }
        switch phase {
        case .starting:
            if micOn { enter(.listening, t) }
            else if t - since >= Self.startWait { return retry(t) }
        case .listening:
            if t - micSeenAt >= Self.dropout {
                // Stopping again straight away counts as a failure, so this can't loop forever.
                if t - since < 3 { return retry(t) }
                failures = 0
                enter(.settling, t)
                return .release
            }
            if t - since >= stretch { failures = 0; enter(.stopping, t); return .release }
        case .stopping:
            if (!micOn && !textPending) || t - since >= Self.stopWait { enter(.settling, t) }
        case .settling:
            if t - since >= Self.settle { enter(.starting, t); return .press }
        }
        return .none
    }

    private mutating func retry(_ t: Double) -> Action {
        failures += 1
        if failures >= Self.maxFailures { return .giveUp }
        enter(.settling, t)
        return .release
    }

    private mutating func enter(_ p: Phase, _ t: Double) { phase = p; since = t }
}
