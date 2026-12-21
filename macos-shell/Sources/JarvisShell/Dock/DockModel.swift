import AppKit
import Combine

struct DockItem: Identifiable, Equatable {
    let path: String
    let name: String
    let pinned: Bool
    let running: Bool
    var id: String { path }
}

/// Dock elementlari: mahkamlangan ilovalar + ishlayotgan ilovalar.
final class DockModel: NSObject, ObservableObject {
    @Published private(set) var pinned: [DockItem] = []
    @Published private(set) var others: [DockItem] = []
    @Published private(set) var trashFull = false

    private let settings: ShellSettings
    private var cancellables = Set<AnyCancellable>()
    private let ownPath = Bundle.main.bundleURL.path

    init(settings: ShellSettings) {
        self.settings = settings
        super.init()
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didActivateApplicationNotification] {
            nc.addObserver(self, selector: #selector(refreshFromNotification), name: name, object: nil)
        }
        settings.$pinnedApps
            .sink { [weak self] pins in self?.refresh(pins: pins) }
            .store(in: &cancellables)
    }

    @objc private func refreshFromNotification() {
        refresh(pins: settings.pinnedApps)
    }

    private func refresh(pins: [String]) {
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let runningPaths = Set(running.compactMap { $0.bundleURL?.path })
        let pinSet = Set(pins)

        let newPinned = pins.map { path in
            DockItem(path: path, name: Self.displayName(path), pinned: true, running: runningPaths.contains(path))
        }
        var seen = Set<String>()
        let newOthers = running.compactMap { app -> DockItem? in
            guard let path = app.bundleURL?.path, !pinSet.contains(path), path != ownPath,
                  seen.insert(path).inserted else { return nil }
            return DockItem(path: path, name: app.localizedName ?? Self.displayName(path), pinned: false, running: true)
        }
        if newPinned != pinned { pinned = newPinned }
        if newOthers != others { others = newOthers }
        let trash = (try? FileManager.default.contentsOfDirectory(atPath: NSHomeDirectory() + "/.Trash")) ?? []
        let full = trash.contains { $0 != ".DS_Store" }
        if full != trashFull { trashFull = full }
    }

    static func displayName(_ path: String) -> String {
        var name = FileManager.default.displayName(atPath: path)
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        return name
    }

    // MARK: Actions

    func open(_ item: DockItem) {
        AppCatalog.shared.launch(path: item.path)
    }

    func togglePin(_ item: DockItem) {
        if item.pinned {
            settings.pinnedApps.removeAll { $0 == item.path }
        } else {
            settings.pinnedApps.append(item.path)
        }
    }

    func movePinned(from path: String, to targetPath: String) {
        var pins = settings.pinnedApps
        guard let from = pins.firstIndex(of: path), let to = pins.firstIndex(of: targetPath), from != to else { return }
        let moved = pins.remove(at: from)
        pins.insert(moved, at: to)
        settings.pinnedApps = pins
    }

    func quit(_ item: DockItem) {
        NSWorkspace.shared.runningApplications
            .filter { $0.bundleURL?.path == item.path }
            .forEach { $0.terminate() }
    }

    func hide(_ item: DockItem) {
        NSWorkspace.shared.runningApplications
            .filter { $0.bundleURL?.path == item.path }
            .forEach { $0.hide() }
    }

    func reveal(_ item: DockItem) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
    }

    func refreshTrash() { refresh(pins: settings.pinnedApps) }
}
