import AppKit
import SwiftUI

/// Har bir bo'limning tarkibi.
struct SettingsPaneView: View {
    let pane: SettingsPane
    @ObservedObject var model: SettingsModel
    @ObservedObject var settings: ShellSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch pane {
            case .wifi: wifi
            case .bluetooth: bluetooth
            case .network: network
            case .general: general
            case .appearance: appearance
            case .controlCenter: controlCenter
            case .menuBar: menuBar
            case .spotlight: spotlight
            case .dock: dock
            case .displays: displays
            case .wallpaper: wallpaper
            case .sound: sound
            case .battery: battery
            case .notifications: notifications
            case .privacy: privacy
            case .keyboard: keyboard
            case .windows: windows
            case .storage: storage
            case .about: about
            }
        }
    }

    private func system(_ paneID: String) -> () -> Void {
        { SystemActions.openSystemSettings(paneID) }
    }

    // MARK: - Tarmoq

    @ViewBuilder private var wifi: some View {
        PaneHeader(pane: .wifi) {
            Toggle("", isOn: Binding(get: { model.wifiOn }, set: { model.setWiFi($0) }))
                .toggleStyle(.switch).labelsHidden()
        }
        if model.wifiOn {
            SettingsGroup(title: "Joriy tarmoq") {
                SettingsRow(title: model.wifiName ?? "Ulangan", subtitle: model.ipAddress.map { "IP: \($0)" },
                            symbol: "wifi", symbolColor: .blue) {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                }
            }
            if model.wifiName == nil {
                Text("Tarmoq nomini ko'rish uchun Sonoma joylashuv ruxsatini talab qiladi.")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
        }
        SettingsGroup {
            LinkRow(title: "Boshqa tarmoqlar va batafsil…", action: system("com.apple.wifi-settings-extension"))
        }
    }

    @ViewBuilder private var bluetooth: some View {
        PaneHeader(pane: .bluetooth) {
            if let on = model.bluetoothOn {
                Toggle("", isOn: Binding(get: { on }, set: { model.setBluetooth($0) }))
                    .toggleStyle(.switch).labelsHidden()
            }
        }
        if model.bluetoothOn == true {
            SettingsGroup(title: "Mening qurilmalarim") {
                if model.bluetoothDevices.isEmpty {
                    SettingsRow(title: "Ulangan qurilmalar yo'q")
                }
                ForEach(model.bluetoothDevices) { d in
                    SettingsRow(title: d.name, subtitle: d.connected ? "Ulangan" : "Ulanmagan",
                                symbol: "dot.radiowaves.left.and.right",
                                symbolColor: d.connected ? .blue : .secondary)
                }
            }
        }
        SettingsGroup {
            LinkRow(title: "Yangi qurilma ulash…", action: system("com.apple.BluetoothSettings"))
        }
    }

    @ViewBuilder private var network: some View {
        PaneHeader(pane: .network)
        SettingsGroup {
            SettingsRow(title: "Wi-Fi", subtitle: model.wifiOn ? "Ulangan" : "O'chirilgan",
                        symbol: "wifi", symbolColor: model.wifiOn ? .green : .secondary) {
                Text(model.ipAddress ?? "—").foregroundStyle(.secondary)
            }
            ValueRow(title: "Kompyuter nomi", value: Host.current().localizedName ?? "Mac")
        }
        SettingsGroup {
            LinkRow(title: "Tarmoq sozlamalari…", action: system("com.apple.Network-Settings.extension"))
            LinkRow(title: "VPN…", action: system("com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension"))
        }
    }

    // MARK: - Umumiy

    @ViewBuilder private var general: some View {
        PaneHeader(pane: .general)
        SettingsGroup {
            Button { model.pane = .about } label: {
                SettingsRow(title: "Bu Mac haqida", symbol: "laptopcomputer", symbolColor: .gray) {
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            LinkRow(title: "Dasturiy ta'minotni yangilash", action: system("com.apple.Software-Update-Settings.extension"))
            Button { model.pane = .storage } label: {
                SettingsRow(title: "Xotira", symbol: "internaldrive", symbolColor: .gray) {
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        SettingsGroup(title: "Shisha") {
            ToggleRow(title: "Kompyuter yoqilganda ishga tushirish",
                      isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            if let e = model.loginError {
                SettingsRow(title: e, symbol: "exclamationmark.triangle.fill", symbolColor: .orange)
            }
            SettingsRow(title: "Xush kelibsiz oynasini qayta ko'rsatish") {
                Button("Ko'rsatish") {
                    settings.firstRunDone = false
                    NSApp.terminate(nil)
                }
            }
        }
        SettingsGroup {
            LinkRow(title: "Til va mintaqa", action: system("com.apple.Localization-Settings.extension"))
            LinkRow(title: "Sana va vaqt", action: system("com.apple.Date-Time-Settings.extension"))
            LinkRow(title: "Ulashish", action: system("com.apple.Sharing-Settings.extension"))
            LinkRow(title: "Vaqt mashinasi (Time Machine)", action: system("com.apple.Time-Machine-Settings.extension"))
        }
    }

    // MARK: - Ko'rinish

    @ViewBuilder private var appearance: some View {
        PaneHeader(pane: .appearance)
        SettingsGroup(title: "Ko'rinish") {
            HStack(spacing: 22) {
                appearanceCard(title: "Yorug'", dark: false)
                appearanceCard(title: "Qorong'i", dark: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
        }
        SettingsGroup(title: "Urg'u rangi", footer: "Ba'zi ilovalar yangi rangni qayta ochilgandan keyin ko'rsatadi.") {
            HStack(spacing: 12) {
                ForEach(SystemAccent.allCases) { a in
                    Button { model.setAccent(a) } label: {
                        ZStack {
                            if a == .multicolor {
                                Circle().fill(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .pink, .red],
                                                              center: .center))
                            } else {
                                Circle().fill(a.color)
                            }
                            if model.accent == a { Circle().fill(Color.white).frame(width: 6, height: 6) }
                        }
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(model.accent == a ? 0.5 : 0.1), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help(a.title)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        SettingsGroup(title: "Shisha (Liquid Glass)") {
            SettingsRow(title: "Uslub") {
                Picker("", selection: $settings.glassTint) {
                    Text("Shaffof").tag("clear")
                    Text("Rangli").tag("tinted")
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 180)
            }
            ToggleRow(title: "Yengil effektlar", subtitle: "Kuchsiz grafikada (UHD 617) tezroq ishlaydi", isOn: $settings.reduceEffects)
        }
    }

    private func appearanceCard(title: String, dark: Bool) -> some View {
        let selected = model.darkMode == dark
        return Button { model.setDark(dark) } label: {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: dark ? [Color(white: 0.18), Color(white: 0.05)] : [Color(white: 0.98), Color(white: 0.85)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(dark ? Color.white.opacity(0.35) : Color.black.opacity(0.25)).frame(width: 40, height: 5)
                            Capsule().fill(Color.accentColor).frame(width: 26, height: 5)
                        }
                        .padding(10)
                    }
                    .frame(width: 112, height: 72)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: selected ? 3 : 1)
                    )
                Text(title).font(.system(size: 12, weight: selected ? .semibold : .regular))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Boshqaruv markazi va menyu satri

    @ViewBuilder private var controlCenter: some View {
        PaneHeader(pane: .controlCenter)
        SettingsGroup(title: "Modullar", footer: "Boshqaruv markazini ⌥C yoki menyu satridagi belgi bilan oching.") {
            SettingsRow(title: "Wi-Fi", symbol: "wifi", symbolColor: .blue) { Text("Doim").foregroundStyle(.secondary) }
            SettingsRow(title: "Bluetooth", symbol: "dot.radiowaves.left.and.right", symbolColor: .blue) { Text("Doim").foregroundStyle(.secondary) }
            SettingsRow(title: "Displey", symbol: "sun.max.fill", symbolColor: .orange) { Text("Doim").foregroundStyle(.secondary) }
            SettingsRow(title: "Tovush", symbol: "speaker.wave.2.fill", symbolColor: .red) { Text("Doim").foregroundStyle(.secondary) }
            SettingsRow(title: "Qorong'i rejim", symbol: "moon.fill", symbolColor: .indigo) { Text("Doim").foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private var menuBar: some View {
        PaneHeader(pane: .menuBar)
        SettingsGroup(footer: "Tahoe uslubidagi shaffof menyu satri tizim satri ustida turadi. Boshqa ilovalarning menyu satridagi belgilari uning ostida qoladi.") {
            ToggleRow(title: "Shisha menyu satri", isOn: $settings.menuBarEnabled)
            ToggleRow(title: "Soatda soniyalarni ko'rsatish", isOn: $settings.clockSeconds)
        }
    }

    // MARK: - Spotlight

    @ViewBuilder private var spotlight: some View {
        PaneHeader(pane: .spotlight)
        SettingsGroup(title: "Qidiruv") {
            ValueRow(title: "Spotlight'ni ochish", value: "⌥ Space")
            ValueRow(title: "Rejimlar", value: "⌘1 Ilovalar · ⌘2 Fayllar · ⌘3 Amallar · ⌘4 Bufer")
        }
        SettingsGroup(title: "Bufer tarixi", footer: "Matnlar faqat xotirada saqlanadi va Shisha yopilganda o'chadi. Parol menejerlaridan nusxalangan ma'lumot saqlanmaydi.") {
            ToggleRow(title: "Bufer tarixini saqlash", isOn: $settings.clipboardHistory)
            SettingsRow(title: "Tarixni tozalash") {
                Button("Tozalash") { ClipboardHistory.shared.clear() }
            }
        }
    }

    // MARK: - Dock

    @ViewBuilder private var dock: some View {
        PaneHeader(pane: .dock)
        SettingsGroup(title: "Dock") {
            SettingsRow(title: "O'lcham") {
                HStack {
                    Image(systemName: "square.fill").font(.system(size: 8)).foregroundStyle(.secondary)
                    Slider(value: $settings.dockIconSize, in: 36...76, step: 2).frame(width: 180)
                    Image(systemName: "square.fill").font(.system(size: 14)).foregroundStyle(.secondary)
                }
            }
            ToggleRow(title: "Kattalashtirish", isOn: $settings.dockMagnify)
            ToggleRow(title: "Dock'ni avtomatik yashirish va ko'rsatish", isOn: $settings.dockAutoHide)
        }
        SettingsGroup(title: "Shisha Dock", footer: "Shisha ishlayotganda tizim Dock'i yashiriladi va chiqishda qaytariladi.") {
            ToggleRow(title: "Shisha Dock'ni ishlatish", isOn: Binding(
                get: { settings.dockEnabled },
                set: { settings.dockEnabled = $0; model.onDockVisibilityChanged?() }))
            ToggleRow(title: "Tizim Dock'ini yashirish", isOn: Binding(
                get: { settings.hideSystemDock },
                set: { settings.hideSystemDock = $0; model.onDockVisibilityChanged?() }))
            SettingsRow(title: "Dock'dagi ilovalar") {
                Button("Standartga qaytarish") { settings.pinnedApps = ShellSettings.defaultPinned() }
            }
        }
    }

    // MARK: - Displey va oboy

    @ViewBuilder private var displays: some View {
        PaneHeader(pane: .displays)
        if let b = model.brightness {
            SettingsGroup(title: "Yorug'lik") {
                SettingsRow(title: "Yorug'lik") {
                    HStack {
                        Image(systemName: "sun.min").foregroundStyle(.secondary)
                        Slider(value: Binding(get: { b }, set: { model.setBrightness($0) }), in: 0.02...1).frame(width: 220)
                        Image(systemName: "sun.max.fill").foregroundStyle(.secondary)
                    }
                }
            }
        }
        if let screen = NSScreen.main {
            SettingsGroup(title: "Displey") {
                ValueRow(title: "Nomi", value: screen.localizedName)
                ValueRow(title: "Ko'rinish o'lchami", value: "\(Int(screen.frame.width)) × \(Int(screen.frame.height))")
                ValueRow(title: "Piksellar", value: "\(Int(screen.frame.width * screen.backingScaleFactor)) × \(Int(screen.frame.height * screen.backingScaleFactor))")
            }
        }
        SettingsGroup {
            LinkRow(title: "Night Shift va boshqalar…", action: system("com.apple.Displays-Settings.extension"))
        }
    }

    @ViewBuilder private var wallpaper: some View {
        PaneHeader(pane: .wallpaper)
        if let url = model.currentWallpaper, let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(16 / 10, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
        }
        SettingsGroup(title: "Tahoe oboylari") {
            HStack(spacing: 16) {
                wallpaperCard(.light, title: "Kunduzgi")
                wallpaperCard(.dark, title: "Tungi")
                Spacer()
            }
            .padding(14)
        }
        if let s = model.wallpaperStatus {
            Text(s).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        SettingsGroup {
            LinkRow(title: "Boshqa rasm tanlash…") { model.chooseWallpaperFile() }
        }
    }

    private func wallpaperCard(_ variant: TahoeWallpaper.Variant, title: String) -> some View {
        Button { model.setWallpaper(variant) } label: {
            VStack(spacing: 6) {
                WallpaperThumbnail(variant: variant)
                    .frame(width: 150, height: 94)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(settings.wallpaperVariant == variant.rawValue ? Color.accentColor : Color.primary.opacity(0.1),
                                      lineWidth: settings.wallpaperVariant == variant.rawValue ? 3 : 1))
                Text(title).font(.system(size: 12))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tovush, batareya, bildirishnomalar

    @ViewBuilder private var sound: some View {
        PaneHeader(pane: .sound)
        SettingsGroup(title: "Chiqish") {
            SettingsRow(title: "Tovush balandligi") {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { model.volume }, set: { model.setVolume($0) }), in: 0...1).frame(width: 220)
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                }
            }
            ToggleRow(title: "Ovozsiz", isOn: Binding(get: { model.muted }, set: { model.setMuted($0) }))
            ValueRow(title: "Qurilma", value: model.outputDevice ?? "—")
        }
        SettingsGroup {
            LinkRow(title: "Ogohlantirish ovozlari va kirish…", action: system("com.apple.Sound-Settings.extension"))
        }
    }

    @ViewBuilder private var battery: some View {
        PaneHeader(pane: .battery) {
            if let b = model.battery {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(b.percent)%").font(.system(size: 22, weight: .bold))
                    Text(b.charging ? "Zaryadlanmoqda" : (b.onAC ? "Tarmoqqa ulangan" : "Batareyadan"))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
        SettingsGroup(title: "Batareya salomatligi") {
            ValueRow(title: "Holati", value: model.health.condition ?? "—")
            ValueRow(title: "Maksimal sig'im", value: model.health.maxCapacityPercent.map { "\($0)%" } ?? "—")
            ValueRow(title: "Zaryad sikllari", value: model.health.cycleCount.map(String.init) ?? "—")
        }
        SettingsGroup {
            LinkRow(title: "Quvvatni tejash rejimi va boshqalar…", action: system("com.apple.Battery-Settings.extension"))
        }
    }

    @ViewBuilder private var notifications: some View {
        PaneHeader(pane: .notifications)
        SettingsGroup(title: "Vidjetlar", footer: "Vidjetlar panelini ⌥N yoki menyu satridagi soatni bosib oching.") {
            ValueRow(title: "Vidjetlar", value: "Soat, Batareya, Kalendar, Tizim")
        }
        SettingsGroup {
            LinkRow(title: "Ilovalar bildirishnomalari…", action: system("com.apple.Notifications-Settings.extension"))
            LinkRow(title: "Fokus…", action: system("com.apple.Focus-Settings.extension"))
        }
    }

    // MARK: - Maxfiylik, klaviatura, oynalar

    @ViewBuilder private var privacy: some View {
        PaneHeader(pane: .privacy)
        SettingsGroup(title: "Shisha uchun ruxsatlar") {
            SettingsRow(title: "Accessibility", subtitle: "Menyular, oyna almashtirish va joylashtirish uchun",
                        symbol: "accessibility", symbolColor: .blue) {
                if model.axTrusted {
                    Label("Berilgan", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button("Ruxsat berish") {
                        AX.requestTrust()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { model.refresh() }
                    }
                }
            }
            SettingsRow(title: "Ekranni yozib olish", subtitle: "⌥Tab'da oyna nomlarini ko'rsatish uchun (ixtiyoriy)",
                        symbol: "rectangle.dashed.badge.record", symbolColor: .red) {
                Button("Ochish") { SystemActions.openSystemSettings("com.apple.preference.security?Privacy_ScreenCapture") }
            }
            SettingsRow(title: "Avtomatlashtirish", subtitle: "Qorong'i rejim va tizim amallari uchun",
                        symbol: "gearshape.2", symbolColor: .gray) {
                Button("Ochish") { SystemActions.openSystemSettings("com.apple.preference.security?Privacy_Automation") }
            }
        }
        SettingsGroup {
            LinkRow(title: "Barcha maxfiylik sozlamalari…", action: system("com.apple.preference.security"))
        }
    }

    @ViewBuilder private var keyboard: some View {
        PaneHeader(pane: .keyboard)
        SettingsGroup(title: "Shisha tezkor tugmalari") {
            ValueRow(title: "Spotlight", value: "⌥ Space")
            ValueRow(title: "Ilovalar", value: "⌥ A")
            ValueRow(title: "Boshqaruv markazi", value: "⌥ C")
            ValueRow(title: "Bildirishnomalar va vidjetlar", value: "⌥ N")
            ValueRow(title: "Oynalar o'rtasida almashish", value: "⌥ Tab")
            ValueRow(title: "Oynani yopish (panellar)", value: "Esc")
        }
        SettingsGroup {
            LinkRow(title: "Klaviatura sozlamalari…", action: system("com.apple.Keyboard-Settings.extension"))
        }
    }

    @ViewBuilder private var windows: some View {
        PaneHeader(pane: .windows)
        SettingsGroup(footer: "Accessibility ruxsati kerak.") {
            ToggleRow(title: "Oynalarni tezkor tugmalar bilan joylashtirish", isOn: $settings.windowTiling)
        }
        SettingsGroup(title: "Tezkor tugmalar") {
            ValueRow(title: "Chap yarim", value: "⌃⌥ ←")
            ValueRow(title: "O'ng yarim", value: "⌃⌥ →")
            ValueRow(title: "Yuqori yarim", value: "⌃⌥ ↑")
            ValueRow(title: "Pastki yarim", value: "⌃⌥ ↓")
            ValueRow(title: "To'liq ekran", value: "⌃⌥ ↩")
            ValueRow(title: "Markazga", value: "⌃⌥ C")
            ValueRow(title: "Choraklar", value: "⌃⌥ U · I · J · K")
        }
    }

    // MARK: - Xotira va Mac haqida

    @ViewBuilder private var storage: some View {
        PaneHeader(pane: .storage)
        let used = Double(model.diskTotal - model.diskFree) / Double(model.diskTotal)
        SettingsGroup(title: "Macintosh HD") {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(SystemStats.format(bytes: model.diskTotal - model.diskFree)) / \(SystemStats.format(bytes: model.diskTotal)) band")
                    .font(.system(size: 13, weight: .medium))
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.1))
                        Capsule()
                            .fill(LinearGradient(colors: [.blue, .purple, .orange], startPoint: .leading, endPoint: .trailing))
                            .frame(width: g.size.width * used)
                    }
                }
                .frame(height: 14)
                Text("\(SystemStats.format(bytes: model.diskFree)) bo'sh").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .padding(14)
        }
        SettingsGroup {
            LinkRow(title: "Tavsiyalar va batafsil…", action: system("com.apple.settings.Storage"))
        }
    }

    @ViewBuilder private var about: some View {
        VStack(spacing: 10) {
            Image(systemName: "laptopcomputer")
                .font(.system(size: 92, weight: .thin))
                .foregroundStyle(LinearGradient(colors: [.gray.opacity(0.7), .gray], startPoint: .top, endPoint: .bottom))
                .padding(.top, 10)
            Text("MacBook Air").font(.system(size: 26, weight: .bold))
            Text(MacInfo.modelName).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        SettingsGroup {
            ValueRow(title: "Protsessor", value: MacInfo.processor)
            ValueRow(title: "Xotira", value: MacInfo.memory)
            ValueRow(title: "Disk", value: SystemStats.format(bytes: model.diskTotal))
            ValueRow(title: "macOS", value: MacInfo.osVersion)
            ValueRow(title: "Qobiq", value: "Shisha \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") — Tahoe uslubi")
        }
        SettingsGroup {
            LinkRow(title: "Tizim hisoboti…") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/System Information.app"))
            }
        }
    }
}

/// Oboy kichik ko'rinishi (bir marta chiziladi va keshlanadi).
struct WallpaperThumbnail: View {
    let variant: TahoeWallpaper.Variant
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable()
            } else {
                Color.gray.opacity(0.2)
            }
        }
        .onAppear {
            guard image == nil else { return }
            if let data = TahoeWallpaper.render(size: NSSize(width: 320, height: 200), variant: variant) {
                image = NSImage(data: data)
            }
        }
    }
}
