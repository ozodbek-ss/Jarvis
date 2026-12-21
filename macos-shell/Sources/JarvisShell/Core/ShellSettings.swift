import Foundation
import Combine

/// Barcha foydalanuvchi sozlamalari. UserDefaults'da saqlanadi.
final class ShellSettings: ObservableObject {
    static let shared = ShellSettings()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let jarvisURL = "jarvisURL"
        static let jarvisModel = "jarvisModel"
        static let jarvisAPIKey = "jarvisAPIKey"
        static let reduceEffects = "reduceEffects"
        static let dockEnabled = "dockEnabled"
        static let dockAutoHide = "dockAutoHide"
        static let dockIconSize = "dockIconSize"
        static let dockMagnify = "dockMagnify"
        static let pinnedApps = "pinnedApps"
        static let tint = "glassTint"
        static let menuBar = "menuBarEnabled"
        static let switcher = "switcherEnabled"
        static let hideSystemDock = "hideSystemDock"
    }

    /// Jarvis serveri manzili (`jarvis serve`).
    @Published var jarvisURL: String { didSet { defaults.set(jarvisURL, forKey: Key.jarvisURL) } }
    /// Bo'sh bo'lsa, serverdagi birinchi model olinadi.
    @Published var jarvisModel: String { didSet { defaults.set(jarvisModel, forKey: Key.jarvisModel) } }
    @Published var jarvisAPIKey: String { didSet { defaults.set(jarvisAPIKey, forKey: Key.jarvisAPIKey) } }
    /// Kuchsiz grafika uchun: xiralashtirish o'rniga yarim shaffof rang.
    @Published var reduceEffects: Bool { didSet { defaults.set(reduceEffects, forKey: Key.reduceEffects) } }
    @Published var dockEnabled: Bool { didSet { defaults.set(dockEnabled, forKey: Key.dockEnabled) } }
    @Published var dockAutoHide: Bool { didSet { defaults.set(dockAutoHide, forKey: Key.dockAutoHide) } }
    @Published var dockIconSize: Double { didSet { defaults.set(dockIconSize, forKey: Key.dockIconSize) } }
    @Published var dockMagnify: Bool { didSet { defaults.set(dockMagnify, forKey: Key.dockMagnify) } }
    @Published var pinnedApps: [String] { didSet { defaults.set(pinnedApps, forKey: Key.pinnedApps) } }
    /// Shisha rangi: "clear" (Tahoe standarti) yoki "tinted".
    @Published var glassTint: String { didSet { defaults.set(glassTint, forKey: Key.tint) } }

    /// Tahoe uslubidagi shaffof menyu satri (tizim satrini qoplaydi).
    @Published var menuBarEnabled: Bool { didSet { defaults.set(menuBarEnabled, forKey: Key.menuBar) } }

    /// Ilova ishlayotganda tizim Dock'ini yashirish (chiqishda qaytariladi).
    @Published var hideSystemDock: Bool { didSet { defaults.set(hideSystemDock, forKey: Key.hideSystemDock) } }

    private init() {
        let d = UserDefaults.standard
        jarvisURL = d.string(forKey: Key.jarvisURL) ?? "http://127.0.0.1:8000"
        jarvisModel = d.string(forKey: Key.jarvisModel) ?? ""
        jarvisAPIKey = d.string(forKey: Key.jarvisAPIKey) ?? ""
        reduceEffects = d.object(forKey: Key.reduceEffects) as? Bool ?? false
        dockEnabled = d.object(forKey: Key.dockEnabled) as? Bool ?? true
        dockAutoHide = d.object(forKey: Key.dockAutoHide) as? Bool ?? false
        dockIconSize = d.object(forKey: Key.dockIconSize) as? Double ?? 52
        dockMagnify = d.object(forKey: Key.dockMagnify) as? Bool ?? true
        pinnedApps = d.stringArray(forKey: Key.pinnedApps) ?? ShellSettings.defaultPinned()
        glassTint = d.string(forKey: Key.tint) ?? "clear"
        menuBarEnabled = d.object(forKey: Key.menuBar) as? Bool ?? true
        hideSystemDock = d.object(forKey: Key.hideSystemDock) as? Bool ?? true
    }

    static func defaultPinned() -> [String] {
        [
            "/System/Library/CoreServices/Finder.app",
            "/Applications/Safari.app",
            "/System/Applications/Messages.app",
            "/System/Applications/Mail.app",
            "/System/Applications/Maps.app",
            "/System/Applications/Photos.app",
            "/System/Applications/Calendar.app",
            "/System/Applications/Notes.app",
            "/System/Applications/Music.app",
            "/System/Applications/App Store.app",
            "/System/Applications/System Settings.app",
            "/System/Applications/Utilities/Terminal.app",
        ].filter { FileManager.default.fileExists(atPath: $0) }
    }
}
