import Foundation
import Combine

/// Barcha foydalanuvchi sozlamalari. UserDefaults'da saqlanadi.
final class ShellSettings: ObservableObject {
    static let shared = ShellSettings()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let reduceEffects = "reduceEffects"
        static let dockEnabled = "dockEnabled"
        static let dockAutoHide = "dockAutoHide"
        static let dockIconSize = "dockIconSize"
        static let dockMagnify = "dockMagnify"
        static let pinnedApps = "pinnedApps"
        static let tint = "glassTint"
        static let menuBar = "menuBarEnabled"
        static let hideSystemDock = "hideSystemDock"
        static let tiling = "windowTiling"
        static let clipboard = "clipboardHistory"
        static let showSeconds = "clockSeconds"
        static let firstRunDone = "firstRunDone"
        static let wallpaperVariant = "wallpaperVariant"
    }

    /// Kuchsiz grafika uchun: xiralashtirish o'rniga yarim shaffof rang.
    @Published var reduceEffects: Bool { didSet { defaults.set(reduceEffects, forKey: Key.reduceEffects) } }
    @Published var dockEnabled: Bool { didSet { defaults.set(dockEnabled, forKey: Key.dockEnabled) } }
    @Published var dockAutoHide: Bool { didSet { defaults.set(dockAutoHide, forKey: Key.dockAutoHide) } }
    @Published var dockIconSize: Double { didSet { defaults.set(dockIconSize, forKey: Key.dockIconSize) } }
    @Published var dockMagnify: Bool { didSet { defaults.set(dockMagnify, forKey: Key.dockMagnify) } }
    @Published var pinnedApps: [String] { didSet { defaults.set(pinnedApps, forKey: Key.pinnedApps) } }
    /// Shisha rangi: "clear" (Tahoe standarti) yoki "tinted".
    @Published var glassTint: String { didSet { defaults.set(glassTint, forKey: Key.tint) } }
    /// Tahoe uslubidagi menyu satri (tizim satrini qoplaydi).
    @Published var menuBarEnabled: Bool { didSet { defaults.set(menuBarEnabled, forKey: Key.menuBar) } }
    /// Ilova ishlayotganda tizim Dock'ini yashirish (chiqishda qaytariladi).
    @Published var hideSystemDock: Bool { didSet { defaults.set(hideSystemDock, forKey: Key.hideSystemDock) } }
    /// ⌃⌥ + strelkalar bilan oynalarni joylashtirish.
    @Published var windowTiling: Bool { didSet { defaults.set(windowTiling, forKey: Key.tiling) } }
    @Published var clipboardHistory: Bool { didSet { defaults.set(clipboardHistory, forKey: Key.clipboard) } }
    @Published var clockSeconds: Bool { didSet { defaults.set(clockSeconds, forKey: Key.showSeconds) } }
    @Published var firstRunDone: Bool { didSet { defaults.set(firstRunDone, forKey: Key.firstRunDone) } }
    /// "dark" yoki "light".
    @Published var wallpaperVariant: String { didSet { defaults.set(wallpaperVariant, forKey: Key.wallpaperVariant) } }

    private init() {
        let d = UserDefaults.standard
        reduceEffects = d.object(forKey: Key.reduceEffects) as? Bool ?? false
        dockEnabled = d.object(forKey: Key.dockEnabled) as? Bool ?? true
        dockAutoHide = d.object(forKey: Key.dockAutoHide) as? Bool ?? false
        dockIconSize = d.object(forKey: Key.dockIconSize) as? Double ?? 52
        dockMagnify = d.object(forKey: Key.dockMagnify) as? Bool ?? true
        pinnedApps = d.stringArray(forKey: Key.pinnedApps) ?? ShellSettings.defaultPinned()
        glassTint = d.string(forKey: Key.tint) ?? "clear"
        menuBarEnabled = d.object(forKey: Key.menuBar) as? Bool ?? true
        hideSystemDock = d.object(forKey: Key.hideSystemDock) as? Bool ?? true
        windowTiling = d.object(forKey: Key.tiling) as? Bool ?? true
        clipboardHistory = d.object(forKey: Key.clipboard) as? Bool ?? true
        clockSeconds = d.object(forKey: Key.showSeconds) as? Bool ?? false
        firstRunDone = d.object(forKey: Key.firstRunDone) as? Bool ?? false
        wallpaperVariant = d.string(forKey: Key.wallpaperVariant) ?? "dark"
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
