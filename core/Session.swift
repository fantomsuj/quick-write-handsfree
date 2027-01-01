import Foundation

/// What really happened between locking and ending, for the status and the log. No system calls here.
struct Session {
    enum End: String {
        case finished, cancelled, quit
        case screenLocked = "the screen locked"
        case slept = "the Mac went to sleep"
        case listenerPaused = "macOS paused the key listener"
        case permissionRemoved = "Accessibility permission was removed"
        case claudeQuit = "Claude quit"
        case gaveUp = "quick write kept stopping"
    }

    let startedAt: Double
    private(set) var listened = 0.0   // seconds the microphone was on
    private(set) var heard = false
    private var last: Double
    var scheduledRestarts = 0, earlyRestarts = 0, heldBack = 0, rescued = 0

    init(at t: Double) { startedAt = t; last = t }

    mutating func tick(_ t: Double, listening: Bool) {
        if listening { listened += t - last; heard = true }
        last = t
    }

    /// How long you've been heard, such as 0:07 or 1:02:30.
    var clock: String {
        let s = Int(listened)
        return s < 3600 ? String(format: "%d:%02d", s / 60, s % 60) : String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }

    /// What to tell the user, or nil if the dictation ended normally.
    func problem(_ end: End, at t: Double) -> String? {
        switch end {
        case .cancelled, .quit: return nil
        case .finished where heard || t - startedAt < Relay.startWait: return nil
        case .finished,
             .gaveUp where !heard: return "Claude's microphone never came on. Is quick write's dictate key set to Fn?"
        default: return end.rawValue
        }
    }

    func summary(_ end: End, at t: Double) -> String {
        String(format: "session ended (%@): locked %.1fs, listening %.1fs, restarts %d scheduled %d early, stretches held back %d, rescued %d",
               end.rawValue, t - startedAt, listened, scheduledRestarts, earlyRestarts, heldBack, rescued)
    }
}
