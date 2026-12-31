import Foundation

/// Collects the text of each stretch so it can be delivered in one go. No system calls here.
struct Pieces {
    private(set) var parts: [String] = []
    var isEmpty: Bool { parts.isEmpty }
    var joined: String { parts.joined(separator: " ") }

    mutating func add(_ s: String?) {
        guard let t = s?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return }
        parts.append(t)
    }

    /// Empties the collection and returns everything as one text.
    mutating func take() -> String { defer { parts = [] }; return joined }
}
