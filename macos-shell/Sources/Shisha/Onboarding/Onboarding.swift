import AppKit
import ServiceManagement
import SwiftUI

/// Birinchi ishga tushirishdagi "Xush kelibsiz" oynasi (Tahoe Setup Assistant uslubida).
@MainActor
final class OnboardingModel: ObservableObject {
    enum Step: Int, CaseIterable { case welcome, look, access, login, done }

    @Published var step: Step = .welcome
    @Published var dark = SystemAppearance.isDark
    @Published var wallpaper: TahoeWallpaper.Variant = SystemAppearance.isDark ? .dark : .light
    @Published var axTrusted = AX.isTrusted
    @Published var launchAtLogin = true
    @Published var hideSystemDock = true
    @Published var working = false

    var onFinish: (() -> Void)?
    private var timer: Timer?

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.axTrusted = AX.isTrusted }
        }
    }

    func next() {
        if let n = Step(rawValue: step.rawValue + 1) { withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { step = n } }
    }

    func back() {
        if let p = Step(rawValue: step.rawValue - 1) { withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { step = p } }
    }

    func applyLook() {
        working = true
        SystemAppearance.setDark(dark)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            _ = TahoeWallpaper.install(self.wallpaper)
            ShellSettings.shared.wallpaperVariant = self.wallpaper.rawValue
            self.working = false
            self.next()
        }
    }

    func finish() {
        let s = ShellSettings.shared
        s.hideSystemDock = hideSystemDock
        if launchAtLogin { try? SMAppService.mainApp.register() }
        s.firstRunDone = true
        timer?.invalidate()
        onFinish?()
    }
}

struct OnboardingView: View {
    @ObservedObject var model: OnboardingModel
    var close: () -> Void

