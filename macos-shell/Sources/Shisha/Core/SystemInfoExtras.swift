import AppKit
import SwiftUI
import CoreAudio
import IOBluetooth
import IOKit

extension SystemAudio {
    /// Joriy chiqish qurilmasi nomi.
    static var outputDeviceName: String? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id) == noErr else { return nil }
        var nameAddr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &nameAddr, 0, nil, &nameSize, &name) == noErr,
              let value = name?.takeRetainedValue() else { return nil }
        return value as String
    }
}

enum NetworkInfo {
    /// Interfeysning IPv4 manzili (masalan, en0 — Wi-Fi).
    static func ipv4(_ interface: String = "en0") -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let p = ptr {
            let ifa = p.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
               String(cString: ifa.ifa_name) == interface {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count),
                               nil, 0, NI_NUMERICHOST) == 0 {
                    return String(cString: host)
                }
            }
            ptr = ifa.ifa_next
        }
        return nil
    }
}

struct BatteryHealth {
    let cycleCount: Int?
    let maxCapacityPercent: Int?
    let condition: String?
}

extension SystemBattery {
    static var health: BatteryHealth {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return BatteryHealth(cycleCount: nil, maxCapacityPercent: nil, condition: nil) }
        defer { IOObjectRelease(service) }
        func prop(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        let cycles = prop("CycleCount") as? Int
        let design = prop("DesignCapacity") as? Int
        let rawMax = (prop("AppleRawMaxCapacity") as? Int) ?? (prop("NominalChargeCapacity") as? Int)
        var percent: Int?
        if let design, let rawMax, design > 0 { percent = min(100, Int((Double(rawMax) / Double(design) * 100).rounded())) }
        var condition: String?
        if let p = percent { condition = p >= 80 ? "Normal" : "Xizmat ko'rsatish tavsiya etiladi" }
        return BatteryHealth(cycleCount: cycles, maxCapacityPercent: percent, condition: condition)
    }
}

struct BluetoothDeviceInfo: Identifiable {
    let id: String
    let name: String
    let connected: Bool
}

extension SystemBluetooth {
    static var pairedDevices: [BluetoothDeviceInfo] {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else { return [] }
        return devices.map { d in
            BluetoothDeviceInfo(id: d.addressString ?? UUID().uuidString,
                                name: d.name ?? "Noma'lum qurilma",
                                connected: d.isConnected())
        }
    }
}

/// Tizim urg'u rangi (Accent color).
enum SystemAccent: Int, CaseIterable, Identifiable {
    case multicolor = -2, graphite = -1, red = 0, orange = 1, yellow = 2, green = 3, blue = 4, purple = 5, pink = 6
    var id: Int { rawValue }

    var color: Color {
        switch self {
        case .multicolor: return .blue
        case .graphite: return .gray
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .purple: return .purple
        case .pink: return .pink
        }
    }

    var title: String {
        switch self {
        case .multicolor: return "Ko'p rangli"
        case .graphite: return "Grafit"
        case .red: return "Qizil"
        case .orange: return "To'q sariq"
        case .yellow: return "Sariq"
        case .green: return "Yashil"
        case .blue: return "Ko'k"
        case .purple: return "Binafsha"
        case .pink: return "Pushti"
        }
    }

    static var current: SystemAccent {
        // Standart UserDefaults global domenni ham o'qiydi.
        guard let value = UserDefaults.standard.object(forKey: "AppleAccentColor") as? Int else { return .multicolor }
        return SystemAccent(rawValue: value) ?? .multicolor
    }

    func apply() {
        if self == .multicolor {
            SystemActions.run("/usr/bin/defaults", ["delete", "-g", "AppleAccentColor"])
            SystemActions.run("/usr/bin/defaults", ["delete", "-g", "AppleHighlightColor"])
        } else {
            SystemActions.run("/usr/bin/defaults", ["write", "-g", "AppleAccentColor", "-int", String(rawValue)])
        }
        let dnc = DistributedNotificationCenter.default()
        dnc.postNotificationName(NSNotification.Name("AppleColorPreferencesChangedNotification"), object: nil, userInfo: nil, deliverImmediately: true)
        dnc.postNotificationName(NSNotification.Name("AppleAquaColorVariantChanged"), object: nil, userInfo: nil, deliverImmediately: true)
    }
}
