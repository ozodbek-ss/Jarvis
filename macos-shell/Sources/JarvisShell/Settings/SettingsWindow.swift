import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: ShellSettings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var wallpaperStatus: String?
    @State private var axTrusted = AX.isTrusted

    var body: some View {
        Form {
            Section("Ko'rinish") {
                Picker("Shisha", selection: $settings.glassTint) {
                    Text("Shaffof (Tahoe)").tag("clear")
                    Text("Rangli").tag("tinted")
                }
                Toggle("Tahoe menyu satri", isOn: $settings.menuBarEnabled)
                Toggle("Yengil effektlar (kuchsiz grafika uchun tezroq)", isOn: $settings.reduceEffects)
                Text("Intel UHD 617 kabi grafikada qotish bo'lsa, yengil effektlarni yoqing.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Oboy") {
                HStack {
                    Button("Tahoe oboyi — kunduzgi") { setWallpaper(.light) }
                    Button("Tahoe oboyi — tungi") { setWallpaper(.dark) }
                }
                if let wallpaperStatus {
                    Text(wallpaperStatus).font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Ruxsatlar") {
                HStack {
                    Text("Accessibility (menyular, oynalar)")
                    Spacer()
                    if axTrusted {
                        Label("Berilgan", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Ruxsat berish") {
                            AX.requestTrust()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { axTrusted = AX.isTrusted }
                        }
                    }
                }
                Text("Oyna nomlarini ko'rish uchun: Tizim sozlamalari → Maxfiylik → Ekranni yozib olish → Jarvis Shell.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Dock") {
                Toggle("Jarvis Dock'ni ko'rsatish", isOn: $settings.dockEnabled)
                Toggle("Avtomatik yashirish", isOn: $settings.dockAutoHide)
                Toggle("Sichqoncha ustida kattalashtirish", isOn: $settings.dockMagnify)
                HStack {
                    Text("Ikonka o'lchami")
                    Slider(value: $settings.dockIconSize, in: 36...76, step: 2)
                    Text("\(Int(settings.dockIconSize))").monospacedDigit().frame(width: 28)
                }
                Toggle("Tizim Dock'ini yashirish (chiqishda qaytadi)", isOn: $settings.hideSystemDock)
                    .onChange(of: settings.hideSystemDock) { _, _ in applySystemDock() }
                    .onChange(of: settings.dockEnabled) { _, _ in applySystemDock() }
                Button("Dock'ni standart holatga qaytarish") {
                    settings.pinnedApps = ShellSettings.defaultPinned()
                }
            }

            Section("Jarvis") {
                TextField("Server manzili", text: $settings.jarvisURL)
                TextField("Model (bo'sh = avtomatik)", text: $settings.jarvisModel)
                SecureField("API kaliti (ixtiyoriy)", text: $settings.jarvisAPIKey)
                Text("Serverni ishga tushirish: terminalda `jarvis serve`")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Tizim") {
                Toggle("Kompyuter yoqilganda ishga tushirish", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            }

            Section("Tezkor tugmalar") {
                shortcut("⌥ Space", "Qidiruv (Spotlight)")
                shortcut("⌥ A", "Ilovalar oynasi")
                shortcut("⌥ C", "Boshqaruv markazi")
                shortcut("⌥ J", "Jarvis")
                shortcut("⌥ Tab", "Oynalar o'rtasida almashish")
                shortcut("⌘ 1…4", "Qidiruvda: Ilovalar / Fayllar / Amallar / Bufer")
                shortcut("Esc", "Oynani yopish")
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 720)
    }

    private func shortcut(_ keys: String, _ title: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(keys)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.08)))
        }
    }

    private func applySystemDock() {
        let hide = settings.hideSystemDock && settings.dockEnabled
        if hide != SystemActions.isSystemDockHidden { SystemActions.setSystemDockHidden(hide) }
    }

    private func setWallpaper(_ variant: TahoeWallpaper.Variant) {
        wallpaperStatus = "Chizilmoqda…"
        DispatchQueue.main.async {
            if let error = TahoeWallpaper.install(variant) {
                wallpaperStatus = "Bo'lmadi: \(error)"
            } else {
                wallpaperStatus = "O'rnatildi."
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Bo'lmadi: \(error.localizedDescription). Ilovani Applications papkasiga ko'chiring."
        }
    }
}

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 520, height: 640),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            w.title = "Jarvis Shell sozlamalari"
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(settings: ShellSettings.shared))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
