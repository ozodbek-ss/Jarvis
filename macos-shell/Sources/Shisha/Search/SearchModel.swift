import AppKit
import SwiftUI

struct SearchResult: Identifiable {
    enum Kind: String {
        case app = "Ilova"
        case file = "Fayl"
        case calculator = "Hisob"
        case action = "Amal"
        case clipboard = "Bufer"
        case web = "Internet"
    }

    let id: String
    let kind: Kind
    let title: String
    let subtitle: String
    var icon: NSImage?
    var symbol: String?
    let perform: () -> Void
}

/// Tahoe Spotlight rejimlari (qidiruv maydoni yonidagi tugmalar).
enum SearchMode: String, CaseIterable, Identifiable {
    case all, apps, files, actions, clipboard
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .all: return "magnifyingglass"
        case .apps: return "square.grid.2x2"
        case .files: return "folder"
        case .actions: return "bolt"
        case .clipboard: return "list.clipboard"
        }
    }

    var title: String {
        switch self {
        case .all: return "Hammasi"
        case .apps: return "Ilovalar"
        case .files: return "Fayllar"
        case .actions: return "Amallar"
        case .clipboard: return "Bufer"
        }
    }

    var placeholder: String {
        switch self {
        case .all: return "Spotlight qidiruvi"
        case .apps: return "Ilovalarni qidirish"
        case .files: return "Fayllarni qidirish"
        case .actions: return "Amallarni qidirish"
        case .clipboard: return "Bufer tarixidan qidirish"
        }
    }
}

@MainActor
final class SearchModel: NSObject, ObservableObject {
    @Published var query = "" { didSet { if query != oldValue { queryChanged() } } }
    @Published var mode: SearchMode = .all { didSet { if mode != oldValue { queryChanged() } } }
    @Published private(set) var results: [SearchResult] = []
    @Published var selection = 0
    @Published var focusToken = 0

    var onDone: (() -> Void)?
    var onOpenLauncher: (() -> Void)?
    var onOpenControlCenter: (() -> Void)?
    var onOpenSettings: ((String?) -> Void)?

    private var fileResults: [SearchResult] = []
    private var metadataQuery: NSMetadataQuery?
    private var debounce: Timer?

    func reset() {
        query = ""
        mode = .all
        fileResults = []
        rebuild()
    }

    // MARK: Keyboard

    func moveSelection(_ delta: Int) {
        guard !results.isEmpty else { return }
        selection = (selection + delta + results.count) % results.count
    }

    func activateSelection() {
        guard results.indices.contains(selection) else { return }
        activate(results[selection])
    }

    func activate(_ result: SearchResult) {
        result.perform()
        onDone?()
    }

    // MARK: Building results

    private func queryChanged() {
        selection = 0
        rebuild()
        debounce?.invalidate()
        debounce = Timer.scheduledTimer(timeInterval: 0.22, target: self, selector: #selector(startFileSearch),
                                        userInfo: nil, repeats: false)
    }

    private func rebuild() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var out: [SearchResult] = []

