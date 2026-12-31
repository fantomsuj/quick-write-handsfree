import Foundation

/// Reads Claude's own settings to spot quick write being off or set to another key. No system calls here.
enum Setup {
    private struct File: Decodable {
        struct Preferences: Decodable { var sableOtterEnabled: Bool?; var sableOtterDictateHold: String? }
        var preferences: Preferences?
    }

    /// What to fix in Claude, or nil if it looks right. Also nil if the file can't be understood:
    /// a Claude update may change it, and a wrong warning is worse than none.
    static func problem(in data: Data) -> String? {
        guard let p = try? JSONDecoder().decode(File.self, from: data).preferences else { return nil }
        if p.sableOtterEnabled == false { return "Turn on Dictate anywhere in Claude's quick write settings" }
        // With no key saved, Claude uses Right Command.
        if p.sableOtterEnabled == true, p.sableOtterDictateHold != "fn" { return "Set Claude's dictate key to Fn in its quick write settings" }
        return nil
    }
}
