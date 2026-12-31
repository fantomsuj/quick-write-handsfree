import AppKit

/// Holds back the text of each stretch and pastes it all together at the end.
/// With core/Relay.swift and core/Pieces.swift, this is what makes dictation past two minutes work.
final class Delivery {
    static let wait = 5.0   // how long to wait for the last stretch before pasting without it

    private var pieces = Pieces()
    private var deliverBy: Double?
    private var clipboardCount = 0
    private var micOffAt = 0.0, collectedAt = 0.0
    var userCopiedAt = 0.0

    var isWaiting: Bool { deliverBy != nil }

    func locked() {
        deliverBy = nil
        clipboardCount = NSPasteboard.general.changeCount
        micOffAt = 0
    }

    func ended(_ end: Session.End, _ now: Double) {
        guard !pieces.isEmpty else { return }
        if end == .finished { deliverBy = now + Self.wait }
        else { saveToClipboard(); log("text so far left on the clipboard") }
    }

    /// Quick write is pasting. Returns false to hold it back.
    func paste(locked: Bool, _ now: Double) -> Bool {
        guard locked || !pieces.isEmpty else { log("quick write pasted"); return true }
        pieces.add(NSPasteboard.general.string(forType: .string))
        collectedAt = now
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
        // The last stretch had no text of its own, so paste what was held back.
        if let by = deliverBy, now >= by { deliverBy = nil; saveToClipboard(); sendPaste(); log("sent a paste of the held-back text") }
        return collected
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
        log("collected a copied stretch")
        if deliverBy != nil { saveToClipboard(); deliverBy = nil }
        return true
    }

    private func saveToClipboard() {
        guard !pieces.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pieces.take(), forType: .string)
        clipboardCount = NSPasteboard.general.changeCount
    }

    private func sendPaste() {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: down) else { return }   // V
            e.flags = .maskCommand
            QuickWrite.send(e)
        }
    }
}
