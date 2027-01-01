import Foundation

/// What the app tells you it's doing. Always worked out from facts, never set directly,
/// so it can't say "listening" while Claude's microphone is off. No system calls here.
enum Status: Equatable {
    case needsPermission, claudeClosed, notSetUp(String), ready, starting, listening, restarting, finishing, stopped(String)

    struct Facts {
        var permitted = false    // key presses can be seen
        var claudeOpen = false
        var locked = false
        var holdingFn = false    // quick write should think Fn is down
        var micOn = false        // Claude is using the microphone
        var heard = false        // the microphone has been on at some point since locking
        var delivering = false   // finished, but held-back text hasn't been pasted yet
        var setup: String?       // what to fix in Claude's settings
        var problem: String?     // why the last dictation stopped, if it wasn't on purpose
    }

    init(_ f: Facts) {
        if !f.permitted { self = .needsPermission }
        else if f.locked { self = f.holdingFn && f.micOn ? .listening : f.heard ? .restarting : .starting }
        else if f.delivering { self = .finishing }
        else if let why = f.problem { self = .stopped(why) }
        else if !f.claudeOpen { self = .claudeClosed }
        else if let fix = f.setup { self = .notSetUp(fix) }
        else { self = .ready }
    }

    var text: String {
        switch self {
        case .needsPermission: "Needs Accessibility permission"
        case .claudeClosed: "Claude isn't open"
        case .notSetUp(let fix): fix
        case .ready: "Ready"
        case .starting: "Not listening yet: waiting for Claude's microphone"
        case .listening: "Listening"
        case .restarting: "Not listening: restarting quick write"
        case .finishing: "Not listening: waiting for the last text"
        case .stopped(let why): "Stopped: \(why)"
        }
    }
}
