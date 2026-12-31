var failed = 0
func check(_ n: String, _ ok: Bool) { print(ok ? "ok  " : "FAIL", n); if !ok { failed += 1 } }
func fresh() -> Latch { Latch() }

var l = fresh()
check("hold: down passes", l.fnDown(0, canLatch: true) == .pass)
check("hold: up passes, no lock", l.fnUp(2) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true)
check("first tap passes", l.fnUp(0.1) == .pass)
_ = l.fnDown(0.3, canLatch: true)
check("double-tap hides release and locks", l.fnUp(0.4) == .swallow && l.latched)
check("stop press hidden", l.fnDown(10, canLatch: true) == .swallow && l.latched)
check("stop release passes", l.fnUp(10.1) == .pass && !l.latched)
_ = l.fnDown(10.2, canLatch: true)
check("stop tap doesn't count toward a new double-tap", l.fnUp(10.3) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.fnUp(0.1); _ = l.fnDown(1, canLatch: true)
check("slow taps don't lock", l.fnUp(1.1) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.fnUp(0.1); _ = l.fnDown(0.3, canLatch: true)
check("tap then hold is normal hold", l.fnUp(3) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true)
check("Fn+Space locks and hides space", l.spaceDown(canLatch: true, otherModifiers: false) == .swallow && l.latched)
check("space repeat and up hidden", l.spaceDown(canLatch: true, otherModifiers: false) == .swallow && l.spaceUp() == .swallow)
check("Fn release hidden", l.fnUp(1) == .swallow && l.latched)
check("later spaces pass", l.spaceDown(canLatch: true, otherModifiers: false) == .pass && l.spaceUp() == .pass)
_ = l.fnDown(5, canLatch: true)
check("Fn press finishes", l.fnUp(5.1) == .pass && !l.latched)

l = fresh()
check("plain space passes", l.spaceDown(canLatch: true, otherModifiers: false) == .pass && l.spaceUp() == .pass && !l.latched)
_ = l.fnDown(0, canLatch: true)
check("Fn+Cmd+Space passes", l.spaceDown(canLatch: true, otherModifiers: true) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true); l.otherKeyDown(); _ = l.fnUp(0.1); _ = l.fnDown(0.2, canLatch: true)
check("Fn shortcuts don't count as taps", l.fnUp(0.3) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: false); _ = l.fnUp(0.1); _ = l.fnDown(0.2, canLatch: false)
check("Claude closed: never locks", l.fnUp(0.3) == .pass && !l.latched)

l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false)
check("cancel while Fn held: real release will do", l.cancel() == false && l.fnUp(1) == .pass)
l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false); _ = l.fnUp(1)
check("cancel after release: needs a sent release", l.cancel() == true && !l.latched)
check("cancel when idle does nothing", l.cancel() == false)
print(failed == 0 ? "all passed" : "\(failed) failed")
import Foundation
exit(failed == 0 ? 0 : 1)
