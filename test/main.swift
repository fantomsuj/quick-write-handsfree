import Foundation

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

l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false); _ = l.spaceUp(); _ = l.fnUp(1)
_ = l.fnDown(5, canLatch: true); l.otherKeyDown()
check("Fn shortcut while locked keeps going", l.fnUp(5.1) == .swallow && l.latched)
l.otherKeyDown()
check("typing while locked keeps going", l.latched)
_ = l.fnDown(9, canLatch: true)
check("Fn alone still finishes after that", l.fnUp(9.1) == .pass && !l.latched)

/// Plays Fn presses, each a (down, up) time, and says whether dictation is locked after each one.
func play(_ l: inout Latch, _ presses: [(Double, Double)]) -> [Bool] {
    presses.map { _ = l.fnDown($0.0, canLatch: true); _ = l.fnUp($0.1); return l.latched }
}
func play(_ presses: [(Double, Double)]) -> [Bool] { var l = fresh(); return play(&l, presses) }

// The first tap ends at 0, so the limits are compared exactly.
check("gap just under or at the limit locks", play([(-0.1, 0), (0.399, 0.5)]) == [false, true] && play([(-0.1, 0), (0.4, 0.5)]) == [false, true])
check("gap just over the limit doesn't lock", play([(-0.1, 0), (0.401, 0.5)]) == [false, false])
// The second press starts at 0, for the same reason.
check("second press just under the tap length locks", play([(-0.3, -0.2), (0, 0.349)]) == [false, true])
check("second press at or over the tap length is a hold", play([(-0.3, -0.2), (0, 0.35)]) == [false, false] && play([(-0.3, -0.2), (0, 0.351)]) == [false, false])
check("first press at the tap length isn't a tap", play([(0, 0.35), (0.5, 0.6)]) == [false, false])
check("tap, hold, tap doesn't lock", play([(0, 0.1), (0.3, 0.8), (0.9, 1)]) == [false, false, false])
check("many slow taps never lock", play((0..<20).map { (Double($0) * 0.55, Double($0) * 0.55 + 0.1) }) == Array(repeating: false, count: 20))
check("a slow tap counts as a new first tap", play([(0, 0.1), (0.7, 0.8), (1, 1.1)]) == [false, false, true])
check("a fourth tap right after the third locked is ignored", play([(0, 0.1), (0.7, 0.8), (1, 1.1), (1.3, 1.4)]) == [false, false, true, true])
check("the next press after an ignored tap finishes", play([(0, 0.1), (0.3, 0.4), (0.6, 0.7), (0.9, 1)]) == [false, true, true, false])
// The lock happens at 0, so the limit is compared exactly.
check("extra tap at the limit is ignored, just over it finishes", play([(-0.4, -0.3), (-0.1, 0), (0.4, 0.5)]) == [false, true, true]
      && play([(-0.4, -0.3), (-0.1, 0), (0.401, 0.5)]) == [false, true, false])
l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false); _ = l.spaceUp(); _ = l.fnUp(0.2)
check("a quick press after Fn+Space still finishes", play(&l, [(0.3, 0.4)]) == [false])

l = fresh(); _ = play(&l, [(0, 0.1)]); l.otherKeyDown()   // App sends modifier presses and releases here too
check("key or modifier between taps: no lock", play(&l, [(0.3, 0.4)]) == [false])
check("the tap after that key is a new first tap", play(&l, [(0.6, 0.7)]) == [true])
l = fresh(); _ = play(&l, [(0, 0.1)])
check("Space between taps passes", l.spaceDown(canLatch: true, otherModifiers: false) == .pass && l.spaceUp() == .pass)
check("Space between taps: no lock", play(&l, [(0.3, 0.4)]) == [false])
l = fresh(); _ = play(&l, [(0, 0.1)]); _ = l.fnDown(0.3, canLatch: true); l.otherKeyDown()
check("key during the second press: no lock", l.fnUp(0.4) == .pass && !l.latched)

l = fresh(); _ = play(&l, [(0, 0.1), (0.3, 0.4)])
check("after finishing, the next double-tap needs two new taps", play(&l, [(5, 5.1), (5.2, 5.3), (5.5, 5.6)]) == [false, false, true])
l = fresh(); _ = play(&l, [(0, 0.1), (0.3, 0.4)]); _ = l.cancel()
check("after cancelling, the next double-tap needs two new taps", play(&l, [(0.5, 0.6), (0.7, 0.8)]) == [false, true])
l = fresh(); _ = play(&l, [(0, 0.1), (0.3, 0.4)]); _ = l.fnDown(5, canLatch: true); l.otherKeyDown(); _ = l.cancel(); _ = l.fnUp(5.1)
check("Fn+Esc doesn't count as a first tap", play(&l, [(5.2, 5.3)]) == [false])
l = fresh(); _ = play(&l, [(0, 0.1)]); _ = l.fnDown(0.3, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false); _ = l.cancel()
check("ended while Fn held after a tap: release doesn't lock again", l.fnUp(0.6) == .pass && !l.latched)
l = fresh(); _ = l.fnDown(0, canLatch: true); _ = l.spaceDown(canLatch: true, otherModifiers: false); _ = l.cancel(); _ = l.fnUp(0.3)
check("ended while Fn held: release isn't a first tap", play(&l, [(0.5, 0.6)]) == [false])

