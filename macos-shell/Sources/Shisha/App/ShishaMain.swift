import AppKit

// Shisha — macOS 14 Sonoma uchun Tahoe 26 uslubidagi to'liq qobiq.
@main
enum ShishaMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
