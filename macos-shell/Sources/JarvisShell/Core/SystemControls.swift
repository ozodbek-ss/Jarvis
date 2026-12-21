import AppKit
import AudioToolbox
import CoreAudio
import CoreWLAN
import IOKit.ps

/// Tovush (CoreAudio).
enum SystemAudio {
    private static func defaultOutput() -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return status == noErr ? id : nil
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    static var volume: Double {
        get {
            guard let device = defaultOutput() else { return 0 }
            var addr = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
            var value = Float32(0)
            var size = UInt32(MemoryLayout<Float32>.size)
            let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value)
            return status == noErr ? Double(value) : 0
        }
        set {
            guard let device = defaultOutput() else { return }
            var addr = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
            var value = Float32(max(0, min(1, newValue)))
            AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
            if newValue > 0.001 && muted { muted = false }
        }
    }

    static var muted: Bool {
        get {
            guard let device = defaultOutput() else { return false }
            var addr = address(kAudioDevicePropertyMute)
            var value = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value)
            return status == noErr && value != 0
        }
        set {
            guard let device = defaultOutput() else { return }
            var addr = address(kAudioDevicePropertyMute)
            var value = UInt32(newValue ? 1 : 0)
            AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
        }
    }
}

/// Ichki displey yorug'ligi (DisplayServices — Intel va Sonoma'da ishlaydi).
enum SystemBrightness {
    private typealias GetFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetFn = @convention(c) (UInt32, Float) -> Int32

    private static let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let getFn: GetFn? = {
        guard let handle, let sym = dlsym(handle, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(sym, to: GetFn.self)
    }()
    private static let setFn: SetFn? = {
        guard let handle, let sym = dlsym(handle, "DisplayServicesSetBrightness") else { return nil }
        return unsafeBitCast(sym, to: SetFn.self)
    }()

    static var isAvailable: Bool { getFn != nil && current != nil }

    static var current: Double? {
        guard let getFn else { return nil }
        var value: Float = 0
        return getFn(CGMainDisplayID(), &value) == 0 ? Double(value) : nil
    }

    static func set(_ value: Double) {
        _ = setFn?(CGMainDisplayID(), Float(max(0.02, min(1, value))))
    }
}

/// Wi-Fi (CoreWLAN).
enum SystemWiFi {
    private static var iface: CWInterface? { CWWiFiClient.shared().interface() }

    static var isOn: Bool { iface?.powerOn() ?? false }
    /// Sonoma'da SSID uchun joylashuv ruxsati kerak — bo'lmasa nil.
    static var networkName: String? { iface?.ssid() }

    static func set(_ on: Bool) {
        do { try iface?.setPower(on) } catch { NSLog("JarvisShell: Wi-Fi: \(error.localizedDescription)") }
    }
}

/// Bluetooth (IOBluetooth'ning eksport qilingan funksiyalari).
enum SystemBluetooth {
    private typealias GetFn = @convention(c) () -> Int32
    private typealias SetFn = @convention(c) (Int32) -> Void

    private static let handle = dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_LAZY)
    private static let getFn: GetFn? = {
        guard let handle, let sym = dlsym(handle, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        return unsafeBitCast(sym, to: GetFn.self)
    }()
    private static let setFn: SetFn? = {
        guard let handle, let sym = dlsym(handle, "IOBluetoothPreferenceSetControllerPowerState") else { return nil }
        return unsafeBitCast(sym, to: SetFn.self)
    }()

    static var isOn: Bool? { getFn.map { $0() != 0 } }
    static func set(_ on: Bool) { setFn?(on ? 1 : 0) }
}

enum SystemAppearance {
    static var isDark: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    static func setDark(_ dark: Bool) {
        let source = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark ? "true" : "false")"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error { NSLog("JarvisShell: qorong'i rejim: \(error)") }
    }
}

struct BatteryState {
    let percent: Int
    let charging: Bool
    let onAC: Bool
}

enum SystemBattery {
    static var state: BatteryState? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let current = desc["Current Capacity"] as? Int,
                  let maximum = desc["Max Capacity"] as? Int, maximum > 0 else { continue }
            return BatteryState(
                percent: Int((Double(current) / Double(maximum) * 100).rounded()),
                charging: desc["Is Charging"] as? Bool ?? false,
                onAC: (desc["Power Source State"] as? String) == "AC Power"
            )
        }
        return nil
    }
}

enum SystemActions {
    static func lockScreen() {
        typealias LockFn = @convention(c) () -> Void
        if let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY),
           let sym = dlsym(handle, "SACLockScreenImmediate") {
            unsafeBitCast(sym, to: LockFn.self)()
        } else {
            run("/usr/bin/pmset", ["displaysleepnow"])
        }
    }

    static func sleep() { run("/usr/bin/pmset", ["sleepnow"]) }
    static func displaySleep() { run("/usr/bin/pmset", ["displaysleepnow"]) }

    static func screenshot() {
        run("/usr/bin/open", ["-a", "Screenshot"])
    }

    static func openSystemSettings(_ pane: String? = nil) {
        if let pane, let url = URL(string: "x-apple.systempreferences:\(pane)") {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
        }
    }

    static func openTrash() {
        NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory() + "/.Trash"))
    }

    /// "restart", "shut down", "log out" — tizim tasdiq oynasi bilan.
    static func systemEvents(_ command: String) {
        let source = "tell application \"System Events\" to \(command)"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error { NSLog("JarvisShell: \(command): \(error)") }
    }

    static func emptyTrash() {
        let source = "tell application \"Finder\" to empty trash"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
    }

    /// Tizim Dock'ini butunlay yashirish (qaytarib bo'ladi).
    static func setSystemDockHidden(_ hidden: Bool) {
        if hidden {
            run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", "true"])
            run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide-delay", "-float", "1000"])
        } else {
            run("/usr/bin/defaults", ["delete", "com.apple.dock", "autohide-delay"])
            run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", "false"])
        }
        run("/usr/bin/killall", ["Dock"])
    }

    static var isSystemDockHidden: Bool {
        let dock = UserDefaults(suiteName: "com.apple.dock")
        return (dock?.double(forKey: "autohide-delay") ?? 0) > 100
    }

    @discardableResult
    static func run(_ path: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus
        } catch {
            NSLog("JarvisShell: \(path) ishga tushmadi: \(error.localizedDescription)")
            return -1
        }
    }
}
