import AppKit
import SwiftUI

struct SwitcherWindow: Identifiable, Equatable {
    let id: Int          // CGWindowID
    let pid: pid_t
    let appName: String
    let title: String
    let appPath: String?
}

@MainActor
final class SwitcherModel: ObservableObject {
    @Published var windows: [SwitcherWindow] = []
    @Published var selection = 0

    func reload() {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let info = (CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]) ?? []
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var result: [SwitcherWindow] = []
        var seenApps = Set<pid_t>()
        for w in info {
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  let pid = w[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  let id = w[kCGWindowNumber as String] as? Int,
                  let bounds = w[kCGWindowBounds as String] as? [String: CGFloat],
                  (bounds["Width"] ?? 0) > 80, (bounds["Height"] ?? 0) > 60,
                  let app = NSRunningApplication(processIdentifier: pid),
                  app.activationPolicy == .regular else { continue }
            let title = w[kCGWindowName as String] as? String ?? ""
            // Sarlavha ruxsatsiz bo'sh keladi: unda har bir ilovadan bitta oyna.
            if title.isEmpty && seenApps.contains(pid) { continue }
            seenApps.insert(pid)
            result.append(SwitcherWindow(id: id, pid: pid, appName: app.localizedName ?? "Ilova",
                                         title: title, appPath: app.bundleURL?.path))
        }
        // Yashirilgan/minimallashtirilgan ilovalar ham ro'yxatda bo'lsin.
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular
            && !seenApps.contains(app.processIdentifier) && app.processIdentifier != ownPID {
            result.append(SwitcherWindow(id: -Int(app.processIdentifier), pid: app.processIdentifier,
                                         appName: app.localizedName ?? "Ilova", title: "",
                                         appPath: app.bundleURL?.path))
        }
        windows = result
        selection = result.count > 1 ? 1 : 0
    }

    func move(_ delta: Int) {
        guard !windows.isEmpty else { return }
        selection = (selection + delta + windows.count) % windows.count
    }

    func activateSelection() {
        guard windows.indices.contains(selection) else { return }
        let w = windows[selection]
        if let app = NSRunningApplication(processIdentifier: w.pid) {
            app.unhide()
            app.activate(options: [.activateAllWindows])
        }
        if AX.isTrusted { AX.raiseWindow(pid: w.pid, title: w.title) }
    }
}

/// Tahoe uslubidagi oyna almashtirgich: shisha lavha, katta ikonkalar, ostida sarlavha.
struct SwitcherView: View {
    @ObservedObject var model: SwitcherModel

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ForEach(Array(model.windows.enumerated()), id: \.element.id) { index, w in
                    let selected = index == model.selection
                    VStack(spacing: 6) {
                        Image(nsImage: AppCatalog.shared.icon(for: w.appPath ?? "/System/Applications/Launchpad.app"))
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 76, height: 76)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color.white.opacity(selected ? 0.16 : 0))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(selected ? 0.3 : 0), lineWidth: 0.8)
                    )
                    .onTapGesture {
                        model.selection = index
                        model.activateSelection()
                    }
                }
            }
            if model.windows.indices.contains(model.selection) {
                let w = model.windows[model.selection]
                Text(w.title.isEmpty ? w.appName : "\(w.appName) — \(w.title)")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: 700)
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 30, material: .hudWindow)
        .environment(\.colorScheme, .dark)
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// ⌥Tab: ochiladi; ⌥ ushlab Tab bosib tanlanadi; ⌥ qo'yib yuborilganda o'tiladi.
@MainActor
final class SwitcherController {
    private let model = SwitcherModel()
    private var flagsMonitor: Any?
    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: NSSize(width: 1000, height: 260)) { SwitcherView(model: self.model) }
        p.panel.level = .modalPanel
        p.onKeyDown = { [weak self] event in self?.handleKey(event) ?? false }
        p.onHide = { [weak self] in self?.removeFlagsMonitor() }
        return p
    }()

    /// Tezkor tugma bosilganda: birinchi marta ochadi, keyingilarida keyingisiga o'tadi.
    func advance(backwards: Bool = false) {
        if floating.isVisible {
            model.move(backwards ? -1 : 1)
            return
        }
        model.reload()
        guard !model.windows.isEmpty else { return }
        let count = CGFloat(model.windows.count)
        let width = min(ScreenUtil.current.visibleFrame.width - 40, count * 96 + (count - 1) * 10 + 32 + 60)
        let size = NSSize(width: max(width, 360), height: 200)
        let screen = ScreenUtil.current.frame
        floating.show(frame: NSRect(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2,
                                    width: size.width, height: size.height), animated: false)
        installFlagsMonitor()
        // ⌥ allaqachon qo'yib yuborilgan bo'lsa — darhol o'tamiz.
        if !NSEvent.modifierFlags.contains(.option) { commit() }
    }

    private func commit() {
        model.activateSelection()
        floating.hide()
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case 48: model.move(event.modifierFlags.contains(.shift) ? -1 : 1); return true // Tab
        case 123: model.move(-1); return true // ←
        case 124: model.move(1); return true  // →
        case 36, 76: commit(); return true    // Enter
        default: return false
        }
    }

    private func installFlagsMonitor() {
        removeFlagsMonitor()
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            if !event.modifierFlags.contains(.option) { self?.commit() }
            return event
        }
    }

    private func removeFlagsMonitor() {
        if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
        flagsMonitor = nil
    }
}
