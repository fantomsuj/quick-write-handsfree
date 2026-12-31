import Foundation

/// Records status changes, what happened to dictated text (never the text), and how recently a key,
/// modifier or click came before an early restart (never which key).
func log(_ s: String) {
    let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/quick-write-handsfree.log")
    let line = Data("\(Date().formatted(.iso8601)) \(s)\n".utf8)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line); try? h.close() }
    else { try? line.write(to: url) }
}