/// Runs the relay against a pretend quick write. `mic` gets the time and whether Fn looks held.
func run(_ seconds: Double, mic: (Double, Bool) -> Bool) -> [(Double, Relay.Action)] {
    var r = Relay(at: 0, stretch: 110), held = true, out: [(Double, Relay.Action)] = []
    for i in 1...Int(seconds * 10) {
        let t = Double(i) / 10, a = r.tick(t, micOn: mic(t, held))
        if a == .release { held = false }
        if a == .press { held = true }
        if a != .none { out.append((t, a)) }
        if a == .giveUp { break }
    }
    return out
}
var out = run(600) { _, held in held }
check("ten minutes: restarts five times", out.filter { $0.1 == .press }.count == 5 && !out.contains { $0.1 == .giveUp })
check("every release is followed by a press", zip(out, out.dropFirst()).allSatisfy { $0.1 != $1.1 })
check("first restart comes before two minutes", out[0].0 < 115)
check("gap is under a second", out[1].0 - out[0].0 < 1)
out = run(60) { t, held in held && !(t > 20 && t < 21) }
check("restarts if quick write stops by itself", out.map(\.1) == [.release, .press])
out = run(60) { t, held in held && !(t > 20 && t < 20.3) }
check("ignores a brief microphone blip", out.isEmpty)
out = run(300) { _, _ in false }
check("gives up if it never starts", out.last?.1 == .giveUp)
out = run(300) { t, held in held && t.truncatingRemainder(dividingBy: 2) < 1 }
check("gives up if it keeps stopping at once", out.last?.1 == .giveUp)

var p = Pieces()
p.add("First bit. "); p.add(nil); p.add("  \n"); p.add(" Second bit.")
check("pieces join with single spaces", p.joined == "First bit. Second bit.")
check("taking empties the collection", p.take() == "First bit. Second bit." && p.isEmpty)

typealias Facts = Status.Facts
let open = Facts(permitted: true, claudeOpen: true)
func with(_ change: (inout Facts) -> Void) -> Status { var f = open; change(&f); return Status(f) }
check("status: no permission wins over everything", Status(Facts(claudeOpen: true, locked: true, holdingFn: true, micOn: true)) == .needsPermission)
check("status: ready only when Claude is open", Status(open) == .ready && with { $0.claudeOpen = false } == .claudeClosed)
check("status: locked with no microphone is not listening", with { $0.locked = true; $0.holdingFn = true } == .starting)
check("status: microphone lost is restarting", with { $0.locked = true; $0.holdingFn = true; $0.heard = true } == .restarting)
check("status: a stretch being ended is not listening", with { $0.locked = true; $0.micOn = true; $0.heard = true } == .restarting)
check("status: held-back text shows as finishing", with { $0.delivering = true } == .finishing)
check("status: a problem is shown until locked again", with { $0.problem = "x" } == .stopped("x")
      && with { $0.problem = "x"; $0.locked = true } == .starting)
check("status: a setup problem replaces ready", with { $0.setup = "x" } == .notSetUp("x"))
check("status: a setup problem doesn't hide what's happening", with { $0.setup = "x"; $0.locked = true } == .starting
      && with { $0.setup = "x"; $0.problem = "y" } == .stopped("y") && with { $0.setup = "x"; $0.claudeOpen = false } == .claudeClosed)
var honest = true
for bits in 0..<128 {
    func b(_ i: Int) -> Bool { bits & (1 << i) != 0 }
    let f = Facts(permitted: b(0), claudeOpen: b(1), locked: b(2), holdingFn: b(3), micOn: b(4), heard: b(5), delivering: b(6))
    if (Status(f) == .listening) != (f.permitted && f.locked && f.holdingFn && f.micOn) { honest = false }
}
check("status: listening exactly when locked, held and the microphone is on", honest)

