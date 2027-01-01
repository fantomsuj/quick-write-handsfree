import Foundation

/// Decides what to do with each key event. No system calls here, so it can be tested on its own.
struct Latch {
    enum Verdict { case pass, swallow }

    static let tapLength = 0.35   // a press shorter than this is a tap
    static let tapGap = 0.40      // the second press must start this soon after the first tap

    private(set) var latched = false
    private(set) var fnHeld = false
    private var stopping = false
    private var chorded = false
    private var secondPress = false
    private var eatingSpace = false
    private(set) var pressedAt = 0.0
    private var tapEndedAt: Double?
    private var tapLockedAt: Double?   // when a double-tap locked, so an extra tap right after it is ignored

    mutating func fnDown(_ t: Double, canLatch: Bool) -> Verdict {
        fnHeld = true
        if latched {
            // Someone retrying a slow double-tap taps once more than needed. That tap mustn't finish what they just locked.
            stopping = tapLockedAt.map { t - $0 > Self.tapGap } ?? true
            chorded = false
            return .swallow
        }
        secondPress = canLatch && tapEndedAt.map { t - $0 <= Self.tapGap } ?? false
        tapEndedAt = nil
        chorded = false
        pressedAt = t
        return .pass
    }

    mutating func fnUp(_ t: Double) -> Verdict {
        fnHeld = false
        if latched {
            // The first release after latching is hidden. The release that ends the stop press is let through.
            // Fn used in a shortcut, such as Fn+Delete, doesn't stop anything.
            guard stopping && !chorded else { stopping = false; return .swallow }
            unlatch()
            return .pass
        }
        let tapped = !chorded && t - pressedAt < Self.tapLength
        if tapped && secondPress { latched = true; tapLockedAt = t; return .swallow }
        if tapped { tapEndedAt = t }
        return .pass
    }

    mutating func spaceDown(canLatch: Bool, otherModifiers: Bool) -> Verdict {
        if eatingSpace { return .swallow }   // key repeat
        if fnHeld && !latched && !chorded && canLatch && !otherModifiers {
            latched = true
            eatingSpace = true
            return .swallow
        }
        otherKeyDown()
        return .pass
    }

    mutating func spaceUp() -> Verdict {
        defer { eatingSpace = false }
        return eatingSpace ? .swallow : .pass
    }

    mutating func otherKeyDown() { chorded = true; tapEndedAt = nil }

    /// Ends hands-free early. Returns true if quick write still needs to be sent an Fn release.
    mutating func cancel() -> Bool {
        guard latched else { return false }
        unlatch()
        return !fnHeld
    }

    /// Fn may still be down here. Marking it as chorded keeps its release from counting as a tap.
    private mutating func unlatch() { latched = false; stopping = false; chorded = true; tapEndedAt = nil; tapLockedAt = nil }
}
