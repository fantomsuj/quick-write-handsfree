import Foundation

/// Short messages in the panel about what happened to your words. No system calls here.
enum Notice: Equatable {
    case kept(words: Int)     // quick write stopped early, and its live words were saved
    case nothingKept          // it stopped early before any words could be read
    case joined(parts: Int)   // finished, and the saved parts were put together
    case leftOnClipboard      // ended some other way, with saved parts

    var text: String {
        switch self {
        case .kept(let n): "Interrupted. Kept \(n) word\(n == 1 ? "" : "s"), keep talking"
        case .nothingKept: "Interrupted. Say that last bit again"
        case .joined(let n): n == 1 ? "Joined the interrupted dictation" : "Joined \(n) dictations into one text"
        case .leftOnClipboard: "Your words are on the clipboard"
        }
    }

    /// Shown next to the time while parts are waiting to be joined.
    static func waiting(_ parts: Int) -> String? {
        parts == 0 ? nil : parts == 1 ? "+ 1 earlier part" : "+ \(parts) earlier parts"
    }
}
