import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Tahoe 26 Dock: suzuvchi shisha "lavha", katta yumaloq burchaklar,
/// sichqoncha ustida kattalashish va ishlayotgan ilovalar ostida nuqta.
struct DockView: View {
    @ObservedObject var model: DockModel
    @ObservedObject var settings: ShellSettings
    var onOpenLauncher: () -> Void

    @State private var hovered: String?

    private var size: CGFloat { CGFloat(settings.dockIconSize) }

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: size * 0.12) {
                launcherButton
                ForEach(model.pinned) { item in icon(item) }
                if !model.others.isEmpty {
                    separator
                    ForEach(model.others) { item in icon(item) }
                }
                separator
                trashButton
            }
            .padding(.horizontal, size * 0.2)
            .padding(.top, size * 0.16)
            .padding(.bottom, size * 0.16)
            .liquidGlass(cornerRadius: size * 0.42 + 8, material: .hudWindow)
            .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: model.pinned)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: model.others)
    }

    private var separator: some View {
        Capsule()
            .fill(Color.white.opacity(0.28))
            .frame(width: 1, height: size * 0.78)
            .padding(.horizontal, size * 0.08)
            .padding(.bottom, size * 0.12)
    }

    private func icon(_ item: DockItem) -> some View {
        DockIconView(
            image: AppCatalog.shared.icon(for: item.path),
            label: item.name,
            size: size,
            running: item.running,
            magnify: settings.dockMagnify,
            hovered: Binding(get: { hovered == item.id }, set: { hovered = $0 ? item.id : (hovered == item.id ? nil : hovered) }),
            action: { model.open(item) }
        )
        .contextMenu {
            Button(item.pinned ? "Dock'dan olib tashlash" : "Dock'da saqlash") { model.togglePin(item) }
            Button("Finder'da ko'rsatish") { model.reveal(item) }
            if item.running {
                Divider()
                Button("Yashirish") { model.hide(item) }
                Button("Chiqish") { model.quit(item) }
            }
        }
        .onDrag { NSItemProvider(object: item.path as NSString) }
        .onDrop(of: [UTType.plainText], isTargeted: nil) { providers in
            guard item.pinned, let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: NSString.self) { obj, _ in
                guard let source = obj as? String else { return }
                DispatchQueue.main.async { model.movePinned(from: source, to: item.path) }
            }
            return true
        }
    }

    private var launcherButton: some View {
        DockIconView(
            image: nil,
            symbol: "square.grid.3x3.fill",
            label: "Ilovalar",
            size: size,
            running: false,
            magnify: settings.dockMagnify,
            hovered: Binding(get: { hovered == "launcher" }, set: { hovered = $0 ? "launcher" : nil }),
            action: onOpenLauncher
        )
    }

    private var trashButton: some View {
        DockIconView(
            image: nil,
            symbol: model.trashFull ? "trash.fill" : "trash",
            label: "Savat",
            size: size,
            running: false,
            magnify: settings.dockMagnify,
            hovered: Binding(get: { hovered == "trash" }, set: { hovered = $0 ? "trash" : nil }),
            action: { SystemActions.openTrash() }
        )
        .contextMenu {
            Button("Savatni ochish") { SystemActions.openTrash() }
            Button("Savatni bo'shatish") {
                SystemActions.emptyTrash()
                model.refreshTrash()
            }
        }
    }
}

struct DockIconView: View {
    var image: NSImage?
    var symbol: String? = nil
    var label: String
    var size: CGFloat
    var running: Bool
    var magnify: Bool
    @Binding var hovered: Bool
    var action: () -> Void

    @State private var bounce = false

    var body: some View {
        VStack(spacing: 3) {
            Button {
                if !running && image != nil {
                    withAnimation(.interpolatingSpring(stiffness: 260, damping: 9)) { bounce = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        withAnimation(.easeOut(duration: 0.2)) { bounce = false }
                    }
                }
                action()
            } label: {
                iconBody
                    .frame(width: size, height: size)
                    .scaleEffect(magnify && hovered ? 1.28 : 1, anchor: .bottom)
                    .offset(y: bounce ? -size * 0.35 : 0)
            }
            .buttonStyle(SquishButtonStyle())
            .overlay(alignment: .top) {
                if hovered {
                    Text(label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlass(cornerRadius: 10, material: .hudWindow, shadow: false)
                        .fixedSize()
                        .offset(y: -(magnify ? size * 0.62 : size * 0.38) - 14)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }

            Circle()
                .fill(Color.white.opacity(running ? 0.85 : 0))
                .frame(width: 4, height: 4)
        }
        .onHover { h in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.7)) { hovered = h }
        }
    }

    @ViewBuilder private var iconBody: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        } else {
            // Tahoe uslubidagi shisha ikonka
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.10)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8)
                )
                .overlay(
                    Image(systemName: symbol ?? "app")
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(Color.white)
                )
                .padding(size * 0.08)
        }
    }
}