    var body: some View {
        ZStack {
            VisualEffect(material: .underWindowBackground, blending: .behindWindow)
            LinearGradient(colors: [Color.blue.opacity(0.18), Color.purple.opacity(0.10), .clear],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 0) {
                Group {
                    switch model.step {
                    case .welcome: welcome
                    case .look: look
                    case .access: access
                    case .login: login
                    case .done: done
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)))
                .id(model.step)
                footer
            }
            .padding(36)
        }
        .frame(width: 720, height: 520)
    }

    // MARK: Qadamlar

    private var welcome: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle().fill(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 120, height: 120)
                    .shadow(color: .blue.opacity(0.45), radius: 30, y: 12)
                Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1).frame(width: 120, height: 120)
                Image(systemName: "sparkles").font(.system(size: 52, weight: .light)).foregroundStyle(.white)
            }
            Text("Salom").font(.system(size: 54, weight: .bold, design: .rounded))
            Text("Shisha — Mac uchun Tahoe uslubidagi o'zbekcha qobiq.\nMenyu satri, Dock, Spotlight, Boshqaruv markazi va vidjetlar — hammasi shisha.")
                .multilineTextAlignment(.center)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private var look: some View {
        VStack(spacing: 20) {
            stepTitle("Ko'rinishni tanlang", "Keyinroq Sozlamalar → Ko'rinish'da o'zgartirish mumkin.")
            HStack(spacing: 28) {
                lookCard(dark: false, title: "Yorug'")
                lookCard(dark: true, title: "Qorong'i")
            }
            Spacer()
        }
    }

    private func lookCard(dark: Bool, title: String) -> some View {
        let selected = model.dark == dark
        return Button {
            model.dark = dark
            model.wallpaper = dark ? .dark : .light
        } label: {
            VStack(spacing: 10) {
                WallpaperThumbnail(variant: dark ? .dark : .light)
                    .frame(width: 240, height: 150)
                    .overlay(alignment: .top) {
                        Rectangle().fill(.ultraThinMaterial).frame(height: 12)
                    }
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.ultraThinMaterial).frame(width: 120, height: 18).padding(.bottom, 8)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: selected ? 3 : 1))
                    .environment(\.colorScheme, dark ? .dark : .light)
                Text(title).font(.system(size: 13, weight: selected ? .semibold : .regular))
            }
        }
        .buttonStyle(.plain)
    }

    private var access: some View {
        VStack(spacing: 20) {
            stepTitle("Ruxsat bering", "Shisha boshqa ilovalarning menyularini ko'rsatishi, oynalar o'rtasida almashishi va ularni joylashtirishi uchun Accessibility ruxsati kerak.")
            HStack(spacing: 14) {
                Image(systemName: "accessibility")
                    .font(.system(size: 26)).foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.blue))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Accessibility").font(.system(size: 15, weight: .semibold))
                    Text(model.axTrusted ? "Ruxsat berilgan" : "Tizim sozlamalarida Shisha'ni yoqing")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                if model.axTrusted {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 24)).foregroundStyle(.green)
                } else {
                    Button("Ruxsat berish") { AX.requestTrust() }.controlSize(.large)
                }
            }
            .padding(18)
            .frame(width: 460)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
            Text("Ruxsatsiz ham ishlaydi, lekin ilova menyulari va oyna joylashtirish o'chiq bo'ladi.")
                .font(.system(size: 11.5)).foregroundStyle(.secondary)
            Spacer()
        }
    }

    private var login: some View {
        VStack(spacing: 20) {
            stepTitle("Qobiq sozlamalari", "Shisha har doim to'liq Tahoe bo'lib ochilishi uchun.")
            VStack(spacing: 0) {
                optionRow("Kompyuter yoqilganda ishga tushirish", "power", $model.launchAtLogin)
                Divider().padding(.leading, 50)
                optionRow("Tizim Dock'ini yashirish", "dock.rectangle", $model.hideSystemDock)
            }
            .frame(width: 460)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
            Spacer()
        }
    }

    private func optionRow(_ title: String, _ symbol: String, _ value: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(Color.accentColor).frame(width: 26)
            Text(title).font(.system(size: 13))
            Spacer()
            Toggle("", isOn: value).toggleStyle(.switch).labelsHidden()
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }

    private var done: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 72)).foregroundStyle(LinearGradient(colors: [.green, .teal], startPoint: .top, endPoint: .bottom))
            Text("Tayyor!").font(.system(size: 34, weight: .bold, design: .rounded))
            VStack(alignment: .leading, spacing: 8) {
                hint("⌥ Space", "Spotlight — ilova, fayl va amallarni qidirish")
                hint("⌥ A", "Barcha ilovalar")
                hint("⌥ C", "Boshqaruv markazi")
                hint("⌥ N", "Bildirishnomalar va vidjetlar")
                hint("⌥ Tab", "Oynalar o'rtasida almashish")
                hint("⌃⌥ ← →", "Oynani ekran yarmiga joylashtirish")
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
            Spacer()
        }
    }

    private func hint(_ key: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(key).font(.system(size: 12, weight: .semibold, design: .rounded))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
                .frame(width: 90, alignment: .leading)
            Text(text).font(.system(size: 13))
        }
    }

    private func stepTitle(_ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.system(size: 28, weight: .bold))
            Text(subtitle).font(.system(size: 13)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).frame(maxWidth: 480)
        }
        .padding(.top, 10)
    }

    // MARK: Pastki tugmalar

    private var footer: some View {
        HStack {
            if model.step != .welcome && model.step != .done {
                Button("Orqaga") { model.back() }.controlSize(.large)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(OnboardingModel.Step.allCases, id: \.rawValue) { s in
                    Circle().fill(s == model.step ? Color.primary.opacity(0.7) : Color.primary.opacity(0.2))
                        .frame(width: 6, height: 6)
                }
            }
            Spacer()
            Button {
                switch model.step {
                case .look: model.applyLook()
                case .done: model.finish(); close()
                default: model.next()
                }
            } label: {
                Text(model.step == .done ? "Boshlash" : (model.step == .welcome ? "Boshladik" : "Davom etish"))
                    .frame(minWidth: 110)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(model.working)
        }
    }
}

@MainActor
final class OnboardingController: NSObject, NSWindowDelegate {
    var onFinish: (() -> Void)?
    private var window: NSWindow?
    private let model = OnboardingModel()

    func show() {
        model.onFinish = { [weak self] in self?.onFinish?() }
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
                             styleMask: [.titled, .closable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(rootView: OnboardingView(model: model) { [weak w] in w?.close() })
            w.center()
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Oyna tugmasiz yopilsa ham qobiq ishga tushsin.
        if !ShellSettings.shared.firstRunDone { model.finish() }
    }
}
