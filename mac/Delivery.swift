import AppKit

/// Holds back the text of each stretch and pastes it together at the end.
/// With core/Relay.swift and core/Pieces.swift, this is what makes dictation past two minutes work.
final class Delivery {
    /// Quick write types short text straight into the app, where it can't be held back. So what was saved has to go in
    /// first: late enough that the Fn release has ended the stretch, but before quick write has the last words ready.
    static let wait = 0.15

    private var pieces = Pieces()
    private var deliverBy: Double?
    private var clipboardCount = 0
    private var micOffAt = 0.0, collectedAt = 0.0
    private(set) var arrived = false   // quick write has delivered the current stretch
    private(set) var last = ""         // the last dictation, for the menu. Only kept in memory
    var userCopiedAt = 0.0

    var isWaiting: Bool { deliverBy != nil }
    var parts: Int { pieces.parts.count }

    func locked() {
        if isWaiting { deliver() }
        clipboardCount = NSPasteboard.general.changeCount
        micOffAt = 0
        arrived = false
    }

    func stretchStarted() { arrived = false }

    /// Saves the live words of a stretch that quick write threw away.
    func rescue(_ text: String) { pieces.add(text) }

    /// `live` is what the stretch being ended had so far.
    func ended(_ end: Session.End, live: String, _ now: Double) {
        var all = pieces
        all.add(live)
        if !all.isEmpty { last = all.joined }
        guard !pieces.isEmpty else { return }
        if end == .finished { deliverBy = now + Self.wait }
        else { saveToClipboard(); log("text so far left on the clipboard") }
    }

    /// Quick write is pasting. Returns false to hold it back.
    func paste(locked: Bool, _ now: Double) -> Bool {
        guard locked || !pieces.isEmpty else { log("quick write pasted"); return true }
        pieces.add(NSPasteboard.general.string(forType: .string))
        collectedAt = now
        arrived = true
        if locked { log("held back a stretch"); return false }
        saveToClipboard()
        deliverBy = nil
        log("quick write pasted, with the held-back text added")
        return true
    }

    /// Returns true if it collected a stretch.
    func tick(_ now: Double, micOn: Bool) -> Bool {
        if !micOn { micOffAt = now }
        let collected = collectCopied(now)
        if let by = deliverBy, now >= by { deliver() }
        return collected
    }

    func copyLast() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(last, forType: .string)
    }

    private func deliver() {
        deliverBy = nil
        guard !pieces.isEmpty else { return }
        saveToClipboard(ending: " ")   // quick write's last words come right after
        QuickWrite.paste()
        log("pasted the held-back text")
    }

    /// With no text field active, quick write copies a stretch instead of pasting it.
    private func collectCopied(_ now: Double) -> Bool {
        let board = NSPasteboard.general
        guard board.changeCount != clipboardCount else { return false }
        clipboardCount = board.changeCount
        let types = board.types?.map(\.rawValue) ?? []
        guard now - micOffAt < 3, now - collectedAt > 3, now - userCopiedAt > 1,
              !types.contains("org.nspasteboard.TransientType"), !types.contains("org.nspasteboard.ConcealedType") else { return false }
        pieces.add(board.string(forType: .string))
        collectedAt = now
        arrived = true
        log("collected a copied stretch")
        if deliverBy != nil { saveToClipboard(); deliverBy = nil }
        return true
    }

    private func saveToClipboard(ending: String = "") {
        guard !pieces.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pieces.take() + ending, forType: .string)
        clipboardCount = NSPasteboard.general.changeCount
    }
}
