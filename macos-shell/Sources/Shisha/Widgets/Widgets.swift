import AppKit
import SwiftUI

@MainActor
final class WidgetsModel: NSObject, ObservableObject {
    @Published var now = Date()
    @Published var battery: BatteryState?
    @Published var cpu: Double = 0
    @Published var memUsed: UInt64 = 0
    @Published var memTotal: UInt64 = 1
    @Published var diskFree: Int64 = 0
    @Published var diskTotal: Int64 = 1
    @Published var monthOffset = 0

    private let stats = SystemStats()
    private var timer: Timer?

    func start() {
        refresh()
        guard timer == nil else { return }
        let t = Timer(timeInterval: 2, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    @objc func refresh() {
        now = Date()
        battery = SystemBattery.state
        cpu = stats.cpuUsage()
        let m = stats.memory()
        memUsed = m.used
        memTotal = max(1, m.total)
        let d = SystemStats.disk()
        diskFree = d.free
        diskTotal = max(1, d.total)
    }
}

/// Tahoe Bildirishnomalar markazi: o'ng tomonda ustma-ust shisha vidjetlar.
struct WidgetsView: View {
    @ObservedObject var model: WidgetsModel

    private let uz = Locale(identifier: "uz_Latn_UZ")

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    clockWidget
                    batteryWidget
                }
                calendarWidget
                systemWidget
                Button("Tizim bildirishnomalari sozlamalari…") {
                    SystemActions.openSystemSettings("com.apple.Notifications-Settings.extension")
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            }
            .padding(18)
        }
        .frame(width: 380)
        .frame(maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // MARK: Soat

    private var clockWidget: some View {
        widget {
            VStack(spacing: 6) {
                AnalogClock(date: model.now)
                    .frame(width: 92, height: 92)
                Text("Toshkent").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Batareya

    private var batteryWidget: some View {
        widget {
            VStack(spacing: 8) {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.12), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(model.battery?.percent ?? 0) / 100)
                        .stroke(batteryColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: model.battery?.charging == true ? "bolt.fill" : "laptopcomputer")
                        .font(.system(size: 22, weight: .semibold))
                }
                .frame(width: 78, height: 78)
                Text(model.battery.map { "\($0.percent)%" } ?? "—")
                    .font(.system(size: 13, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var batteryColor: Color {
        guard let b = model.battery else { return .gray }
        if b.charging || b.onAC { return .green }
        return b.percent <= 20 ? .red : .green
    }

    // MARK: Kalendar

    private var calendarWidget: some View {
        let cal = Calendar(identifier: .gregorian)
        let month = cal.date(byAdding: .month, value: model.monthOffset, to: model.now) ?? model.now
        let days = monthGrid(for: month, calendar: cal)
        let title = month.formatted(.dateTime.month(.wide).year().locale(uz))
        return widget {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title.capitalized).font(.system(size: 15, weight: .bold))
                    Spacer()
                    Button { model.monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.plain)
                    Button { model.monthOffset = 0 } label: { Image(systemName: "circle.fill").font(.system(size: 6)) }
                        .buttonStyle(.plain)
                    Button { model.monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.plain)
                }
                .foregroundStyle(.primary)
                let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"], id: \.self) { d in
                        Text(d).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    }
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        if let day {
                            let isToday = cal.isDate(day, inSameDayAs: model.now)
                            Text("\(cal.component(.day, from: day))")
                                .font(.system(size: 12, weight: isToday ? .bold : .regular))
                                .foregroundStyle(isToday ? Color.white : Color.primary)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(isToday ? Color.red : Color.clear))
                        } else {
                            Color.clear.frame(width: 26, height: 26)
                        }
                    }
                }
            }
        }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app")) }
    }

    private func monthGrid(for date: Date, calendar: Calendar) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        // Dushanbadan boshlanadigan hafta
        let weekday = calendar.component(.weekday, from: interval.start) // 1 = yakshanba
        let leading = (weekday + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for i in 0..<count {
            cells.append(calendar.date(byAdding: .day, value: i, to: interval.start))
        }
        return cells
    }

    // MARK: Tizim

    private var systemWidget: some View {
        widget {
            VStack(alignment: .leading, spacing: 12) {
                Text("Tizim").font(.system(size: 15, weight: .bold))
                meter(title: "Protsessor", symbol: "cpu", value: model.cpu,
                      detail: "\(Int(model.cpu * 100))%")
                meter(title: "Xotira", symbol: "memorychip", value: Double(model.memUsed) / Double(model.memTotal),
                      detail: "\(SystemStats.format(bytes: Int64(model.memUsed))) / \(SystemStats.format(bytes: Int64(model.memTotal)))")
                meter(title: "Disk", symbol: "internaldrive",
                      value: 1 - Double(model.diskFree) / Double(model.diskTotal),
                      detail: "\(SystemStats.format(bytes: model.diskFree)) bo'sh")
                HStack {
                    Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary)
                    Text("Ishlash vaqti: \(SystemStats.uptime)").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func meter(title: String, symbol: String, value: Double, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Image(systemName: symbol).frame(width: 18)
                Text(title).font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text(detail).font(.system(size: 11.5)).foregroundStyle(.secondary).monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.10))
                    Capsule()
                        .fill(value > 0.85 ? Color.orange : Color.accentColor)
                        .frame(width: max(6, g.size.width * min(1, max(0, value))))
                }
            }
            .frame(height: 6)
        }
    }

    private func widget<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity)
            .liquidGlass(cornerRadius: 24)
    }
}

struct AnalogClock: View {
    let date: Date

    var body: some View {
        let cal = Calendar.current
        let h = Double(cal.component(.hour, from: date) % 12)
        let m = Double(cal.component(.minute, from: date))
        let s = Double(cal.component(.second, from: date))
        ZStack {
            Circle().fill(Color.white)
            ForEach(0..<12) { i in
                Capsule()
                    .fill(Color.black.opacity(i % 3 == 0 ? 0.85 : 0.35))
                    .frame(width: i % 3 == 0 ? 2.5 : 1.5, height: i % 3 == 0 ? 8 : 5)
                    .offset(y: -38)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            hand(width: 3.5, length: 24, angle: (h + m / 60) * 30, color: .black)
            hand(width: 2.5, length: 34, angle: (m + s / 60) * 6, color: .black)
            hand(width: 1.2, length: 38, angle: s * 6, color: .orange)
            Circle().fill(Color.orange).frame(width: 5, height: 5)
        }
    }

    private func hand(width: CGFloat, length: CGFloat, angle: Double, color: Color) -> some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .rotationEffect(.degrees(angle))
    }
}

@MainActor
final class WidgetsController {
    private let model = WidgetsModel()
    private lazy var floating: FloatingPanel = {
        let p = FloatingPanel(size: NSSize(width: 420, height: 800)) { WidgetsView(model: self.model) }
        p.panel.level = .statusBar
        p.onHide = { [weak self] in self?.model.stop() }
        return p
    }()

    func toggle() { floating.isVisible ? hide() : show() }

    func show() {
        model.monthOffset = 0
        model.start()
        let v = ScreenUtil.current.visibleFrame
        floating.show(frame: NSRect(x: v.maxX - 420, y: v.minY, width: 420, height: v.height))
    }

    func hide() { floating.hide() }
}
