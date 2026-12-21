import AppKit
import ApplicationServices

/// Faol oynani ekran qismlariga joylashtirish (Accessibility orqali).
enum WindowTiler {
    enum Position {
        case leftHalf, rightHalf, topHalf, bottomHalf
        case topLeft, topRight, bottomLeft, bottomRight
        case fill, center
    }

    static func tileFrontWindow(_ position: Position) {
        guard AX.isTrusted else { AX.requestTrust(); return }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        guard let window: AXUIElement = AX.attribute(axApp, kAXFocusedWindowAttribute) else { return }

        // Oyna turgan ekran
        let currentFrame = frame(of: window)
        let screen = NSScreen.screens.first { s in
            guard let f = currentFrame else { return false }
            return s.frame.contains(NSPoint(x: f.midX, y: flipY(f.midY)))
        } ?? NSScreen.main ?? NSScreen.screens[0]

        let v = screen.visibleFrame
        let gap: CGFloat = 6
        var target: NSRect
        switch position {
        case .leftHalf: target = NSRect(x: v.minX, y: v.minY, width: v.width / 2, height: v.height)
        case .rightHalf: target = NSRect(x: v.midX, y: v.minY, width: v.width / 2, height: v.height)
        case .topHalf: target = NSRect(x: v.minX, y: v.midY, width: v.width, height: v.height / 2)
        case .bottomHalf: target = NSRect(x: v.minX, y: v.minY, width: v.width, height: v.height / 2)
        case .topLeft: target = NSRect(x: v.minX, y: v.midY, width: v.width / 2, height: v.height / 2)
        case .topRight: target = NSRect(x: v.midX, y: v.midY, width: v.width / 2, height: v.height / 2)
        case .bottomLeft: target = NSRect(x: v.minX, y: v.minY, width: v.width / 2, height: v.height / 2)
        case .bottomRight: target = NSRect(x: v.midX, y: v.minY, width: v.width / 2, height: v.height / 2)
        case .fill: target = v
        case .center:
            let w = min(v.width * 0.6, currentFrame?.width ?? v.width * 0.6)
            let h = min(v.height * 0.7, currentFrame?.height ?? v.height * 0.7)
            target = NSRect(x: v.midX - w / 2, y: v.midY - h / 2, width: w, height: h)
        }
        if position != .center { target = target.insetBy(dx: gap / 2, dy: gap / 2) }
        setFrame(window, target)
    }

    /// AX koordinatalari yuqori-chapdan; AppKit esa pastki-chapdan.
    private static func flipY(_ y: CGFloat) -> CGFloat {
        (NSScreen.screens.first?.frame.maxY ?? 0) - y
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        guard let posValue: AXValue = AX.attribute(window, kAXPositionAttribute),
              let sizeValue: AXValue = AX.attribute(window, kAXSizeAttribute) else { return nil }
        var pos = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posValue, .cgPoint, &pos)
        AXValueGetValue(sizeValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }

    private static func setFrame(_ window: AXUIElement, _ rect: NSRect) {
        var pos = CGPoint(x: rect.minX, y: flipY(rect.maxY))
        var size = CGSize(width: rect.width, height: rect.height)
        if let p = AXValueCreate(.cgPoint, &pos) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        }
        if let s = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s)
        }
        // Ba'zi ilovalar o'lchamni pozitsiyadan keyin cheklaydi — qayta joylaymiz.
        if let p = AXValueCreate(.cgPoint, &pos) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        }
    }
}
