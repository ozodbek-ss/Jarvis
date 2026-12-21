import AppKit
import SwiftUI

final class LauncherModel: ObservableObject {
    @Published var query = ""
    @Published var category: AppCategory?
    @Published var focusToken = 0
    @Published var appeared = false
}

/// Tahoe 26 "Ilovalar" oynasi: yuqorida shisha qidiruv, toifa tugmalari,
/// "Taklif etiladi" qatori va ilovalar to'ri.
struct LauncherView: View {
    @ObservedObject var model: LauncherModel
    @ObservedObject var catalog: AppCatalog
    @ObservedObject var settings: ShellSettings
    var onLaunch: (AppItem) -> Void
    var onClose: () -> Void

    @FocusState private var searchFocused: Bool

    private var filtered: [AppItem] {
        let base = catalog.search(model.query)
        guard let category = model.category else { return base }
        return base.filter { $0.category == category }
    }

    private var categories: [AppCategory] {
        let present = Set(catalog.apps.map(\.category))
        return AppCategory.allCases.filter { present.contains($0) }
    }

    private var showSuggestions: Bool {
        model.query.isEmpty && model.category == nil && !catalog.suggestions(limit: 1).isEmpty
    }

    var body: some View {
        ZStack {
            backdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onClose() }

            VStack(spacing: 22) {
                searchField
                categoryBar
                if showSuggestions { suggestionsRow }
                grid
            }
            .padding(.top, 56)
            .frame(maxWidth: 1180)
            .scaleEffect(model.appeared ? 1 : 0.97)
            .opacity(model.appeared ? 1 : 0)
        }
        .environment(\.colorScheme, .dark)
        .onAppear { searchFocused = true }
        .onReceive(model.$focusToken) { _ in searchFocused = true }
    }

    @ViewBuilder private var backdrop: some View {
        if settings.reduceEffects {
            Color.black.opacity(0.62)
        } else {
            ZStack {
                VisualEffect(material: .fullScreenUI)
                Color.black.opacity(0.18)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField("Ilovalarni qidirish", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .focused($searchFocused)
                .onSubmit { if let first = filtered.first { onLaunch(first) } }
            if !model.query.isEmpty {
                Button { model.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .frame(width: 460, height: 44)
        .liquidGlass(cornerRadius: 22, shadow: false)
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "Hammasi", symbol: "square.grid.2x2", selected: model.category == nil) {
                    model.category = nil
                }
                ForEach(categories) { c in
                    chip(title: c.rawValue, symbol: c.symbol, selected: model.category == c) {
                        model.category = (model.category == c) ? nil : c
                    }
                }
            }
            .padding(.horizontal, 60)
            .padding(.vertical, 4)
        }
        .frame(height: 40)
    }

    private func chip(title: String, symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { action() } }) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                Text(title).font(.system(size: 13, weight: .medium))
            }
            .padding(.horizontal, 14)
            .frame(height: 30)
            .foregroundStyle(selected ? Color.black : Color.white)
            .background(Capsule().fill(selected ? Color.white : Color.white.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(selected ? 0 : 0.22), lineWidth: 0.8))
        }
        .buttonStyle(SquishButtonStyle())
    }

    private var suggestionsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Taklif etiladi")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 6)
            HStack(spacing: 18) {
                ForEach(catalog.suggestions(limit: 8)) { app in
                    AppTile(app: app, icon: catalog.icon(for: app.id), size: 56) { onLaunch(app) }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .liquidGlass(cornerRadius: 28, shadow: false)
    }

    private var grid: some View {
        ScrollView(showsIndicators: false) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 116, maximum: 140), spacing: 16)], spacing: 22) {
                ForEach(filtered) { app in
                    AppTile(app: app, icon: catalog.icon(for: app.id), size: 72) { onLaunch(app) }
                }
            }
            .padding(.horizontal, 60)
            .padding(.vertical, 10)
            .padding(.bottom, 60)
            if filtered.isEmpty {
                Text("Hech narsa topilmadi")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.top, 60)
            }
        }
    }
}

struct AppTile: View {
    let app: AppItem
    let icon: NSImage
    let size: CGFloat
    let action: () -> Void

    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 3)
                    .scaleEffect(hover ? 1.07 : 1)
                Text(app.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: size + 40)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(hover ? 0.10 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(SquishButtonStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
        .help(app.name)
    }
}
