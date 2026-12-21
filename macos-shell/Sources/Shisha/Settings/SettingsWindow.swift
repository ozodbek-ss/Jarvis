import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// Sozlamalar oynasidagi "jonli" tizim holati.
@MainActor
final class SettingsModel: ObservableObject {
    @Published var pane: SettingsPane = .appearance
    @Published var search = ""

    @Published var wifiOn = false
    @Published var wifiName: String?
    @Published var ipAddress: String?
    @Published var bluetoothOn: Bool?
    @Published var bluetoothDevices: [BluetoothDeviceInfo] = []
    @Published var volume: Double = 0.5
    @Published var muted = false
    @Published var outputDevice: String?
    @Published var brightness: Double?
    @Published var darkMode = false
    @Published var accent: SystemAccent = .multicolor
    @Published var battery: BatteryState?
    @Published var health = BatteryHealth(cycleCount: nil, maxCapacityPercent: nil, condition: nil)
    @Published var launchAtLogin = false
    @Published var loginError: String?
    @Published var axTrusted = false
    @Published var diskFree: Int64 = 0
    @Published var diskTotal: Int64 = 1
    @Published var wallpaperStatus: String?
    @Published var currentWallpaper: URL?

    var onDockVisibilityChanged: (() -> Void)?

    func refresh() {
        wifiOn = SystemWiFi.isOn
        wifiName = SystemWiFi.networkName
        ipAddress = NetworkInfo.ipv4("en0") ?? NetworkInfo.ipv4("en1")
        bluetoothOn = SystemBluetooth.isOn
        if pane == .bluetooth { bluetoothDevices = SystemBluetooth.pairedDevices }
        volume = SystemAudio.volume
        muted = SystemAudio.muted
        outputDevice = SystemAudio.outputDeviceName
        brightness = SystemBrightness.current
        darkMode = SystemAppearance.isDark
        accent = SystemAccent.current
        battery = SystemBattery.state
        if pane == .battery { health = SystemBattery.health }
        launchAtLogin = SMAppService.mainApp.status == .enabled
        axTrusted = AX.isTrusted
        let d = SystemStats.disk()
        diskFree = d.free
        diskTotal = max(1, d.total)
        if let screen = NSScreen.main { currentWallpaper = NSWorkspace.shared.desktopImageURL(for: screen) }
    }

    // MARK: Amallar

    func setWiFi(_ on: Bool) { SystemWiFi.set(on); wifiOn = SystemWiFi.isOn; wifiName = SystemWiFi.networkName }

    func setBluetooth(_ on: Bool) {
        SystemBluetooth.set(on)
        bluetoothOn = on
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.bluetoothOn = SystemBluetooth.isOn
            self?.bluetoothDevices = SystemBluetooth.pairedDevices
        }
    }

    func setVolume(_ v: Double) { volume = v; SystemAudio.volume = v; muted = SystemAudio.muted }
    func setMuted(_ m: Bool) { SystemAudio.muted = m; muted = SystemAudio.muted }
    func setBrightness(_ v: Double) { brightness = v; SystemBrightness.set(v) }

    func setDark(_ dark: Bool) {
        darkMode = dark
        DispatchQueue.global(qos: .userInitiated).async {
            SystemAppearance.setDark(dark)
            DispatchQueue.main.async { [weak self] in self?.darkMode = SystemAppearance.isDark }
        }
    }

    func setAccent(_ a: SystemAccent) { accent = a; a.apply() }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Bo'lmadi: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setWallpaper(_ variant: TahoeWallpaper.Variant) {
        wallpaperStatus = "Chizilmoqda…"
        DispatchQueue.main.async { [weak self] in
            if let error = TahoeWallpaper.install(variant) {
                self?.wallpaperStatus = "Bo'lmadi: \(error)"
            } else {
                ShellSettings.shared.wallpaperVariant = variant.rawValue
                self?.wallpaperStatus = nil
                self?.refresh()
            }
        }
    }

    func chooseWallpaperFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.prompt = "Tanlash"
        panel.message = "Oboy uchun rasm tanlang"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        for screen in NSScreen.screens {
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
        }
        refresh()
    }
}

/// Tahoe Tizim sozlamalari oynasi: suzuvchi shisha yon panel va o'ngda bo'lim.
struct SettingsRootView: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var settings: ShellSettings

    private var filteredGroups: [[SettingsPane]] {
        let q = model.search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return SettingsPane.groups }
        return SettingsPane.groups
            .map { $0.filter { $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) } }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 230)
                .padding(.vertical, 8)
                .padding(.leading, 8)
            ScrollView {
                SettingsPaneView(pane: model.pane, model: model, settings: settings)
                    .padding(.horizontal, 24)
                    .padding(.top, 44)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
            }
            .id(model.pane)
        }
        .frame(minWidth: 820, minHeight: 600)
        .background(VisualEffect(material: .windowBackground, blending: .behindWindow).ignoresSafeArea())
        .onChange(of: model.pane) { _, _ in model.refresh() }
        .onAppear { model.refresh() }
    }

    private var sidebar: some View {
        VStack(spacing: 10) {
            Spacer().frame(height: 30) // oyna tugmalari uchun joy
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Qidirish", text: $model.search).textFieldStyle(.plain)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.07)))
            .padding(.horizontal, 10)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    userCard
                    ForEach(Array(filteredGroups.enumerated()), id: \.offset) { _, group in
                        Spacer().frame(height: 10)
                        ForEach(group) { pane in sidebarRow(pane) }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
            }
        }
        .liquidGlass(cornerRadius: 20, material: .sidebar, shadow: false)
    }

    private var userCard: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(LinearGradient(colors: [.gray.opacity(0.6), .gray], startPoint: .top, endPoint: .bottom))
                Text(initials).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text(NSFullUserName()).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text("Foydalanuvchi").font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
    }

    private var initials: String {
        let parts = NSFullUserName().split(separator: " ").prefix(2)
        let s = parts.compactMap { $0.first }.map(String.init).joined()
        return s.isEmpty ? "?" : s.uppercased()
    }

    private func sidebarRow(_ pane: SettingsPane) -> some View {
        let selected = model.pane == pane
        return Button {
            model.pane = pane
        } label: {
            HStack(spacing: 8) {
                PaneIcon(pane: pane, size: 22)
                Text(pane.title)
                    .font(.system(size: 13))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(selected ? Color.accentColor : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    var onDockVisibilityChanged: (() -> Void)? {
        didSet { model.onDockVisibilityChanged = onDockVisibilityChanged }
    }

    private let model = SettingsModel()
    private var window: NSWindow?

    func show(pane: String?) {
        if let p = SettingsPane.from(pane) { model.pane = p }
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 880, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            w.title = "Sozlamalar"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isOpaque = false
            w.backgroundColor = .clear
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(rootView: SettingsRootView(model: model, settings: ShellSettings.shared))
            w.center()
            window = w
        }
        // Oyna ochiq bo'lganda ilova oddiy ilova kabi ko'rinsin (⌘Tab va Dock'da).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        model.refresh()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