var s = Session(at: 0)
check("session: finishing at once is fine", s.problem(.finished, at: 1) == nil)
check("session: finishing unheard is a problem", s.problem(.finished, at: 5) != nil)
check("session: giving up unheard points at the dictate key", s.problem(.gaveUp, at: 40)?.contains("dictate key") == true)
s.tick(1, listening: false); s.tick(3, listening: true); s.tick(4, listening: false)
check("session: counts only time the microphone was on", s.listened == 2 && s.heard)
check("session: clock", s.clock == "0:02")
s = Session(at: 0); s.tick(65, listening: true)
check("session: clock past a minute", s.clock == "1:05")
s.tick(70, listening: false)
check("session: clock waits while not heard", s.clock == "1:05")
s.tick(3757, listening: true)
check("session: clock past an hour", s.clock == "1:02:32")
check("session: normal endings aren't problems", s.problem(.finished, at: 5) == nil && s.problem(.cancelled, at: 5) == nil && s.problem(.quit, at: 5) == nil)
check("session: other endings say why", s.problem(.claudeQuit, at: 5) == "Claude quit" && s.problem(.gaveUp, at: 5) == "quick write kept stopping")
check("session: sleep says why", s.problem(.slept, at: 5) == "the Mac went to sleep")

func setup(_ json: String) -> String? { Setup.problem(in: Data(json.utf8)) }
check("setup: Fn is right", setup(#"{"preferences":{"sableOtterEnabled":true,"sableOtterDictateHold":"fn"}}"#) == nil)
check("setup: another key is a problem", setup(#"{"preferences":{"sableOtterEnabled":true,"sableOtterDictateHold":"right-command"}}"#)?.contains("Fn") == true)
check("setup: no saved key means Right Command", setup(#"{"preferences":{"sableOtterEnabled":true}}"#)?.contains("Fn") == true)
check("setup: turned off is a problem", setup(#"{"preferences":{"sableOtterEnabled":false,"sableOtterDictateHold":"fn"}}"#)?.contains("Dictate anywhere") == true)
check("setup: no warning when unsure", setup("{}") == nil && setup("not json") == nil && setup(#"{"preferences":{"sableOtterDictateHold":5}}"#) == nil)

/// Shows a talk the way quick write does: a word at a time, only the last 30.
func watch(_ said: [String], every: Int = 1) -> LiveWords {
    var w = LiveWords()
    for n in stride(from: 1, through: said.count, by: every) { w.see(said[..<n].suffix(30).joined(separator: " ")) }
    w.see(said.suffix(30).joined(separator: " "))
    return w
}
let talk = (0..<200).map { "word\($0)" }
check("live words: short talk", watch(Array(talk[..<12])).words == Array(talk[..<12]))
check("live words: 29, 30 and 31 words", [29, 30, 31].allSatisfy { watch(Array(talk[..<$0])).words == Array(talk[..<$0]) })
check("live words: long talk is rebuilt from its last 30 words", watch(talk).words == talk)
check("live words: still right when several words arrive at once", watch(talk, every: 7).words == talk)
let common = (0..<150).map { ["the", "cat", "and", "the", "dog", "x\($0 / 6)"][$0 % 6] }
check("live words: repeated phrases", watch(common).words == common)
var w = watch(Array(talk[..<50]))
w.see((Array(talk[20..<47]) + ["Word47,", "changed", "word49"]).joined(separator: " "))
check("live words: later wording wins", w.words == Array(talk[..<47]) + ["Word47,", "changed", "word49"])
w = watch(Array(talk[..<50])); w.see("Working"); w.see(""); w.see("  ")
check("live words: a status message doesn't wipe them", w.words == Array(talk[..<50]))
w = watch(Array(talk[..<12])); w.see("Working")
check("live words: nor in a short talk", w.words == Array(talk[..<12]))
w = watch(Array(talk[..<50])); w.see(talk[100..<130].joined(separator: " "))
check("live words: nothing in common keeps both", w.words == Array(talk[..<50]) + Array(talk[100..<130]))

var r = Relay(at: 0, stretch: 10)
_ = r.tick(1, micOn: true); _ = r.tick(11, micOn: true)
check("relay: waits while the last text is pending", r.tick(11.5, micOn: false, textPending: true) == .none && r.phase == .stopping)
check("relay: goes on once it has arrived", r.tick(12, micOn: false) == .none && r.phase == .settling && r.tick(12.3, micOn: false) == .press)
r = Relay(at: 0, stretch: 10); _ = r.tick(1, micOn: true); _ = r.tick(11, micOn: true); _ = r.tick(15, micOn: false, textPending: true)
check("relay: doesn't wait forever", r.phase == .settling)

check("notice: counts words", Notice.kept(words: 1).text.contains("1 word,") && Notice.kept(words: 23).text.contains("23 words,"))
check("notice: says how many were joined", Notice.joined(parts: 3).text.contains("3 dictations"))
check("notice: waiting parts", Notice.waiting(0) == nil && Notice.waiting(1) == "+ 1 earlier part" && Notice.waiting(2) == "+ 2 earlier parts")
print(failed == 0 ? "all passed" : "\(failed) failed")
exit(failed == 0 ? 0 : 1)
