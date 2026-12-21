import Foundation
import Darwin

/// CPU, xotira va disk ko'rsatkichlari.
final class SystemStats {
    private var lastTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?

    /// 0…1 oralig'ida CPU yuklamasi (oldingi chaqiruvdan beri).
    func cpuUsage() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let t = (user: UInt64(info.cpu_ticks.0), system: UInt64(info.cpu_ticks.1),
                 idle: UInt64(info.cpu_ticks.2), nice: UInt64(info.cpu_ticks.3))
        defer { lastTicks = t }
        guard let last = lastTicks else { return 0 }
        let busy = Double((t.user - last.user) + (t.system - last.system) + (t.nice - last.nice))
        let total = busy + Double(t.idle - last.idle)
        return total > 0 ? busy / total : 0
    }

    /// (ishlatilgan, jami) baytlarda.
    func memory() -> (used: UInt64, total: UInt64) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, total) }
        let page = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return (min(used, total), total)
    }

    /// (bo'sh, jami) baytlarda — tizim diski.
    static func disk() -> (free: Int64, total: Int64) {
        let url = URL(fileURLWithPath: "/")
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        return (values?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(values?.volumeTotalCapacity ?? 0))
    }

    static func format(bytes: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useGB, .useMB]
        return f.string(fromByteCount: bytes)
    }

    static var uptime: String {
        let s = Int(ProcessInfo.processInfo.systemUptime)
        let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
        if d > 0 { return "\(d) kun \(h) soat" }
        return "\(h) soat \(m) daqiqa"
    }
}

/// "Bu Mac haqida" ma'lumotlari.
enum MacInfo {
    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }

    static var modelIdentifier: String { sysctlString("hw.model") ?? "Mac" }

    static var modelName: String {
        switch modelIdentifier {
        case "MacBookAir8,1": return "MacBook Air (Retina, 13 dyuym, 2018)"
        case "MacBookAir8,2": return "MacBook Air (Retina, 13 dyuym, 2019)"
        case "MacBookAir9,1": return "MacBook Air (Retina, 13 dyuym, 2020)"
        default: return modelIdentifier
        }
    }

    static var processor: String {
        (sysctlString("machdep.cpu.brand_string") ?? "Protsessor")
            .replacingOccurrences(of: "(R)", with: "")
            .replacingOccurrences(of: "(TM)", with: "")
            .replacingOccurrences(of: "  ", with: " ")
    }

    static var memory: String {
        "\(ProcessInfo.processInfo.physicalMemory / 1_073_741_824) GB"
    }

    static var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let name: String
        switch v.majorVersion {
        case 14: name = "Sonoma"
        case 15: name = "Sequoia"
        case 26: name = "Tahoe"
        default: name = ""
        }
        return "macOS \(name) \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }
}
