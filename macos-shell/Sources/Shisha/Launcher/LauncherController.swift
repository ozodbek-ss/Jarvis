import AppKit
import SwiftUI

@MainActor
final class LauncherController {
    private let model = LauncherModel()
    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: NSSize(width: 1200, height: 800)) {
            LauncherView(
                model: self.model,
                catalog: AppCatalog.shared,
                settings: ShellSettings.shared,
                onLaunch: { [weak self] app in self?.launch(app) },
                onClose: { [weak self] in self?.hide() }
            )
        }
        p.panel.level = .statusBar
        p.onHide = { [weak self] in self?.model.appeared = false }
        return p
    }()

    func toggle() { floating.isVisible ? hide() : show() }

    func show() {
        AppCatalog.shared.reload()
        model.query = ""
        model.category = nil
        floating.show(frame: ScreenUtil.current.frame)
        model.focusToken += 1
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) { model.appeared = true }
    }

    func hide() { floating.hide() }

    private func launch(_ app: AppItem) {
        AppCatalog.shared.launch(app)
        hide()
    }
}