        if mode == .clipboard {
            out = clipboardResults(q)
        } else if !q.isEmpty || mode == .actions {
            if mode == .all, let value = Calculator.evaluate(q) {
                let text = Calculator.format(value)
                out.append(SearchResult(id: "calc", kind: .calculator, title: "= \(text)",
                                        subtitle: "Nusxalash uchun Enter bosing", symbol: "equal.circle.fill") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                })
            }
            if mode == .all || mode == .apps {
                let apps = AppCatalog.shared.search(q).prefix(mode == .apps ? 30 : 6)
                out += apps.map { app in
                    SearchResult(id: "app:\(app.id)", kind: .app, title: app.name, subtitle: app.category.rawValue,
                                 icon: AppCatalog.shared.icon(for: app.id)) {
                        AppCatalog.shared.launch(app)
                    }
                }
            }
            if mode == .all || mode == .actions {
                out += actionResults(q)
            }
            if mode == .all || mode == .files {
                out += fileResults.prefix(mode == .files ? 30 : 6)
            }
            if mode == .all && !q.isEmpty {
                let ask = q
                out.append(SearchResult(id: "web", kind: .web, title: "Internetda qidirish: \(q)",
                                        subtitle: "Brauzerda ochiladi", symbol: "globe") {
                    var c = URLComponents(string: "https://www.google.com/search")!
                    c.queryItems = [URLQueryItem(name: "q", value: ask)]
                    if let url = c.url { NSWorkspace.shared.open(url) }
                })
            }
        }
        results = out
        if selection >= out.count { selection = 0 }
    }

    private func clipboardResults(_ q: String) -> [SearchResult] {
        let history = ClipboardHistory.shared
        return history.entries
            .filter { q.isEmpty || $0.text.localizedCaseInsensitiveContains(q) }
            .prefix(30)
            .map { entry in
                let oneLine = entry.text.replacingOccurrences(of: "\n", with: " ")
                return SearchResult(id: "clip:\(entry.id)", kind: .clipboard, title: String(oneLine.prefix(90)),
                                    subtitle: RelativeDateTimeFormatter().localizedString(for: entry.date, relativeTo: Date()),
                                    symbol: "doc.on.clipboard") {
                    history.copy(entry)
                }
            }
    }

    private struct Action {
        let title: String
        let keywords: [String]
        let symbol: String
        let run: () -> Void
    }

    private var actions: [Action] {
        [
            Action(title: "Ilovalar oynasi", keywords: ["apps", "launchpad", "ilova"], symbol: "square.grid.3x3.fill") { [weak self] in self?.onOpenLauncher?() },
            Action(title: "Boshqaruv markazi", keywords: ["control", "wifi", "tovush", "yorug"], symbol: "switch.2") { [weak self] in self?.onOpenControlCenter?() },
            Action(title: "Ekranni qulflash", keywords: ["lock", "qulf"], symbol: "lock.fill") { SystemActions.lockScreen() },
            Action(title: "Uyqu rejimi", keywords: ["sleep", "uxla"], symbol: "moon.zzz.fill") { SystemActions.sleep() },
            Action(title: "Ekran rasmi", keywords: ["screenshot", "skrinshot", "rasm"], symbol: "camera.viewfinder") { SystemActions.screenshot() },
            Action(title: "Qorong'i rejimni almashtirish", keywords: ["dark", "tun", "qorong"], symbol: "circle.lefthalf.filled") { SystemAppearance.setDark(!SystemAppearance.isDark) },
            Action(title: "Sozlamalar", keywords: ["settings", "sozlama", "preferences", "nastroyki"], symbol: "gearshape.fill") { [weak self] in self?.onOpenSettings?(nil) },
            Action(title: "Wi-Fi sozlamalari", keywords: ["wifi", "internet", "tarmoq"], symbol: "wifi") { [weak self] in self?.onOpenSettings?("wifi") },
            Action(title: "Bluetooth sozlamalari", keywords: ["bluetooth"], symbol: "dot.radiowaves.left.and.right") { [weak self] in self?.onOpenSettings?("bluetooth") },
            Action(title: "Oboy", keywords: ["wallpaper", "oboy", "fon"], symbol: "photo.on.rectangle") { [weak self] in self?.onOpenSettings?("wallpaper") },
            Action(title: "Bu Mac haqida", keywords: ["about", "haqida", "mac"], symbol: "laptopcomputer") { [weak self] in self?.onOpenSettings?("about") },
            Action(title: "Savatni ochish", keywords: ["trash", "savat", "korzina"], symbol: "trash.fill") { SystemActions.openTrash() },
            Action(title: "Savatni bo'shatish", keywords: ["empty trash", "tozalash"], symbol: "trash.slash.fill") { SystemActions.emptyTrash() },
            Action(title: "Bufer tarixi", keywords: ["clipboard", "bufer", "nusxa"], symbol: "list.clipboard") { [weak self] in
                Task { @MainActor in self?.mode = .clipboard }
            },
        ]
    }

    private func actionResults(_ q: String) -> [SearchResult] {
        let lower = q.lowercased()
        return actions
            .filter { a in
                lower.isEmpty || a.title.lowercased().contains(lower) || a.keywords.contains { $0.hasPrefix(lower) }
            }
            .map { a in
                SearchResult(id: "act:\(a.title)", kind: .action, title: a.title, subtitle: "Amal",
                             symbol: a.symbol, perform: a.run)
            }
    }

    // MARK: Spotlight files

    @objc private func startFileSearch() {
        stopMetadataQuery()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (mode == .all || mode == .files), q.count >= 2 else {
            if !fileResults.isEmpty { fileResults = []; rebuild() }
            return
        }
        let mq = NSMetadataQuery()
        mq.searchScopes = [NSMetadataQueryUserHomeScope]
        mq.predicate = NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, "*\(q)*")
        mq.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemFSContentChangeDateKey, ascending: false)]
        NotificationCenter.default.addObserver(self, selector: #selector(metadataFinished(_:)),
                                               name: .NSMetadataQueryDidFinishGathering, object: mq)
        metadataQuery = mq
        mq.start()
    }

    private func stopMetadataQuery() {
        guard let mq = metadataQuery else { return }
        mq.stop()
        NotificationCenter.default.removeObserver(self, name: .NSMetadataQueryDidFinishGathering, object: mq)
        metadataQuery = nil
    }

    @objc private func metadataFinished(_ note: Notification) {
        guard let mq = note.object as? NSMetadataQuery, mq === metadataQuery else { return }
        mq.disableUpdates()
        var out: [SearchResult] = []
        let home = NSHomeDirectory()
        var i = 0
        while i < mq.resultCount && out.count < 30 {
            defer { i += 1 }
            guard let item = mq.result(at: i) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String,
                  !path.hasSuffix(".app"), !path.contains("/Library/") else { continue }
            let url = URL(fileURLWithPath: path)
            let folder = url.deletingLastPathComponent().path.replacingOccurrences(of: home, with: "~")
            out.append(SearchResult(id: "file:\(path)", kind: .file, title: url.lastPathComponent, subtitle: folder,
                                    icon: NSWorkspace.shared.icon(forFile: path)) {
                NSWorkspace.shared.open(url)
            })
        }
        stopMetadataQuery()
        fileResults = out
        rebuild()
    }
}
