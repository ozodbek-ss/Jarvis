import AppKit
import Combine
import SwiftUI

/// Tahoe 26 menyu satri modeli: faol ilova va uning menyulari.
@MainActor
final class MenuBarModel: NSObject, ObservableObject {
    @Published private(set) var appName = "Finder"
    @Published private(set) var menuTitles: [String] = []
    @Published private(set) var axTrusted = AX.isTrusted
    @Published private(set) var now = Date()
    @Published private(set) var battery: BatteryState?
    @Published private(set) var wifiOn = false

    private(set) var frontPID: pid_t = 0
    private var clock: Timer?

    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        let t = Timer(timeInterval: 5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        t.tolerance = 1
        RunLoop.main.add(t, forMode: .common)
        clock = t
        tick()
        updateFrontApp(NSWorkspace.shared.frontmostApplication)
    }

    @objc private func tick() {
        now = Date()
        battery = SystemBattery.state
        wifiOn = SystemWiFi.isOn
        let trusted = AX.isTrusted
        if trusted != axTrusted {
            axTrusted = trusted
            reloadMenus()
        }
    }

    @objc private func appActivated(_ note: Notification) {
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        updateFrontApp(app)
    }

    private func updateFrontApp(_ app: NSRunningApplication?) {
        guard let app, app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        frontPID = app.processIdentifier
        appName = app.localizedName ?? "Ilova"
        reloadMenus()
    }

    func reloadMenus() {
        guard axTrusted, let bar = AX.menuBar(pid: frontPID) else {
            menuTitles = []
            return
        }
        // 0 — Apple menyusi, 1 — ilova nomi menyusi.
        let titles = AX.children(bar).compactMap { item -> String? in AX.attribute(item, kAXTitleAttribute) }
        menuTitles = Array(titles.dropFirst(2))
    }

    /// i-chi menyu elementi (0 = ilova menyusi).
    func menuBarItem(at index: Int) -> AXUIElement? {
        guard let bar = AX.menuBar(pid: frontPID) else { return nil }
        let items = AX.children(bar)
        let real = index + 1
        return items.indices.contains(real) ? items[real] : nil
    }
}

struct MenuBarView: View {
    @ObservedObject var model: MenuBarModel
    var onSystemMenu: (CGRect) -> Void
    var onAppMenu: (Int, CGRect) -> Void
    var onSearch: () -> Void
    var onControlCenter: () -> Void
    var onJarvis: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            item(symbol: "applelogo", bold: false) { onSystemMenu($0) }
                .padding(.leading, 8)
            item(title: model.appName, bold: true) { onAppMenu(0, $0) }
            if model.axTrusted {
                ForEach(Array(model.menuTitles.enumerated()), id: \.offset) { index, title in
                    item(title: title) { onAppMenu(index + 1, $0) }
                }
            } else {
                item(title: "Menyular uchun ruxsat bering…") { _ in AX.requestTrust() }
                    .opacity(0.8)
            }
            Spacer(minLength: 10)
            item(symbol: "sparkles") { _ in onJarvis() }
            if let b = model.battery {
                item(title: "\(b.percent)%", trailingSymbol: b.charging ? "battery.100.bolt" : batterySymbol(b.percent)) { _ in onControlCenter() }
            }
            item(symbol: model.wifiOn ? "wifi" : "wifi.slash") { _ in onControlCenter() }
            item(symbol: "magnifyingglass") { _ in onSearch() }
            item(symbol: "switch.2") { _ in onControlCenter() }
            item(title: clockText) { _ in onControlCenter() }
                .padding(.trailing, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            // Ostidagi tizim menyu satri ko'rinmasligi uchun kuchli xiralashtirish,
            // ustidan Tahoe'dagidek yengil, deyarli shaffof tus.
            ZStack {
                VisualEffect(material: .menu)
                LinearGradient(colors: [Color.black.opacity(0.22), Color.black.opacity(0.10)],
                               startPoint: .top, endPoint: .bottom)
            }
        )
        .environment(\.colorScheme, .dark)
    }

    private var clockText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "uz_Latn_UZ")
        f.dateFormat = "EEE d-MMM  HH:mm"
        return f.string(from: model.now)
    }

    private func batterySymbol(_ p: Int) -> String {
        switch p {
        case ..<13: return "battery.0"
        case ..<38: return "battery.25"
        case ..<63: return "battery.50"
        case ..<88: return "battery.75"
        default: return "battery.100"
        }
    }

    private func item(title: String? = nil, symbol: String? = nil, trailingSymbol: String? = nil,
                      bold: Bool = false, action: @escaping (CGRect) -> Void) -> some View {
        MenuBarItemView(title: title, symbol: symbol, trailingSymbol: trailingSymbol, bold: bold, action: action)
    }
}

private struct MenuBarItemView: View {
    let title: String?
    let symbol: String?
    let trailingSymbol: String?
    let bold: Bool
    let action: (CGRect) -> Void

