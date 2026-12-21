import AppKit
import SwiftUI

/// Ramkasiz, shaffof panel — barcha qobiq oynalarining asosi.
final class GlassPanel: NSPanel {
    var keyable: Bool

    init(contentRect: NSRect, keyable: Bool) {
        self.keyable = keyable
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { keyable }
    override var canBecomeMain: Bool { false }
}

/// Panelni ko'rsatish/yashirish, Esc va klaviatura boshqaruvi.
@MainActor
final class FloatingPanel: NSObject {
    let panel: GlassPanel
    private var keyMonitor: Any?

    /// true qaytarsa, tugma bosilishi "yutiladi".
    var onKeyDown: ((NSEvent) -> Bool)?
    var onHide: (() -> Void)?
    var hideOnResignKey = true

    init<V: View>(size: NSSize, keyable: Bool = true, @ViewBuilder content: () -> V) {
        panel = GlassPanel(contentRect: NSRect(origin: .zero, size: size), keyable: keyable)
        let host = FirstMouseHostingView(rootView: content())
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(didResignKey(_:)),
            name: NSWindow.didResignKeyNotification, object: panel
        )
    }

    var isVisible: Bool { panel.isVisible }

    func show(frame: NSRect, animated: Bool = true) {
        panel.setFrame(frame, display: true)
        if panel.keyable {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            installKeyMonitor()
        } else {
            panel.orderFrontRegardless()
        }
        if animated && !ShellSettings.shared.reduceEffects {
            panel.alphaValue = 0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            }
        } else {
            panel.alphaValue = 1
        }
    }

    func hide() {
        guard panel.isVisible else { return }
        removeKeyMonitor()
        panel.orderOut(nil)
        onHide?()
    }

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            if event.keyCode == 53 { // Esc
                self.hide()
                return nil
            }
            if let handler = self.onKeyDown, handler(event) { return nil }
            return event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    @objc private func didResignKey(_ note: Notification) {
        if hideOnResignKey { hide() }
    }
}

enum ScreenUtil {
    /// Sichqoncha turgan ekran.
    static var current: NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}

/// Faol bo'lmagan paneldagi birinchi bosish ham ishlashi uchun (Dock, menyu satri).
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
