import AppKit

// Jarvis Shell — macOS 14 Sonoma uchun Tahoe 26 uslubidagi qobiq.
@main
enum JarvisShellMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
