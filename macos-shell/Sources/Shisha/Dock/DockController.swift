import AppKit
import Combine
import SwiftUI

@MainActor
final class DockController: NSObject {
    var onOpenLauncher: (() -> Void)?

    private let settings = ShellSettings.shared
    private lazy var model = DockModel(settings: settings)
    private var floating: FloatingPanel?
    private var cancellables = Set<AnyCancellable>()
    private var hoverTimer: Timer?
    private var revealed = true
    private var targetFrame: NSRect = .zero

    func start() {
        let p = FloatingPanel(size: NSSize(width: 800, height: 160), keyable: false) {
            DockView(model: self.model, settings: self.settings, onOpenLauncher: { [weak self] in self?.onOpenLauncher?() })
        }
        p.hideOnResignKey = false
        // Tizim Dock'idan yuqorida turishi kerak, aks holda uning ostida qoladi.
        p.panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        p.panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        floating = p

        model.objectWillChange
            .merge(with: settings.objectWillChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        layout()
    }

    @objc private func screensChanged() { layout() }

    private func layout() {
        guard let floating else { return }
        guard settings.dockEnabled else {
            stopHoverTimer()
            floating.hide()
            return
        }
        let size = CGFloat(settings.dockIconSize)
        let iconCount = CGFloat(model.pinned.count + model.others.count + 2)
        let separators: CGFloat = model.others.isEmpty ? 1 : 2
        let contentWidth = iconCount * size + (iconCount - 1) * size * 0.12
            + separators * (1 + size * 0.16 + size * 0.12 * 2)
            + size * 0.4
        let width = contentWidth + size * 1.4 + 40   // kattalashish va yozuv uchun joy
        let height = size * 2.6 + 30
        guard let screen = NSScreen.main else { return }
        let frame = screen.frame
        let x = frame.midX - width / 2
        targetFrame = NSRect(x: x, y: frame.minY, width: width, height: height)

        if settings.dockAutoHide {
            startHoverTimer()
            floating.show(frame: revealed ? targetFrame : hiddenFrame, animated: false)
        } else {
            stopHoverTimer()
            revealed = true
            floating.show(frame: targetFrame, animated: false)
        }
    }

    private var hiddenFrame: NSRect {
        targetFrame.offsetBy(dx: 0, dy: -(CGFloat(settings.dockIconSize) * 1.6 + 30))
    }

    // MARK: Auto-hide

    private func startHoverTimer() {
        guard hoverTimer == nil else { return }
        revealed = false
        let t = Timer(timeInterval: 0.12, target: self, selector: #selector(checkMouse), userInfo: nil, repeats: true)
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        hoverTimer = t
    }

    private func stopHoverTimer() {
        hoverTimer?.invalidate()
        hoverTimer = nil
    }

    @objc private func checkMouse() {
        guard let floating, let screen = NSScreen.main else { return }
        let mouse = NSEvent.mouseLocation
        let dockVisibleHeight = CGFloat(settings.dockIconSize) * 1.35 + 20
        let inTrigger = mouse.y <= screen.frame.minY + 3 &&
            mouse.x >= targetFrame.minX && mouse.x <= targetFrame.maxX
        let inDock = mouse.y <= screen.frame.minY + dockVisibleHeight + 30 &&
            mouse.x >= targetFrame.minX - 20 && mouse.x <= targetFrame.maxX + 20

        if !revealed && inTrigger {
            revealed = true
            animate(floating.panel, to: targetFrame)
        } else if revealed && !inDock {
            revealed = false
            animate(floating.panel, to: hiddenFrame)
        }
    }

    private func animate(_ panel: NSPanel, to frame: NSRect) {
        if settings.reduceEffects {
            panel.setFrame(frame, display: true)
            return
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(frame, display: true)
        }
    }
}
