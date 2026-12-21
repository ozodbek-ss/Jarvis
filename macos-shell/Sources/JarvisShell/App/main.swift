import AppKit

// Jarvis Shell — macOS 14 Sonoma uchun Tahoe 26 uslubidagi qobiq.
let app = NSApplication.shared
let appDelegate = AppDelegate()
app.delegate = appDelegate
app.setActivationPolicy(.accessory)
app.run()
