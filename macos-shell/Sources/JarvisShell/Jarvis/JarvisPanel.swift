import AppKit
import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    enum Role: String { case user, assistant, error }
    let id = UUID()
    let role: Role
    let text: String
}

@MainActor
final class JarvisChat: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var input = ""
    @Published var busy = false
    @Published var focusToken = 0

    private let settings = ShellSettings.shared

    func send(_ override: String? = nil) {
        let text = (override ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !busy else { return }
        input = ""
        messages.append(ChatMessage(role: .user, text: text))
        busy = true
        let history = messages
            .filter { $0.role != .error }
            .suffix(16)
            .map { ["role": $0.role.rawValue, "content": $0.text] }
        let url = settings.jarvisURL
        let model = settings.jarvisModel
        let key = settings.jarvisAPIKey
        Task {
            do {
                let reply = try await JarvisClient.complete(baseURL: url, model: model, apiKey: key, messages: Array(history))
                messages.append(ChatMessage(role: .assistant, text: reply.isEmpty ? "…" : reply))
            } catch {
                let hint = (error as? URLError)?.code == .cannotConnectToHost
                    ? "\nJarvis serveri ishlamayapti. Terminalda ishga tushiring: jarvis serve"
                    : ""
                messages.append(ChatMessage(role: .error, text: error.localizedDescription + hint))
            }
            busy = false
        }
    }

    func clear() { messages.removeAll() }
}

struct JarvisView: View {
    @ObservedObject var chat: JarvisChat
    var onClose: () -> Void
    @FocusState private var focused: Bool

    private let suggestions = [
        "Bugungi rejalarimni tuzib ber",
        "Bu Mac'ni qanday tezlashtirsam bo'ladi?",
        "Qisqa motivatsion gap ayt",
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.3)
            messagesArea
            inputBar
        }
        .frame(width: 460, height: 600)
        .liquidGlass(cornerRadius: 30)
        .padding(24)
        .onAppear { focused = true }
        .onReceive(chat.$focusToken) { _ in focused = true }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(LinearGradient(colors: [.purple, .blue, .cyan],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing)))
            VStack(alignment: .leading, spacing: 0) {
                Text("Jarvis").font(.system(size: 15, weight: .semibold))
                Text(chat.busy ? "O'ylayapti…" : "Mahalliy AI yordamchi")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Button { chat.clear() } label: { Image(systemName: "square.and.pencil") }
                .buttonStyle(GlassCircleButtonStyle(size: 28))
                .help("Yangi suhbat")
            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(GlassCircleButtonStyle(size: 28))
        }
        .padding(.horizontal, 16)
        .frame(height: 58)
    }

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if chat.messages.isEmpty {
                        emptyState
                    }
                    ForEach(chat.messages) { message in
                        bubble(message).id(message.id)
                    }
                    if chat.busy {
                        TypingIndicator().id("typing")
                    }
                }
                .padding(16)
            }
            .onChange(of: chat.messages) { _, messages in
                if let last = messages.last {
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Salom! Men Jarvis. Nima yordam beray?")
                .font(.system(size: 18, weight: .semibold))
                .padding(.bottom, 4)
            ForEach(suggestions, id: \.self) { s in
                Button { chat.send(s) } label: {
                    Text(s)
                        .font(.system(size: 13))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))
                }
                .buttonStyle(SquishButtonStyle())
            }
        }
        .padding(.top, 30)
    }

    @ViewBuilder private func bubble(_ m: ChatMessage) -> some View {
        let isUser = m.role == .user
        HStack {
            if isUser { Spacer(minLength: 50) }
            Text(m.text)
                .font(.system(size: 13.5))
                .textSelection(.enabled)
                .foregroundStyle(isUser ? Color.white : (m.role == .error ? Color.red : Color.primary))
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isUser ? Color.accentColor : Color.primary.opacity(m.role == .error ? 0.06 : 0.09))
                )
            if !isUser { Spacer(minLength: 50) }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Jarvis'ga yozing…", text: $chat.input, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .lineLimit(1...5)
                .focused($focused)
                .onSubmit { chat.send() }
            Button { chat.send() } label: { Image(systemName: "arrow.up") }
                .buttonStyle(GlassCircleButtonStyle(active: !chat.input.isEmpty, size: 30))
                .disabled(chat.input.isEmpty || chat.busy)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.primary.opacity(0.07)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.8))
        .padding(12)
    }
}

private struct TypingIndicator: View {
    @State private var phase = false
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(Color.secondary)
                    .frame(width: 7, height: 7)
                    .opacity(phase ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.5).repeatForever().delay(Double(i) * 0.15), value: phase)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.primary.opacity(0.09)))
        .onAppear { phase = true }
    }
}

@MainActor
final class JarvisController {
    private let chat = JarvisChat()
    private let size = NSSize(width: 508, height: 648)

    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: size) {
            JarvisView(chat: self.chat, onClose: { [weak self] in self?.hide() })
        }
        p.panel.level = .modalPanel
        // Javob kutayotganda boshqa oynaga o'tilsa ham yopilmasin.
        p.hideOnResignKey = false
        return p
    }()

    func toggle() { floating.isVisible ? hide() : show(asking: nil) }

    func show(asking question: String?) {
        let screen = ScreenUtil.current.visibleFrame
        let origin = NSPoint(x: screen.maxX - size.width - 10, y: screen.midY - size.height / 2)
        floating.show(frame: NSRect(origin: origin, size: size))
        chat.focusToken += 1
        if let question { chat.send(question) }
    }

    func hide() { floating.hide() }
}
