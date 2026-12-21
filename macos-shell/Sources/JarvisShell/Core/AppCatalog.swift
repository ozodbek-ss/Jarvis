import AppKit
import Combine

enum AppCategory: String, CaseIterable, Identifiable {
    case productivity = "Samaradorlik"
    case creativity = "Ijod"
    case media = "Media"
    case social = "Muloqot"
    case developer = "Dasturlash"
    case utilities = "Yordamchi"
    case games = "O'yinlar"
    case education = "Ta'lim"
    case business = "Biznes"
    case lifestyle = "Hayot tarzi"
    case system = "Tizim"
    case other = "Boshqa"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .productivity: return "checklist"
        case .creativity: return "paintpalette"
        case .media: return "play.rectangle"
        case .social: return "bubble.left.and.bubble.right"
        case .developer: return "hammer"
        case .utilities: return "wrench.and.screwdriver"
        case .games: return "gamecontroller"
        case .education: return "book"
        case .business: return "briefcase"
        case .lifestyle: return "heart"
        case .system: return "gearshape"
        case .other: return "square.grid.2x2"
        }
    }

    static func from(lsCategory: String?, path: String) -> AppCategory {
        let c = (lsCategory ?? "").lowercased()
        if c.contains("games") { return .games }
        switch c.replacingOccurrences(of: "public.app-category.", with: "") {
        case "productivity": return .productivity
        case "graphics-design", "photography": return .creativity
        case "music", "video", "entertainment": return .media
        case "social-networking": return .social
        case "developer-tools": return .developer
        case "utilities": return .utilities
        case "education", "reference", "books": return .education
        case "business", "finance": return .business
        case "lifestyle", "health-fitness", "medical", "sports", "travel", "news", "weather", "food-and-drink", "navigation":
            return .lifestyle
        default:
            if path.hasPrefix("/System/") { return path.contains("/Utilities/") ? .utilities : .system }
            return .other
        }
    }
}

struct AppItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let bundleID: String?
    let category: AppCategory
    var id: String { url.path }
}

/// O'rnatilgan ilovalar ro'yxati, ikonkalar keshi va foydalanish statistikasi.
final class AppCatalog: ObservableObject {
    static let shared = AppCatalog()

    @Published private(set) var apps: [AppItem] = []

    private let icons = NSCache<NSString, NSImage>()
    private var lastUsed: [String: Double]
    private var useCount: [String: Int]
    private var scanning = false

    private init() {
        lastUsed = UserDefaults.standard.dictionary(forKey: "appLastUsed") as? [String: Double] ?? [:]
        useCount = UserDefaults.standard.dictionary(forKey: "appUseCount") as? [String: Int] ?? [:]
        icons.countLimit = 600
    }

    func reload() {
        guard !scanning else { return }
        scanning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let found = AppCatalog.scan()
            DispatchQueue.main.async {
                self.scanning = false
                if found != self.apps { self.apps = found }
            }
        }
    }

    // MARK: Icons

    func icon(for path: String) -> NSImage {
        if let cached = icons.object(forKey: path as NSString) { return cached }
        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 128, height: 128)
        icons.setObject(image, forKey: path as NSString)
        return image
    }

    // MARK: Launch & usage

    func launch(_ item: AppItem) { launch(path: item.url.path) }

    func launch(path: String) {
        recordUse(path)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: config) { _, error in
            if let error { NSLog("JarvisShell: ochilmadi \(path): \(error.localizedDescription)") }
        }
    }

    private func recordUse(_ path: String) {
        lastUsed[path] = Date().timeIntervalSince1970
        useCount[path, default: 0] += 1
        UserDefaults.standard.set(lastUsed, forKey: "appLastUsed")
        UserDefaults.standard.set(useCount, forKey: "appUseCount")
    }

    /// Tahoe "Taklif etiladi" qatori: oxirgi ishlatilganlar.
    func suggestions(limit: Int) -> [AppItem] {
        let byPath = Dictionary(apps.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return lastUsed.sorted { $0.value > $1.value }
            .compactMap { byPath[$0.key] }
            .prefix(limit)
            .map { $0 }
    }

    func item(atPath path: String) -> AppItem? {
        apps.first { $0.id == path } ?? AppCatalog.makeItem(URL(fileURLWithPath: path))
    }

    // MARK: Search

    func search(_ query: String) -> [AppItem] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return apps }
        return apps
            .map { ($0, AppCatalog.score($0.name, q)) }
            .filter { $0.1 > 0 }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 > b.1 }
                return useCount[a.0.id, default: 0] > useCount[b.0.id, default: 0]
            }
            .map { $0.0 }
    }

    static func score(_ name: String, _ q: String) -> Int {
        let n = name.lowercased()
        if n == q { return 1000 }
        if n.hasPrefix(q) { return 800 }
        if n.split(whereSeparator: { $0 == " " || $0 == "-" }).contains(where: { $0.hasPrefix(q) }) { return 600 }
        if n.contains(q) { return 400 }
        var iterator = n.makeIterator()
        var matched = 0
        outer: for ch in q {
            while let c = iterator.next() {
                if c == ch { matched += 1; continue outer }
            }
            break
        }
        return matched == q.count ? 100 : 0
    }

    // MARK: Scanning

    private static var roots: [String] {
        [
            "/Applications",
            "/System/Applications",
            NSHomeDirectory() + "/Applications",
        ]
    }

    static func scan() -> [AppItem] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppItem] = []

        func add(_ url: URL) {
            guard let item = makeItem(url) else { return }
            let key = item.bundleID ?? item.url.path
            if seen.insert(key).inserted { result.append(item) }
        }

        add(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"))
        for root in roots {
            guard let enumerator = fm.enumerator(
                at: URL(fileURLWithPath: root),
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }
            for case let url as URL in enumerator {
                if enumerator.level > 3 { enumerator.skipDescendants(); continue }
                if url.pathExtension == "app" { add(url) }
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func makeItem(_ url: URL) -> AppItem? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let info = Bundle(url: url)?.infoDictionary
        if let bg = info?["LSBackgroundOnly"], (bg as? Bool == true || bg as? String == "1") { return nil }
        var name = FileManager.default.displayName(atPath: url.path)
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        let category = AppCategory.from(lsCategory: info?["LSApplicationCategoryType"] as? String, path: url.path)
        return AppItem(url: url, name: name, bundleID: info?["CFBundleIdentifier"] as? String, category: category)
    }
}
