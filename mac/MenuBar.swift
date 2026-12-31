import AppKit

/// Shows the status as an icon and as the first line of the menu.
final class MenuBar: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let line = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    var onClose = {}

    override init() {
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(line)
        menu.addItem(.separator())
        for s in ["Double-tap Fn, or hold Fn and press Space, to lock", "Press Fn once to finish, Fn+Esc to cancel"] {
            menu.addItem(withTitle: s, action: nil, keyEquivalent: "")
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

    func menuDidClose(_ menu: NSMenu) { onClose() }
}
