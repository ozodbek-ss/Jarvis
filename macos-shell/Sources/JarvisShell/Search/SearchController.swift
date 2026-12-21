import AppKit
import SwiftUI

@MainActor
final class SearchController {
    private let model = SearchModel()

    var onOpenLauncher: (() -> Void)? {
        get { model.onOpenLauncher }
        set { model.onOpenLauncher = newValue }
    }
    var onAskJarvis: ((String) -> Void)?
    var onOpenControlCenter: (() -> Void)?

    private let size = NSSize(width: 820, height: 600)

    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: size) { SearchView(model: self.model) }
        p.panel.level = .modalPanel
        p.onKeyDown = { [weak self] event in self?.handleKey(event) ?? false }
        return p
    }()

    init() {
        model.onDone = { [weak self] in self?.hide() }
        model.onAskJarvis = { [weak self] question in
            self?.hide()
            self?.onAskJarvis?(question)
        }
        model.onOpenControlCenter = { [weak self] in self?.onOpenControlCenter?() }
    }

    func toggle() { floating.isVisible ? hide() : show() }

    func show() {
        model.reset()
        let screen = ScreenUtil.current.frame
        let origin = NSPoint(x: screen.midX - size.width / 2,
                             y: screen.maxY - screen.height * 0.18 - size.height)
        floating.show(frame: NSRect(origin: origin, size: size))
        model.focusToken += 1
    }

    func hide() { floating.hide() }

    private func handleKey(_ event: NSEvent) -> Bool {
        let cmd = event.modifierFlags.contains(.command)
        switch event.keyCode {
        case 125: model.moveSelection(1); return true    // ↓
        case 126: model.moveSelection(-1); return true   // ↑
        case 36, 76: model.activateSelection(); return true // Enter
        default: break
        }
        if cmd, let chars = event.charactersIgnoringModifiers, let n = Int(chars), (1...4).contains(n) {
            let modes: [SearchMode] = [.apps, .files, .actions, .clipboard]
            let target = modes[n - 1]
            model.mode = model.mode == target ? .all : target
            return true
        }
        return false
    }
}
