import AppKit
import CoreServices

/// A mark laid over the menu bar button: the warning sign, the update dot. Clicks pass through it to the button underneath.
private final class Badge: NSImageView {
    /// From the symbol's middle to the mark's, y downwards.
    var offset = NSPoint.zero

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Read from the button on every resize: its width is not fixed, the eye's seconds pin it narrower.
    override func resize(withOldSuperviewSize oldSize: NSSize) {
        guard let button = superview as? NSButton, let cell = button.cell, let size = image?.size else { return }
        let symbol = cell.imageRect(forBounds: button.bounds)
        frame = NSRect(x: symbol.midX + offset.x - size.width / 2, y: button.bounds.midY + offset.y - size.height / 2, width: size.width, height: size.height)
    }
}

/// The menu bar item, the Dock behaviour, and the rule that only the menu bar item can quit the app.
final class StatusMenu: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel()
    private lazy var panel = Panel(model: model)
    private lazy var historyMenu = HistoryMenu(model: model)
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var quitFromMenu = false
    private var shownSymbol = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        NSApp.mainMenu = Self.mainMenu()

        model.stateChanged = { [weak self] in self?.refreshItem() }
        model.onHotkey = { [weak self] in self?.historyMenu.popUp() }
        model.openPanel = { [weak self] in self?.panel.show() }
        Diagnostics.start()
        model.start()
        refreshItem()
        if model.cannotRecord || !model.trusted { panel.show() }
    }

    private func refreshItem() {
        // For the seconds of a private copy the symbol says that nothing is being recorded.
        let symbol = model.copyingPrivately ? "eye.slash" : "doc.on.clipboard"
        if shownSymbol != symbol {
            shownSymbol = symbol
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: model.copyingPrivately ? "Vassago, private copy" : "Vassago")
            // No scale of the eye is exactly as wide as the clipboard, and the items beside this one would move. So while
            // the eye shows, the length is pinned to what the clipboard takes; the small eye fits inside it.
            statusItem.length = model.copyingPrivately ? statusItem.button?.fittingSize.width ?? NSStatusItem.variableLength : NSStatusItem.variableLength
            statusItem.button?.image = model.copyingPrivately ? image?.withSymbolConfiguration(NSImage.SymbolConfiguration(scale: .small)) : image
        }
        let latest = model.availableVersion == nil
        if updateDot.isHidden != latest { updateDot.isHidden = latest }
        let fine = model.trusted && !model.cannotRecord
        if warningBadge.isHidden != fine { warningBadge.isHidden = fine }
    }

    /// A small yellow sign at the lower right of the symbol while a permission is missing.
    private lazy var warningBadge: NSView = {
        let size = NSImage.SymbolConfiguration(pointSize: 8, weight: .black)
        // Its own colours: left as a template it would take the menu bar's text colour.
        let colors = NSImage.SymbolConfiguration(paletteColors: [.black, .systemYellow])
        return badge("exclamationmark.triangle.fill", "Permission missing", size.applying(colors), offset: NSPoint(x: 7, y: 7))
    }()

    /// A dot in the symbol's colour, in the margin at its upper right, while a newer release is waiting.
    private lazy var updateDot = badge("circle.fill", "Update available", NSImage.SymbolConfiguration(pointSize: 4, weight: .regular), offset: NSPoint(x: 11, y: -6))

    /// A view of its own laid over the button. It takes no room, so the symbol and the items beside this one stay where they are.
    private func badge(_ symbol: String, _ description: String, _ configuration: NSImage.SymbolConfiguration, offset: NSPoint) -> NSView {
        let badge = Badge()
        badge.offset = offset
        badge.image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)?.withSymbolConfiguration(configuration)
        statusItem.button?.addSubview(badge)
        badge.resize(withOldSuperviewSize: .zero)
        return badge
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        historyMenu.addPermissionRows(to: menu)
        if let version = model.availableVersion {
            add("Version \(version.text) Available…", #selector(openReleasePage), to: menu)
            menu.addItem(.separator())
        }
        historyMenu.addClips(to: menu, limit: 9)
        menu.addItem(.separator())
        add("Open Vassago…", #selector(openPanel), to: menu)
        add("Clear History…", #selector(clearHistory), to: menu)
        add("Check for Updates…", #selector(checkForUpdates), to: menu)
        add("Diagnostics…", #selector(openDiagnostics), to: menu)
        menu.addItem(.separator())
        add("Quit Vassago", #selector(quit), to: menu)
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }

    @objc private func openPanel() {
        panel.show()
    }

    @objc private func clearHistory() {
        model.clearHistory()
    }

    @objc private func checkForUpdates() {
        model.checkForUpdates()
    }

    @objc private func openDiagnostics() {
        model.showDiagnostics()
        panel.show()
    }

    @objc private func openReleasePage() {
        model.openReleasePage()
    }

    @objc private func quit() {
        quitFromMenu = true
        NSApp.terminate(nil)
    }

    // MARK: Dock and quitting

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.show()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if quitFromMenu || Self.systemIsShuttingDown() {
            // In the unified log, a start with no quit before it was a crash or a force-quit.
            Diagnostics.note("[app] quitting")
            return .terminateNow
        }
        // The Dock's Quit, like any other request to quit, only puts the panel away.
        panel.close()
        return .terminateCancel
    }

    /// Logout, restart and shutdown must still be able to quit the app.
    private static func systemIsShuttingDown() -> Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        guard let reason = event?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason))?.enumCodeValue else { return false }
        let systemWide = [kAELogOut, kAEReallyLogOut, kAERestart, kAEShutDown, kAEShowRestartDialog, kAEShowShutdownDialog]
        return systemWide.map { OSType($0) }.contains(reason)
    }

    /// No Quit item on purpose.
    private static func mainMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "Hide Vassago", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Close Panel", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        // With no Quit item, ⌘Q would do nothing at all. An unlisted second shortcut makes it close the panel.
        let alsoClose = app.addItem(withTitle: "Close Panel", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "q")
        alsoClose.isHidden = true
        alsoClose.allowsKeyEquivalentWhenHidden = true

        // The panel's search field gets ⌘X, ⌘C, ⌘V and ⌘A only through a menu.
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let main = NSMenu()
        for menu in [app, edit] {
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }
}
