import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: ShellSettings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var systemDockHidden = SystemActions.isSystemDockHidden
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Ko'rinish") {
                Picker("Shisha", selection: $settings.glassTint) {
                    Text("Shaffof (Tahoe)").tag("clear")
                    Text("Rangli").tag("tinted")
                }
                Toggle("Yengil effektlar (kuchsiz grafika uchun tezroq)", isOn: $settings.reduceEffects)
                Text("Intel UHD 617 kabi grafikada qotish bo'lsa, yengil effektlarni yoqing.")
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
                Toggle("Tizim Dock'ini yashirish", isOn: $systemDockHidden)
                    .onChange(of: systemDockHidden) { _, hidden in SystemActions.setSystemDockHidden(hidden) }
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
                shortcut("⌘ 1…4", "Qidiruvda: Ilovalar / Fayllar / Amallar / Bufer")
                shortcut("Esc", "Oynani yopish")
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 640)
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
