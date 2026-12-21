import AppKit
import SwiftUI

/// Tahoe 26 Spotlight: kapsula shaklidagi qidiruv maydoni, o'ngda rejim tugmalari,
/// pastda alohida shisha natijalar ro'yxati.
struct SearchView: View {
    @ObservedObject var model: SearchModel
    @FocusState private var focused: Bool
    @Namespace private var modeNS

    private let rowHeight: CGFloat = 48

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                searchCapsule
                modeButtons
            }
            if !model.results.isEmpty {
                resultsList
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            } else if model.mode == .clipboard {
                emptyHint("Bufer tarixi bo'sh. Biror matnni nusxalang (⌘C).")
            }
        }
        .padding(28)
        .frame(width: 820)
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: model.results.count)
        .onAppear { focused = true }
        .onReceive(model.$focusToken) { _ in focused = true }
    }

    private var searchCapsule: some View {
        HStack(spacing: 12) {
            Image(systemName: model.mode.symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 24)
            TextField(model.mode.placeholder, text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 22))
                .focused($focused)
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .liquidGlass(cornerRadius: 28)
    }

    private var modeButtons: some View {
        HStack(spacing: 4) {
            ForEach(SearchMode.allCases.filter { $0 != .all }) { mode in
                let active = model.mode == mode
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        model.mode = active ? .all : mode
                    }
                    model.focusToken += 1
                } label: {
                    Image(systemName: mode.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .frame(width: 40, height: 40)
                        .background {
                            if active {
                                Circle().fill(Color.accentColor).matchedGeometryEffect(id: "mode", in: modeNS)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(SquishButtonStyle())
                .help(mode.title)
            }
        }
        .padding(8)
        .liquidGlass(cornerRadius: 28)
    }

    private var resultsList: some View {
        let height = min(CGFloat(model.results.count) * (rowHeight + 2) + 16, 440)
        return ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(Array(model.results.enumerated()), id: \.element.id) { index, result in
                        ResultRow(result: result, selected: index == model.selection, height: rowHeight)
                            .id(index)
                            .contentShape(Rectangle())
                            .onTapGesture { model.selection = index; model.activateSelection() }
                            .onHover { if $0 { model.selection = index } }
                    }
                }
                .padding(8)
            }
            .frame(height: height)
            .onChange(of: model.selection) { _, newValue in
                proxy.scrollTo(newValue)
            }
        }
        .liquidGlass(cornerRadius: 26)
    }

    private func emptyHint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(18)
            .liquidGlass(cornerRadius: 22)
    }
}

struct ResultRow: View {
    let result: SearchResult
    let selected: Bool
    let height: CGFloat

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon = result.icon {
                    Image(nsImage: icon).resizable().interpolation(.high)
                } else {
                    Image(systemName: result.symbol ?? "circle")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(selected ? Color.accentColor : Color.white)
                        .frame(width: 30, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(selected ? Color.white : Color.accentColor.opacity(0.9))
                        )
                }
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(result.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text(result.subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(selected ? Color.white.opacity(0.8) : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Text(result.kind.rawValue)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
            if selected {
                Image(systemName: "return")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
        }
        .foregroundStyle(selected ? Color.white : Color.primary)
        .padding(.horizontal, 12)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selected ? Color.accentColor : Color.clear)
        )
    }
}
