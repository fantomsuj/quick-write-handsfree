import Foundation

/// The choices in the menu. Both start on.
enum Option: String, CaseIterable {
    case lockSound, timerPanel

    var title: String {
        switch self {
        case .lockSound: "Play a Sound When Locked"
        case .timerPanel: "Show Timer While Locked"
        }
    }

    var isOn: Bool {
        get { UserDefaults.standard.object(forKey: rawValue) as? Bool ?? true }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: rawValue) }
    }
}
