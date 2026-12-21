import AppKit
import SwiftUI

final class ControlModel: ObservableObject {
    @Published var volume: Double = 0.5
    @Published var muted = false
    @Published var brightness: Double = 0.7
    @Published var brightnessAvailable = false
    @Published var wifiOn = false
    @Published var wifiName: String?
    @Published var bluetoothOn: Bool?
    @Published var darkMode = false
    @Published var battery: BatteryState?
    @Published var now = Date()

    func refresh() {
        volume = SystemAudio.volume
        muted = SystemAudio.muted
        if let b = SystemBrightness.current {
            brightness = b
            brightnessAvailable = true
        } else {
            brightnessAvailable = false
        }
        wifiOn = SystemWiFi.isOn
        wifiName = SystemWiFi.networkName
        bluetoothOn = SystemBluetooth.isOn
        darkMode = SystemAppearance.isDark
        battery = SystemBattery.state
        now = Date()
    }

    func setVolume(_ v: Double) { volume = v; SystemAudio.volume = v; muted = SystemAudio.muted }
    func toggleMute() { SystemAudio.muted = !muted; muted = SystemAudio.muted }
    func setBrightness(_ v: Double) { brightness = v; SystemBrightness.set(v) }

    func toggleWiFi() {
        SystemWiFi.set(!wifiOn)
        wifiOn = SystemWiFi.isOn
        wifiName = SystemWiFi.networkName
    }

    func toggleBluetooth() {
        guard let on = bluetoothOn else { return }
        SystemBluetooth.set(!on)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.bluetoothOn = SystemBluetooth.isOn }
    }

    func toggleDark() {
        let target = !darkMode
        darkMode = target
        DispatchQueue.global(qos: .userInitiated).async {
            SystemAppearance.setDark(target)
            DispatchQueue.main.async { self.darkMode = SystemAppearance.isDark }
        }
    }
}

/// Tahoe 26 Boshqaruv markazi: alohida shisha modullar to'ri.
struct ControlCenterView: View {
    @ObservedObject var model: ControlModel
    var onWidgets: () -> Void
    var onSettings: () -> Void
    var onClose: () -> Void

    private let spacing: CGFloat = 10

    var body: some View {
        VStack(spacing: spacing) {
            header
            HStack(alignment: .top, spacing: spacing) {
                connectivity
                VStack(spacing: spacing) {
                    bigToggle(symbol: model.darkMode ? "moon.fill" : "sun.max.fill",
                              title: "Qorong'i rejim", active: model.darkMode, action: model.toggleDark)
                    bigToggle(symbol: "lock.fill", title: "Qulflash", active: false) {
                        onClose()
                        SystemActions.lockScreen()
                    }
                }
            }
            if model.brightnessAvailable {
                sliderModule(title: "Displey", symbol: "sun.max.fill",
                             value: Binding(get: { model.brightness }, set: { model.setBrightness($0) }))
            }
            sliderModule(title: "Tovush", symbol: model.muted || model.volume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                         value: Binding(get: { model.volume }, set: { model.setVolume($0) }),
                         trailing: AnyView(
                            Button(action: model.toggleMute) {
                                Image(systemName: model.muted ? "speaker.slash" : "speaker")
                            }
                            .buttonStyle(GlassCircleButtonStyle(active: model.muted, size: 26))
                         ))
            HStack(spacing: spacing) {
                squareButton(symbol: "camera.viewfinder", title: "Ekran rasmi") { onClose(); SystemActions.screenshot() }
                squareButton(symbol: "moon.zzz.fill", title: "Uyqu") { onClose(); SystemActions.sleep() }
                squareButton(symbol: "square.grid.2x2", title: "Vidjetlar") { onClose(); onWidgets() }
                squareButton(symbol: "gearshape.fill", title: "Sozlamalar") { onClose(); onSettings() }
            }
        }
        .padding(14)
        .frame(width: 340)
        .liquidGlass(cornerRadius: 30)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.now, format: .dateTime.hour().minute())
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                Text(model.now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let battery = model.battery {
                HStack(spacing: 5) {
                    Text("\(battery.percent)%").font(.system(size: 13, weight: .semibold))
                    Image(systemName: batterySymbol(battery))
                        .font(.system(size: 18))
                        .foregroundStyle(battery.percent <= 20 && !battery.onAC ? Color.red : Color.primary)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 2)
    }

    private func batterySymbol(_ b: BatteryState) -> String {
        if b.charging { return "battery.100.bolt" }
        switch b.percent {
        case ..<13: return "battery.0"
        case ..<38: return "battery.25"
        case ..<63: return "battery.50"
        case ..<88: return "battery.75"
        default: return "battery.100"
        }
    }

    private var connectivity: some View {
        GlassTile(cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 12) {
                connectivityRow(symbol: "wifi", title: "Wi-Fi",
                                subtitle: model.wifiOn ? (model.wifiName ?? "Yoqilgan") : "O'chirilgan",
                                active: model.wifiOn, action: model.toggleWiFi)
                if let bt = model.bluetoothOn {
                    connectivityRow(symbol: "dot.radiowaves.left.and.right", title: "Bluetooth",
                                    subtitle: bt ? "Yoqilgan" : "O'chirilgan",
                                    active: bt, action: model.toggleBluetooth)
                }
                connectivityRow(symbol: "network", title: "Tarmoq",
                                subtitle: "Sozlamalar", active: false) {
                    onClose()
                    SystemActions.openSystemSettings("com.apple.Network-Settings.extension")
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func connectivityRow(symbol: String, title: String, subtitle: String,
                                 active: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Button(action: action) { Image(systemName: symbol) }
                .buttonStyle(GlassCircleButtonStyle(active: active, size: 32))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    private func bigToggle(symbol: String, title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GlassTile(cornerRadius: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(active ? Color.accentColor : Color.primary.opacity(0.1)))
                    Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(SquishButtonStyle())
        .frame(width: 128)
    }

    private func sliderModule(title: String, symbol: String, value: Binding<Double>,
                              trailing: AnyView? = nil) -> some View {
        GlassTile(cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Spacer()
                    if let trailing { trailing }
                }
                GlassSlider(value: value, symbol: symbol)
                    .frame(height: 26)
            }
            .padding(12)
        }
    }

    private func squareButton(symbol: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GlassTile(cornerRadius: 18) {
                VStack(spacing: 6) {
                    Image(systemName: symbol).font(.system(size: 17, weight: .semibold))
                    Text(title).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 64)
            }
        }
        .buttonStyle(SquishButtonStyle())
    }
}

@MainActor
final class ControlCenterController {
    var onOpenWidgets: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    private let model = ControlModel()
    private let size = NSSize(width: 380, height: 560)

    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: size) {
            ControlCenterView(
                model: self.model,
                onWidgets: { [weak self] in self?.onOpenWidgets?() },
                onSettings: { [weak self] in self?.onOpenSettings?() },
                onClose: { [weak self] in self?.hide() }
            )
        }
        p.panel.level = .statusBar
        return p
    }()

    func toggle() { floating.isVisible ? hide() : show() }

    func show() {
        model.refresh()
        let visible = ScreenUtil.current.visibleFrame
        let origin = NSPoint(x: visible.maxX - size.width, y: visible.maxY - size.height)
        floating.show(frame: NSRect(origin: origin, size: size))
    }

    func hide() { floating.hide() }
}
