import AppKit
import SwiftUI

/// Tahoe Tizim sozlamalari bo'limlari.
enum SettingsPane: String, CaseIterable, Identifiable {
    case wifi, bluetooth, network
    case general, appearance, controlCenter, menuBar, spotlight, dock, displays, wallpaper
    case sound, battery, notifications
    case privacy, keyboard, windows, storage, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi: return "Wi-Fi"
        case .bluetooth: return "Bluetooth"
        case .network: return "Tarmoq"
        case .general: return "Umumiy"
        case .appearance: return "Ko'rinish"
        case .controlCenter: return "Boshqaruv markazi"
        case .menuBar: return "Menyu satri"
        case .spotlight: return "Spotlight"
        case .dock: return "Ish stoli va Dock"
        case .displays: return "Displeylar"
        case .wallpaper: return "Oboy"
        case .sound: return "Tovush"
        case .battery: return "Batareya"
        case .notifications: return "Bildirishnomalar"
        case .privacy: return "Maxfiylik va xavfsizlik"
        case .keyboard: return "Klaviatura"
        case .windows: return "Oynalar"
        case .storage: return "Xotira"
        case .about: return "Bu Mac haqida"
        }
    }

    var symbol: String {
        switch self {
        case .wifi: return "wifi"
        case .bluetooth: return "dot.radiowaves.left.and.right"
        case .network: return "network"
        case .general: return "gearshape.fill"
        case .appearance: return "circle.lefthalf.filled"
        case .controlCenter: return "switch.2"
        case .menuBar: return "menubar.rectangle"
        case .spotlight: return "magnifyingglass"
        case .dock: return "dock.rectangle"
        case .displays: return "sun.max.fill"
        case .wallpaper: return "photo.on.rectangle.angled"
        case .sound: return "speaker.wave.3.fill"
        case .battery: return "battery.100"
        case .notifications: return "bell.badge.fill"
        case .privacy: return "hand.raised.fill"
        case .keyboard: return "keyboard"
        case .windows: return "rectangle.split.2x1"
        case .storage: return "internaldrive.fill"
        case .about: return "laptopcomputer"
        }
    }

    /// Tahoe ikonkalari rangi.
    var color: Color {
        switch self {
        case .wifi, .bluetooth, .network, .spotlight, .displays: return .blue
        case .general, .controlCenter, .storage, .keyboard: return .gray
        case .appearance, .menuBar, .about: return Color(white: 0.2)
        case .dock, .windows: return Color(white: 0.25)
        case .wallpaper: return .cyan
        case .sound, .notifications: return .red
        case .battery: return .green
        case .privacy: return .indigo
        }
    }

    var subtitle: String {
        switch self {
        case .wifi: return "Simsiz tarmoqqa ulanish va uni boshqarish."
        case .bluetooth: return "Simsiz qurilmalarni ulash va boshqarish."
        case .network: return "Tarmoq ulanishlari va manzillar."
        case .general: return "Mac'ning umumiy sozlamalari."
        case .appearance: return "Yorug' yoki qorong'i ko'rinish, urg'u rangi va shisha uslubi."
        case .controlCenter: return "Boshqaruv markazi modullari."
        case .menuBar: return "Shisha menyu satri va undagi elementlar."
        case .spotlight: return "Qidiruv va bufer tarixi."
        case .dock: return "Dock, uning o'lchami va xatti-harakati."
        case .displays: return "Yorug'lik va displey ma'lumotlari."
        case .wallpaper: return "Ish stoli uchun oboy tanlang."
        case .sound: return "Tovush balandligi va chiqish qurilmasi."
        case .battery: return "Quvvat holati va batareya salomatligi."
        case .notifications: return "Bildirishnomalar va vidjetlar."
        case .privacy: return "Shisha'ga kerak bo'lgan ruxsatlar."
        case .keyboard: return "Tezkor tugmalar."
        case .windows: return "Oynalarni ekranda joylashtirish."
        case .storage: return "Diskdagi bo'sh va band joy."
        case .about: return "Ushbu Mac haqida ma'lumot."
        }
    }

    static let groups: [[SettingsPane]] = [
        [.wifi, .bluetooth, .network],
        [.general, .appearance, .controlCenter, .menuBar, .spotlight, .dock, .displays, .wallpaper],
        [.sound, .battery, .notifications],
        [.privacy, .keyboard, .windows, .storage, .about],
    ]

    static func from(_ id: String?) -> SettingsPane? { id.flatMap { SettingsPane(rawValue: $0) } }
}

/// Tahoe ikonka plitkasi: rangli yumaloq kvadrat, ichida oq belgi.
struct PaneIcon: View {
    let pane: SettingsPane
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(LinearGradient(colors: [pane.color.opacity(0.85), pane.color],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5)
            )
            .overlay(
                Image(systemName: pane.symbol)
                    .font(.system(size: size * 0.52, weight: .semibold))
                    .foregroundStyle(Color.white)
            )
            .frame(width: size, height: size)
    }
}

/// Tahoe uslubidagi guruh: yumaloq fon, ichida qatorlar va ingichka ajratgichlar.
struct SettingsGroup<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 6)
            }
            VStack(spacing: 0) {
                _VariadicView.Tree(DividedLayout()) { content }
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(scheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
            )
            if let footer {
                Text(footer)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
        }
    }
}

/// Qatorlar orasiga ajratgich qo'yadi.
struct DividedLayout: _VariadicView_MultiViewRoot {
    @ViewBuilder
    func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        ForEach(children) { child in
            child
            if child.id != last {
                Divider().padding(.leading, 12).opacity(0.6)
            }
        }
    }
}

/// Bitta qator: chapda sarlavha (va izoh), o'ngda boshqaruv elementi.
struct SettingsRow<Accessory: View>: View {
    var title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    var symbolColor: Color = .accentColor
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(symbolColor)
                    .frame(width: 22)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            accessory
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(minHeight: 40)
    }
}

extension SettingsRow where Accessory == EmptyView {
    init(title: String, subtitle: String? = nil, symbol: String? = nil, symbolColor: Color = .accentColor) {
        self.init(title: title, subtitle: subtitle, symbol: symbol, symbolColor: symbolColor) { EmptyView() }
    }
}

/// Qiymatni o'ngda kulrang matn bilan ko'rsatadigan qator.
struct ValueRow: View {
    var title: String
    var value: String
    var body: some View {
        SettingsRow(title: title) {
            Text(value).font(.system(size: 13)).foregroundStyle(.secondary).textSelection(.enabled)
        }
    }
}

/// Bosilganda biror amalni bajaradigan (masalan, tizim bo'limini ochadigan) qator.
struct LinkRow: View {
    var title: String
    var subtitle: String? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            SettingsRow(title: title, subtitle: subtitle) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Toggle qatori.
struct ToggleRow: View {
    var title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            Toggle("", isOn: $isOn).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }
}

/// Pane tepasidagi katta sarlavha (Tahoe: ikonka, nom, izoh).
struct PaneHeader<Accessory: View>: View {
    let pane: SettingsPane
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            PaneIcon(pane: pane, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(pane.title).font(.system(size: 20, weight: .bold))
                Text(pane.subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            accessory
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }
}

extension PaneHeader where Accessory == EmptyView {
    init(pane: SettingsPane) { self.init(pane: pane) { EmptyView() } }
}