    @State private var hover = false
    @State private var frame: CGRect = .zero

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13.5, weight: .medium)) }
            if let title { Text(title).font(.system(size: 13, weight: bold ? .bold : .medium)) }
            if let trailingSymbol { Image(systemName: trailingSymbol).font(.system(size: 14)) }
        }
        .foregroundStyle(Color.white)
        .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
        .padding(.horizontal, 9)
        .frame(maxHeight: .infinity)
        .background(
            Capsule()
                .fill(Color.white.opacity(hover ? 0.18 : 0))
                .padding(.vertical, 2)
        )
        .background(GeometryReader { g in
            Color.clear
                .onAppear { frame = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { _, f in frame = f }
        })
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { action(frame) }
    }
}

/// Ekran tepasidagi panel — tizim menyu satrini qoplaydi.
@MainActor
final class MenuBarController: NSObject {
    var onSearch: (() -> Void)?
    var onControlCenter: (() -> Void)?
    var onJarvis: (() -> Void)?
    var onShellSettings: (() -> Void)?

    private let model = MenuBarModel()
    private let bridge = AXMenuBridge()
    private var floating: FloatingPanel?
    private var cancellables = Set<AnyCancellable>()

    func start() {
        let p = FloatingPanel(size: NSSize(width: 1440, height: 24), keyable: false) {
            MenuBarView(
                model: self.model,
                onSystemMenu: { [weak self] rect in self?.showSystemMenu(at: rect) },
                onAppMenu: { [weak self] index, rect in self?.showAppMenu(index, at: rect) },
                onSearch: { [weak self] in self?.onSearch?() },
                onControlCenter: { [weak self] in self?.onControlCenter?() },
                onJarvis: { [weak self] in self?.onJarvis?() }
            )
        }
        p.hideOnResignKey = false
        p.panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 1)
        p.panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        floating = p

        ShellSettings.shared.$menuBarEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)
        NotificationCenter.default.addObserver(self, selector: #selector(layoutNotification),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if !AX.isTrusted { AX.requestTrust() }
    }

    @objc private func layoutNotification() { layout() }

    private func layout() {
        guard let floating, let screen = NSScreen.screens.first else { return }
        guard ShellSettings.shared.menuBarEnabled else { floating.hide(); return }
        let height = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        let frame = NSRect(x: screen.frame.minX, y: screen.frame.maxY - height,
                           width: screen.frame.width, height: height)
        floating.show(frame: frame, animated: false)
    }

    /// SwiftUI global koordinatasini ekran nuqtasiga (menyu ostiga) aylantiradi.
    private func menuPoint(for rect: CGRect) -> NSPoint {
        guard let panel = floating?.panel else { return NSEvent.mouseLocation }
        return NSPoint(x: panel.frame.minX + rect.minX, y: panel.frame.minY - 2)
    }

    private func showAppMenu(_ index: Int, at rect: CGRect) {
        model.reloadMenus()
        guard let item = model.menuBarItem(at: index) else {
            if !AX.isTrusted { AX.requestTrust() }
            return
        }
        let menu = bridge.buildMenu(from: item)
        guard !menu.items.isEmpty else { return }
        menu.popUp(positioning: nil, at: menuPoint(for: rect), in: nil)
    }

    private func showSystemMenu(at rect: CGRect) {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        add("Bu Mac haqida", #selector(aboutMac))
        menu.addItem(.separator())
        add("Tizim sozlamalari…", #selector(systemSettings))
        add("App Store…", #selector(appStore))
        add("Jarvis Shell sozlamalari…", #selector(shellSettings))
        menu.addItem(.separator())
        add("Majburan chiqish…", #selector(forceQuit))
        menu.addItem(.separator())
        add("Uyqu", #selector(sleepMac))
        add("Qayta yuklash…", #selector(restart))
        add("O'chirish…", #selector(shutDown))
        menu.addItem(.separator())
        add("Ekranni qulflash", #selector(lock))
        add("Tizimdan chiqish…", #selector(logOut))
        menu.popUp(positioning: nil, at: menuPoint(for: rect), in: nil)
    }

    @objc private func aboutMac() { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/System Information.app")) }
    @objc private func systemSettings() { SystemActions.openSystemSettings() }
    @objc private func appStore() { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/App Store.app")) }
    @objc private func shellSettings() { onShellSettings?() }
    @objc private func forceQuit() { SystemActions.run("/usr/bin/open", ["-b", "com.apple.ActivityMonitor"]) }
    @objc private func sleepMac() { SystemActions.sleep() }
    @objc private func restart() { SystemActions.systemEvents("restart") }
    @objc private func shutDown() { SystemActions.systemEvents("shut down") }
    @objc private func lock() { SystemActions.lockScreen() }
    @objc private func logOut() { SystemActions.systemEvents("log out") }
}
