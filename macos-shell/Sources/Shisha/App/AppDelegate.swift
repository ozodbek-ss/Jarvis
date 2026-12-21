import AppKit
import Carbon
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    private let settings = ShellSettings.shared
    private lazy var launcher = LauncherController()
    private lazy var search = SearchController()
    private lazy var dock = DockController()
    private lazy var control = ControlCenterController()
    private lazy var widgets = WidgetsController()
    private lazy var settingsWindow = SettingsWindowController()
    private lazy var menuBar = MenuBarController()
    private lazy var switcher = SwitcherController()
    private lazy var onboarding = OnboardingController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        AppCatalog.shared.reload()
        if settings.clipboardHistory { ClipboardHistory.shared.start() }
        wireUp()
        setupStatusItem()
        registerHotKeys()

        if settings.firstRunDone {
            startShell()
        } else {
            onboarding.onFinish = { [weak self] in self?.startShell() }
            onboarding.show()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Foydalanuvchi Dock'siz qolib ketmasin.
        if SystemActions.isSystemDockHidden { SystemActions.setSystemDockHidden(false) }
    }

    /// Qobiqning hamma qismlarini ishga tushiradi.
    private func startShell() {
        dock.start()
        menuBar.start()
        applySystemDockVisibility()
    }

    /// Bizning Dock yoqilgan bo'lsa, tizim Dock'ini yashiradi; aks holda qaytaradi.
    func applySystemDockVisibility() {
        let shouldHide = settings.hideSystemDock && settings.dockEnabled
        if shouldHide != SystemActions.isSystemDockHidden {
            SystemActions.setSystemDockHidden(shouldHide)
        }
    }

    /// Oynalar ochiq bo'lganda ⌘Q, ⌘W, ⌘C/⌘V ishlashi uchun asosiy menyu.
    private func setupMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Shisha")
        appMenu.addItem(withTitle: "Shisha sozlamalari…", action: #selector(openShellSettings), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Shisha'ni yashirish", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Shisha'dan chiqish", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Tahrirlash")
        edit.addItem(withTitle: "Bekor qilish", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Qaytarish", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Kesish", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Nusxalash", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Qo'yish", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Hammasini tanlash", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        let winItem = NSMenuItem()
        let win = NSMenu(title: "Oyna")
        win.addItem(withTitle: "Yopish", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        win.addItem(withTitle: "Kichraytirish", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winItem.submenu = win
        main.addItem(winItem)
        NSApp.mainMenu = main
        NSApp.windowsMenu = win
    }

    @objc private func openShellSettings() { settingsWindow.show(pane: nil) }

    // MARK: - Wiring

    private func wireUp() {
        search.onOpenLauncher = { [weak self] in self?.launcher.show() }
        search.onOpenControlCenter = { [weak self] in self?.control.show() }
        search.onOpenSettings = { [weak self] pane in self?.settingsWindow.show(pane: pane) }
        dock.onOpenLauncher = { [weak self] in self?.launcher.toggle() }
        control.onOpenWidgets = { [weak self] in self?.widgets.show() }
        control.onOpenSettings = { [weak self] in self?.settingsWindow.show(pane: nil) }
        menuBar.onSearch = { [weak self] in self?.search.toggle() }
        menuBar.onControlCenter = { [weak self] in self?.control.toggle() }
        menuBar.onWidgets = { [weak self] in self?.widgets.toggle() }
        menuBar.onShellSettings = { [weak self] in self?.settingsWindow.show(pane: nil) }
        settingsWindow.onDockVisibilityChanged = { [weak self] in self?.applySystemDockVisibility() }
    }

    private func registerHotKeys() {
        let center = HotKeyCenter.shared
        let option = UInt32(optionKey)
        let ctrlOpt = UInt32(controlKey) | option
        center.register(keyCode: UInt32(kVK_Space), modifiers: option) { [weak self] in self?.search.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_A), modifiers: option) { [weak self] in self?.launcher.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_C), modifiers: option) { [weak self] in self?.control.toggle() }
        center.register(keyCode: UInt32(kVK_ANSI_N), modifiers: option) { [weak self] in self?.widgets.toggle() }
        center.register(keyCode: UInt32(kVK_Tab), modifiers: option) { [weak self] in self?.switcher.advance() }
        center.register(keyCode: UInt32(kVK_Tab), modifiers: option | UInt32(shiftKey)) { [weak self] in
            self?.switcher.advance(backwards: true)
        }
        // Oynalarni joylashtirish (Sequoia/Tahoe uslubi)
        let tiles: [(Int, WindowTiler.Position)] = [
            (kVK_LeftArrow, .leftHalf), (kVK_RightArrow, .rightHalf),
            (kVK_UpArrow, .topHalf), (kVK_DownArrow, .bottomHalf),
            (kVK_Return, .fill), (kVK_ANSI_C, .center),
            (kVK_ANSI_U, .topLeft), (kVK_ANSI_I, .topRight),
            (kVK_ANSI_J, .bottomLeft), (kVK_ANSI_K, .bottomRight),
        ]
        for (key, position) in tiles {
            center.register(keyCode: UInt32(key), modifiers: ctrlOpt) { [weak self] in
                guard self?.settings.windowTiling == true else { return }
                WindowTiler.tileFrontWindow(position)
            }
        }
    }

    // MARK: - Menu bar (zaxira ikonka — Shisha menyu satri o'chirilganda ko'rinadi)

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "circle.hexagongrid.fill", accessibilityDescription: "Shisha")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.addItem(menuItem("Spotlight", key: " ", action: #selector(openSearch)))
        menu.addItem(menuItem("Ilovalar", key: "a", action: #selector(openLauncher)))
        menu.addItem(menuItem("Boshqaruv markazi", key: "c", action: #selector(openControl)))
        menu.addItem(menuItem("Bildirishnomalar va vidjetlar", key: "n", action: #selector(openWidgets)))
        menu.addItem(.separator())
        menu.addItem(menuItem("Shisha sozlamalari…", key: ",", action: #selector(openSettings), modifiers: [.command]))
        menu.addItem(.separator())
        menu.addItem(menuItem("Shisha'dan chiqish", key: "q", action: #selector(quit), modifiers: [.command]))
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
    @objc private func openWidgets() { widgets.show() }
    @objc private func openSettings() { settingsWindow.show(pane: nil) }
    @objc private func quit() { NSApp.terminate(nil) }
}
