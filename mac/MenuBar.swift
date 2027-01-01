import AppKit

/// Shows the status as an icon and as the first line of the menu.
final class MenuBar: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let line = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    var onClose = {}
    var onOption = {}
    var onCopyLast = {}
    var lastDictation: () -> String = { "" }
    private let copyLast = NSMenuItem(title: "Copy Last Dictation", action: #selector(copyLastDictation), keyEquivalent: "")

    override init() {
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(line)
        menu.addItem(.separator())
        for s in ["Double-tap Fn, or hold Fn and press Space, to lock", "Press Fn once to finish, Esc to cancel",
                  "If dictation is interrupted, your words are kept and joined"] {
            menu.addItem(withTitle: s, action: nil, keyEquivalent: "")
        }
        menu.addItem(.separator())
        copyLast.target = self
        menu.addItem(copyLast)
        for option in Option.allCases {
            let choice = NSMenuItem(title: option.title, action: #selector(toggle), keyEquivalent: "")
            choice.target = self
            choice.representedObject = option
            choice.state = option.isOn ? .on : .off
            menu.addItem(choice)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
    }

    func show(_ status: Status) {
        line.title = status.text
        item.button?.image = Glyph(status).image
        item.button?.appearsDisabled = status == .claudeClosed
        item.button?.toolTip = status.text
        item.button?.setAccessibilityLabel("Quick write hands-free. \(status.text)")
    }

    @objc private func toggle(_ choice: NSMenuItem) {
        guard let option = choice.representedObject as? Option else { return }
        option.isOn.toggle()
        choice.state = option.isOn ? .on : .off
        onOption()
    }

    @objc private func copyLastDictation() { onCopyLast() }

    func menuNeedsUpdate(_ menu: NSMenu) { copyLast.isHidden = lastDictation().isEmpty }

    func menuDidClose(_ menu: NSMenu) { onClose() }
}
