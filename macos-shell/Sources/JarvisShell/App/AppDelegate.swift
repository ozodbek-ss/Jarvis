import AppKit
import Carbon

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    private let settings = ShellSettings.shared
    private lazy var launcher = LauncherController()
    private lazy var search = SearchController()
    private lazy var dock = DockController()
    private lazy var control = ControlCenterController()
    private lazy var jarvis = JarvisController()
    private lazy var settingsWindow = SettingsWindowController()
    private lazy var menuBar = MenuBarController()
    private lazy var switcher = SwitcherController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppCatalog.shared.reload()
        ClipboardHistory.shared.start()
        wireUp()
        setupStatusItem()
        registerHotKeys()
        dock.start()
        menuBar.start()
        applySystemDockVisibility()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Foydalanuvchi Dock'siz qolib ketmasin.
        if SystemActions.isSystemDockHidden { SystemActions.setSystemDockHidden(false) }
    }

    /// Bizning Dock yoqilgan bo'lsa, tizim Dock'ini yashiradi; aks holda qaytaradi.
    func applySystemDockVisibility() {
        let shouldHide = settings.hideSystemDock && settings.dockEnabled
        if shouldHide != SystemActions.isSystemDockHidden {
            SystemActions.setSystemDockHidden(shouldHide)
        }
    }

    // MARK: - Wiring

    private func wireUp() {
        search.onOpenLauncher = { [weak self] in self?.launcher.show() }
        search.onAskJarvis = { [weak self] question in self?.jarvis.show(asking: question) }
        search.onOpenControlCenter = { [weak self] in self?.control.show() }
        dock.onOpenLauncher = { [weak self] in self?.launcher.toggle() }
        control.onOpenJarvis = { [weak self] in self?.jarvis.show(asking: nil) }
        control.onOpenSettings = { [weak self] in self?.settingsWindow.show() }
        menuBar.onSearch = { [weak self] in self?.search.toggle() }
        menuBar.onControlCenter = { [weak self] in self?.control.toggle() }
        menuBar.onJarvis = { [weak self] in self?.jarvis.toggle() }
        menuBar.onShellSettings = { [weak self] in self?.settingsWindow.show() }
    }

    private func registerHotKeys() {
        let center = HotKeyCenter.shared
        let option = UInt32(optionKey)
        center.register(keyCode: UInt32(kVK_Space), modifiers: option) { [weak self] in self?.search.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_A), modifiers: option) { [weak self] in self?.launcher.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_C), modifiers: option) { [weak self] in self?.control.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_J), modifiers: option) { [weak self] in self?.jarvis.toggle() }
        center.register(keyCode: UInt32(kVK_Tab), modifiers: option) { [weak self] in self?.switcher.advance() }
        center.register(keyCode: UInt32(kVK_Tab), modifiers: option | UInt32(shiftKey)) { [weak self] in
            self?.switcher.advance(backwards: true)
        }
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "circle.hexagongrid.fill", accessibilityDescription: "Jarvis Shell")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.addItem(menuItem("Qidiruv", key: " ", action: #selector(openSearch)))
        menu.addItem(menuItem("Ilovalar", key: "a", action: #selector(openLauncher)))
        menu.addItem(menuItem("Boshqaruv markazi", key: "c", action: #selector(openControl)))
        menu.addItem(menuItem("Jarvis", key: "j", action: #selector(openJarvis)))
        menu.addItem(.separator())
        let dockItem = NSMenuItem(title: "Dock'ni ko'rsatish", action: #selector(toggleDock), keyEquivalent: "")
        dockItem.target = self
        menu.addItem(dockItem)
        menu.addItem(menuItem("Sozlamalar…", key: ",", action: #selector(openSettings), modifiers: [.command]))
        menu.addItem(.separator())
        menu.addItem(menuItem("Jarvis Shell'dan chiqish", key: "q", action: #selector(quit), modifiers: [.command]))
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    private func menuItem(_ title: String, key: String, action: Selector,
                          modifiers: NSEvent.ModifierFlags = [.option]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        return item
    }

    @objc private func openSearch() { search.show() }
    @objc private func openLauncher() { launcher.show() }
    @objc private func openControl() { control.show() }
    @objc private func openJarvis() { jarvis.show(asking: nil) }
    @objc private func openSettings() { settingsWindow.show() }
    @objc private func toggleDock() {
        settings.dockEnabled.toggle()
        applySystemDockVisibility()
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

extension AppDelegate: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        for item in menu.items where item.action == #selector(toggleDock) {
            item.state = settings.dockEnabled ? .on : .off
        }
    }
}
