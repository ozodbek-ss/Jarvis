import AppKit
import ApplicationServices

/// Accessibility (AX) yordamchilari: boshqa ilovalarning menyulari va oynalari.
enum AX {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Ruxsat oynasini ko'rsatadi (Tizim sozlamalari → Maxfiylik → Accessibility).
    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) ?? []
    }

    static func press(_ element: AXUIElement) {
        AXUIElementPerformAction(element, kAXPressAction as CFString)
    }

    static func menuBar(pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        return attribute(app, kAXMenuBarAttribute)
    }

    /// Ilova oynasini oldinga chiqarish (sarlavhasi bo'yicha).
    static func raiseWindow(pid: pid_t, title: String?) {
        let app = AXUIElementCreateApplication(pid)
        let windows: [AXUIElement] = attribute(app, kAXWindowsAttribute) ?? []
        let target = windows.first { w in
            guard let title, !title.isEmpty else { return false }
            return (attribute(w, kAXTitleAttribute) as String?) == title
        } ?? windows.first
        if let target {
            AXUIElementPerformAction(target, kAXRaiseAction as CFString)
            AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        }
    }
}

/// Boshqa ilova menyusini NSMenu'ga aylantiradi; tanlanganda AXPress bajariladi.
final class AXMenuBridge: NSObject {
    private var actions: [Int: AXUIElement] = [:]
    private var nextTag = 1

    func buildMenu(from menuBarItem: AXUIElement, depth: Int = 0) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        guard let axMenu = AX.children(menuBarItem).first else { return menu }
        for child in AX.children(axMenu) {
            let title: String = AX.attribute(child, kAXTitleAttribute) ?? ""
            if title.isEmpty {
                if menu.items.last.map({ !$0.isSeparatorItem }) ?? false { menu.addItem(.separator()) }
                continue
            }
            let item = NSMenuItem(title: title, action: #selector(performAXItem(_:)), keyEquivalent: "")
            item.target = self
            item.isEnabled = AX.attribute(child, kAXEnabledAttribute) ?? true
            if let mark: String = AX.attribute(child, kAXMenuItemMarkCharAttribute), !mark.isEmpty {
                item.state = .on
            }
            if let key: String = AX.attribute(child, kAXMenuItemCmdCharAttribute), !key.isEmpty, key.count == 1 {
                item.keyEquivalent = key.lowercased()
                let mods: Int = AX.attribute(child, kAXMenuItemCmdModifiersAttribute) ?? 0
                item.keyEquivalentModifierMask = Self.modifierFlags(mods)
            }
            let hasSubmenu = !(AX.children(child).isEmpty)
            if hasSubmenu && depth < 3 {
                item.action = nil
                item.submenu = buildMenu(from: child, depth: depth + 1)
            } else {
                item.tag = nextTag
                actions[nextTag] = child
                nextTag += 1
            }
            menu.addItem(item)
        }
        return menu
    }

    @objc private func performAXItem(_ sender: NSMenuItem) {
        guard let element = actions[sender.tag] else { return }
        DispatchQueue.main.async { AX.press(element) }
    }

    /// kAXMenuItemCmdModifiers: 1 = ⇧, 2 = ⌥, 4 = ⌃, 8 = ⌘ yo'q.
    private static func modifierFlags(_ m: Int) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if m & 8 == 0 { flags.insert(.command) }
        if m & 1 != 0 { flags.insert(.shift) }
        if m & 2 != 0 { flags.insert(.option) }
        if m & 4 != 0 { flags.insert(.control) }
        return flags
    }
}
