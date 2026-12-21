import AppKit

/// Tahoe Spotlight'dagi "Bufer tarixi" — matnlarni eslab qoladi (faqat xotirada).
final class ClipboardHistory: NSObject, ObservableObject {
    static let shared = ClipboardHistory()

    struct Entry: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let date: Date
    }

    @Published private(set) var entries: [Entry] = []
    private var lastChange = NSPasteboard.general.changeCount
    private var timer: Timer?
    private let limit = 40

    func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 0.8, target: self, selector: #selector(poll), userInfo: nil, repeats: true)
        t.tolerance = 0.4
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChange else { return }
        lastChange = pb.changeCount
        // Parol menejerlari belgilagan maxfiy ma'lumotlarni saqlamaymiz.
        let types = pb.types ?? []
        if types.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) { return }
        guard let text = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count < 10_000 else { return }
        entries.removeAll { $0.text == text }
        entries.insert(Entry(text: text, date: Date()), at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
    }

    func copy(_ entry: Entry) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(entry.text, forType: .string)
        lastChange = pb.changeCount
    }

    func clear() { entries.removeAll() }
}
