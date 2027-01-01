import Foundation

/// Rebuilds everything said in a stretch from quick write's live words, which show only the last 30.
/// Each look overlaps the one before, so the overlap says where the new words go. No system calls here.
struct LiveWords {
    static let shown = 30   // how many words quick write shows at once

    private(set) var words: [String] = []
    private var start = 0   // where the last look began in `words`
    var text: String { words.joined(separator: " ") }

    mutating func see(_ text: String) {
        var new = text.split(whereSeparator: \.isWhitespace).map(String.init)
        if new.first == "…" || new.first == "..." { new.removeFirst() }
        guard !new.isEmpty else { return }
        if start == 0 && new.count < Self.shown - 1 {
            // Nothing has scrolled away yet, so this is all of it. Quick write may still reword the last few.
            // Losing many words at once means the panel is showing something else, or being cleared.
            if new.count + 3 >= words.count { words = new }
            return
        }
        guard new.count + 3 >= Self.shown else { return }
        // Prefer the place with the most matching words, then the one closest to the last look.
        var best = (at: words.count, score: 0)
        for at in max(0, start - 3)..<max(words.count, 1) where at < words.count {
            let score = zip(words[at...], new).filter { Self.same($0, $1) }.count
            if score > best.score || (score == best.score && score > 0 && abs(at - start) < abs(best.at - start)) { best = (at, score) }
        }
        // Too little in common: keep both, since repeating a few words beats losing them.
        if best.score * 2 < min(words.count - best.at, new.count) { best.at = words.count }
        words = words[..<best.at] + new
        start = best.at
    }

    /// Quick write changes capitals and punctuation as it goes.
    private static func same(_ a: String, _ b: String) -> Bool { plain(a) == plain(b) }
    private static func plain(_ s: String) -> String {
        let p = s.lowercased().filter { $0.isLetter || $0.isNumber }
        return p.isEmpty ? s : p
    }
}
