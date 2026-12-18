// Core.swift — Logging, ADB Wi-Fi / Call Monitor, Smart Dual-Mode Audio Streamer, Contacts/Recents, Unified AppState

import AppKit
import AVFoundation
import Combine

// MARK: - Logging

final class AppLog: @unchecked Sendable {
    static let shared = AppLog()
    private(set) var lines: [String] = []
    var onLine: ((String) -> Void)?
    private let fileQueue = DispatchQueue(label: "log.file")

    static let fileURL: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("PhoneHeadset.log")
    }()

    func add(_ text: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        let line = "[\(f.string(from: Date()))] \(text)"
        DispatchQueue.main.async {
            self.lines.append(line)
            if self.lines.count > 2000 { self.lines.removeFirst(500) }
            self.onLine?(line)
        }
        print(line)
        fileQueue.async { self.appendToFile(line + "\n") }
    }

    private func appendToFile(_ s: String) {
        let url = AppLog.fileURL
        guard let data = s.data(using: .utf8) else { return }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(data); try? h.close()
        } else {
            try? data.write(to: url)
        }
    }
}

func log(_ text: String) { AppLog.shared.add(text) }

// MARK: - Models

enum ActiveStreamMode: Equatable {
    case none
    case media
    case callVoice
}

struct PhoneContact: Identifiable, Equatable, Hashable, Codable {
    let id: String
    let name: String
    let number: String
    let digits: String

    var initials: String {
        let words = name.split(separator: " ")
        let chars = words.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }
        return chars.isEmpty ? "#" : chars.joined()
    }
}

struct RecentCall: Identifiable, Equatable, Codable {
    let id: String
    let name: String?
    let number: String
    let type: Int // 1=incoming, 2=outgoing, 3=missed, 5=rejected
    let date: Date
}

struct CachedDirectory: Codable {
    let contacts: [PhoneContact]
    let recents: [RecentCall]

    static var cacheURL: URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/PhoneHeadset")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("directory.json")
    }

    static func save(contacts: [PhoneContact], recents: [RecentCall]) {
        if let data = try? JSONEncoder().encode(CachedDirectory(contacts: contacts, recents: recents)) {
            try? data.write(to: cacheURL)
        }
    }

    static func load() -> CachedDirectory? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(CachedDirectory.self, from: data)
    }
}

func normalizePhoneDigits(_ s: String) -> String {
    let d = s.filter { $0.isNumber }
    return d.count > 10 ? String(d.suffix(10)) : d
}

struct DiscoveredDevice: Identifiable, Equatable {
    enum Transport: Equatable { case wifi, usb, mdns }
    var id: String { address }
    let address: String
    let label: String
    let transport: Transport
    let isConnected: Bool
    let isOffline: Bool
}

struct AdbStatus: Equatable {
    var serial: String?
    var isWifi: Bool = false
    var model: String?
    var callState: Int = 0 // 0 = idle, 1 = ringing, 2 = active/dialing
    var incomingNumber: String?

    var isConnected: Bool { serial != nil }
}

// MARK: - ADB + scrcpy Engine (Wireless / USB Audio & Call Control)

final class AdbAudioEngine {
    private var proc: Process?
    private(set) var activeMode: ActiveStreamMode = .none
    private var desiredMode: ActiveStreamMode = .none
    private var activeSerial: String?
    var onStreamChange: ((ActiveStreamMode) -> Void)?

    static func tool(_ name: String) -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let dirs = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/Library/Android/sdk/platform-tools",
            "/usr/bin"
        ]
        for dir in dirs {
            let p = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }

    static func runAdb(_ args: [String], timeout: TimeInterval = 4.0) -> String {
        guard let adb = tool("adb") else { return "" }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: adb)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return "" }

        var outputData = Data()
        let readGroup = DispatchGroup()
        readGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            outputData = pipe.fileHandleForReading.readDataToEndOfFile()
            readGroup.leave()
        }

        let sem = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in sem.signal() }
        if sem.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            _ = readGroup.wait(timeout: .now() + 0.5)
            return ""
        }
        _ = readGroup.wait(timeout: .now() + 1.0)
        return String(data: outputData, encoding: .utf8) ?? ""
    }

    static func discoverDevices() -> [DiscoveredDevice] {
        var byAddr: [String: DiscoveredDevice] = [:]

        // 1. Currently known ADB devices (USB & Wi-Fi)
        let devOut = runAdb(["devices", "-l"], timeout: 3.0)
        for line in devOut.split(separator: "\n").dropFirst() {
            let parts = line.split(whereSeparator: { $0.isWhitespace })
            guard parts.count >= 2 else { continue }
            let serial = String(parts[0])
            let state = String(parts[1])
            let model = parts.first(where: { $0.hasPrefix("model:") }).map { String($0.dropFirst(6)).replacingOccurrences(of: "_", with: " ") }
            let isWifi = serial.contains(":")
            let dev = DiscoveredDevice(
                address: serial,
                label: model ?? (isWifi ? "Wi-Fi Android" : serial),
                transport: isWifi ? .wifi : .usb,
                isConnected: state == "device",
                isOffline: state == "offline"
            )
            byAddr[serial] = dev
        }

        // 2. Nearby Android devices advertised over mDNS (Wireless Debugging / tcpip)
        let mdnsOut = runAdb(["mdns", "services"], timeout: 3.0)
        for line in mdnsOut.split(separator: "\n").dropFirst() {
            let parts = line.split(whereSeparator: { $0.isWhitespace })
            guard parts.count >= 3 else { continue }
            let serviceName = String(parts[0])
            let serviceType = String(parts[1])
            let hostPort = String(parts[2])
            // Only connectable ADB services (skip pairing-only services)
            guard serviceType.contains("_adb._tcp") || serviceType.contains("_adb-tls-connect._tcp") else { continue }
            if let existing = byAddr[hostPort], existing.isConnected { continue }
            byAddr[hostPort] = DiscoveredDevice(
                address: hostPort,
                label: serviceName,
                transport: .mdns,
                isConnected: false,
                isOffline: false
            )
        }

        return byAddr.values.sorted { a, b in
            if a.isConnected != b.isConnected { return a.isConnected }
            if a.isOffline != b.isOffline { return !a.isOffline }
            return a.address < b.address
        }
    }

    static func connect(address: String) -> (Bool, String) {
        let target = address.contains(":") ? address : "\(address):5555"
        let res = runAdb(["connect", target], timeout: 5.0).trimmingCharacters(in: .whitespacesAndNewlines)
        let ok = res.lowercased().contains("connected") && !res.lowercased().contains("cannot") && !res.lowercased().contains("failed")
        log("ADB connect \(target): \(res)")
        return (ok, res.isEmpty ? "No response from \(target)" : res)
    }

    static func disconnect(address: String) {
        let res = runAdb(["disconnect", address], timeout: 3.0).trimmingCharacters(in: .whitespacesAndNewlines)
        log("ADB disconnect \(address): \(res)")
    }

    static func pollStatus(preferredSerial: String? = nil) -> (AdbStatus, [DiscoveredDevice]) {
        let devices = discoverDevices()
        let online = devices.filter { $0.isConnected }

        let chosen: DiscoveredDevice?
        if let pref = preferredSerial, let match = online.first(where: { $0.address == pref }) {
            chosen = match
        } else {
            chosen = online.first(where: { $0.transport == .wifi }) ?? online.first
        }

        guard let dev = chosen else { return (AdbStatus(), devices) }
        var st = AdbStatus(serial: dev.address, isWifi: dev.transport == .wifi, model: dev.label)

        let cmd = "dumpsys telephony.registry | grep -E 'mCallState=|mCallIncomingNumber='; dumpsys telecom | grep -E 'state=(RINGING|DIALING|CONNECTING|ACTIVE)'"
        let tel = runAdb(["-s", dev.address, "shell", cmd], timeout: 3.0)
        var maxState = 0
        var number: String?
        for raw in tel.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("mCallState="), let v = Int(line.dropFirst("mCallState=".count)) {
                if v == 1 { maxState = 1 }
                else if v == 2 && maxState != 1 { maxState = 2 }
            } else if line.hasPrefix("mCallIncomingNumber=") {
                let n = String(line.dropFirst("mCallIncomingNumber=".count)).trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { number = n }
            } else if line.contains("state=RINGING") {
                maxState = 1
            } else if line.contains("state=DIALING") || line.contains("state=CONNECTING") || line.contains("state=ACTIVE") {
                if maxState != 1 { maxState = 2 }
            }
        }
        st.callState = maxState
        st.incomingNumber = number
        return (st, devices)
    }

    static func fetchDeviceName(serial: String) -> String? {
        let out = runAdb(["-s", serial, "shell", "settings", "get", "global", "device_name"], timeout: 3.0)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if out.isEmpty || out == "null" || out.contains("\n") || out.lowercased().hasPrefix("adb:") || out.lowercased().hasPrefix("error:") {
            return nil
        }
        return out
    }

    static func getVoiceCallVolume(serial: String) -> Int? {
        let out = runAdb(["-s", serial, "shell", "cmd", "media_session", "volume", "--stream", "0", "--get"], timeout: 3.0)
        // Parses: "[V] volume is 7 in range [1..7]"
        guard let r = out.range(of: "volume is ") else { return nil }
        let rest = out[r.upperBound...]
        let digits = rest.prefix(while: { $0.isNumber })
        return Int(digits)
    }

    static func setVoiceCallVolume(serial: String, level: Int) {
        _ = runAdb(["-s", serial, "shell", "cmd", "media_session", "volume", "--stream", "0", "--set", "\(level)"], timeout: 3.0)
    }

    static func answerCall(serial: String) {
        log("ADB: answering call")
        _ = runAdb(["-s", serial, "shell", "input", "keyevent", "5"])
    }

    static func endCall(serial: String) {
        log("ADB: ending/rejecting call")
        _ = runAdb(["-s", serial, "shell", "input", "keyevent", "6"])
    }

    static func dial(serial: String, number: String) -> String? {
        log("ADB: dialing \(number)")
        let encoded = number.replacingOccurrences(of: "#", with: "%23")
        let out = runAdb(["-s", serial, "shell", "am", "start", "-a", "android.intent.action.CALL", "-d", "tel:\(encoded)"], timeout: 4.0)
        if out.contains("SecurityException") || out.contains("Permission Denial") || out.contains("Error:") {
            log("ADB dial blocked by phone security: \(out.trimmingCharacters(in: .whitespacesAndNewlines))")
            // Fallback: open dialer with number pre-filled
            _ = runAdb(["-s", serial, "shell", "am", "start", "-a", "android.intent.action.DIAL", "-d", "tel:\(encoded)"], timeout: 4.0)
            return "On Xiaomi/Redmi/Oppo: enable 'USB debugging (Security settings)' in Developer Options for direct calling."
        }
        return nil
    }

    static func fetchContacts(serial: String, fallbackRecents: [RecentCall] = []) -> [PhoneContact] {
        var out = runAdb(["-s", serial, "shell", "content", "query",
                          "--uri", "content://com.android.contacts/data/phones",
                          "--projection", "display_name:data1"], timeout: 10.0)
        // Some OEM skins (MIUI/HyperOS) return empty or restrict /data/phones; try /data with mimetype filter
        if !out.contains("Row:") {
            if out.contains("SecurityException") || out.contains("Permission Denial") {
                log("Contacts query restricted by OEM security: \(out.prefix(160))")
            }
            let alt = runAdb(["-s", serial, "shell",
                              "content query --uri content://com.android.contacts/data --projection display_name:data1 --where \"mimetype='vnd.android.cursor.item/phone_v2'\""],
                             timeout: 10.0)
            if alt.contains("Row:") { out = alt }
        }

        var seen = Set<String>()
        var result: [PhoneContact] = []
        for line in out.split(separator: "\n") {
            let s = String(line)
            guard let nameRange = s.range(of: "display_name="),
                  let dataRange = s.range(of: ", data1=", range: nameRange.upperBound..<s.endIndex) else { continue }
            let name = String(s[nameRange.upperBound..<dataRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let number = String(s[dataRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !number.isEmpty, number != "NULL" else { continue }
            let displayName = (name.isEmpty || name == "NULL") ? number : name
            let digits = normalizePhoneDigits(number)
            let dedupeKey = "\(displayName.lowercased())|\(digits.isEmpty ? number : digits)"
            guard !seen.contains(dedupeKey) else { continue }
            seen.insert(dedupeKey)
            result.append(PhoneContact(id: dedupeKey, name: displayName, number: number, digits: digits))
        }

        // Fallback: if OEM blocks Contacts provider (e.g. Xiaomi HyperOS without Security debugging),
        // populate contacts from named recent calls so Contacts & Siri still work!
        if result.isEmpty && !fallbackRecents.isEmpty {
            for r in fallbackRecents {
                guard let name = r.name, !name.isEmpty else { continue }
                let digits = normalizePhoneDigits(r.number)
                let dedupeKey = "\(name.lowercased())|\(digits.isEmpty ? r.number : digits)"
                guard !seen.contains(dedupeKey) else { continue }
                seen.insert(dedupeKey)
                result.append(PhoneContact(id: dedupeKey, name: name, number: r.number, digits: digits))
            }
            if !result.isEmpty {
                log("Contacts provider blocked on phone; loaded \(result.count) contacts from call history")
            }
        }

        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func fetchRecents(serial: String) -> [RecentCall] {
        let out = runAdb(["-s", serial, "shell",
                          "content query --uri content://call_log/calls --projection name:number:type:date --sort 'date DESC'"],
                         timeout: 8.0)
        var result: [RecentCall] = []
        for (idx, line) in out.split(separator: "\n").prefix(50).enumerated() {
            let s = String(line)
            guard let rName = s.range(of: "name="),
                  let rNum = s.range(of: ", number=", range: rName.upperBound..<s.endIndex),
                  let rType = s.range(of: ", type=", range: rNum.upperBound..<s.endIndex),
                  let rDate = s.range(of: ", date=", range: rType.upperBound..<s.endIndex) else { continue }
            let rawName = String(s[rName.upperBound..<rNum.lowerBound]).trimmingCharacters(in: .whitespaces)
            let number = String(s[rNum.upperBound..<rType.lowerBound]).trimmingCharacters(in: .whitespaces)
            let typeVal = Int(s[rType.upperBound..<rDate.lowerBound].trimmingCharacters(in: .whitespaces)) ?? 1
            let ms = Double(s[rDate.upperBound...].trimmingCharacters(in: .whitespaces)) ?? 0
            guard !number.isEmpty, number != "NULL" else { continue }
            let name: String? = (rawName.isEmpty || rawName == "NULL") ? nil : rawName
            result.append(RecentCall(id: "\(idx)-\(number)-\(Int(ms))",
                                     name: name, number: number, type: typeVal,
                                     date: Date(timeIntervalSince1970: ms / 1000.0)))
        }
        return result
    }

    static func switchToWifi(completion: @escaping (Bool, String) -> Void) {
        DispatchQueue.global().async {
            let (st, _) = pollStatus()
            if st.isWifi, let s = st.serial {
                let msg = "Already connected over Wi-Fi (\(s))"
                log(msg)
                DispatchQueue.main.async { completion(true, msg) }
                return
            }
            let ipOut = runAdb(["-d", "shell", "ip", "-o", "-4", "addr", "show", "wlan0"])
            let ip = ipOut.split(whereSeparator: { $0.isWhitespace })
                .first(where: { $0.contains("/") && $0.contains(".") })
                .map { String($0.split(separator: "/")[0]) }
            guard let ip = ip, !ip.isEmpty else {
                let msg = "Plug in USB once with phone on the same Wi-Fi, then click Switch Wi-Fi."
                log(msg)
                DispatchQueue.main.async { completion(false, msg) }
                return
            }
            _ = runAdb(["-d", "tcpip", "5555"])
            Thread.sleep(forTimeInterval: 1.5)
            let res = runAdb(["connect", "\(ip):5555"]).trimmingCharacters(in: .whitespacesAndNewlines)
            let ok = res.lowercased().contains("connected")
            log("Wi-Fi ADB (\(ip):5555): \(res)")
            DispatchQueue.main.async { completion(ok, ok ? "Connected wirelessly to \(ip):5555 — you can unplug the cable!" : res) }
        }
    }

    func sync(desired: ActiveStreamMode, serial: String?) {
        desiredMode = desired
        guard desired != .none, let serial = serial else {
            if proc != nil || activeMode != .none {
                stopProcess()
                DispatchQueue.main.async { self.onStreamChange?(.none) }
            }
            return
        }
        if activeMode == desired && activeSerial == serial && proc?.isRunning == true {
            return
        }
        launch(mode: desired, serial: serial)
    }

    private func launch(mode: ActiveStreamMode, serial: String) {
        stopProcess()
        guard let scrcpy = AdbAudioEngine.tool("scrcpy") else {
            log("scrcpy not found. Install with: brew install scrcpy")
            return
        }
        let source = (mode == .media) ? "playback" : "voice-call-downlink"
        let buffer = serial.contains(":") ? "120" : "60"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: scrcpy)
        p.arguments = ["-s", serial, "--no-video", "--no-window", "--no-control",
                       "--audio-source=\(source)", "--audio-buffer=\(buffer)"]
        var env = ProcessInfo.processInfo.environment
        if let adb = AdbAudioEngine.tool("adb") { env["ADB"] = adb }
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { return }
            for line in s.split(separator: "\n") {
                if line.contains("WARN:") || line.contains("ERROR:") || line.contains("Device:") {
                    log("scrcpy: \(line)")
                }
            }
        }
        p.terminationHandler = { [weak self] pr in
            pipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                guard let self = self, self.proc === pr else { return }
                log("Audio stream (\(source)) stopped (exit \(pr.terminationStatus))")
                self.proc = nil
                self.activeMode = .none
                self.activeSerial = nil
                self.onStreamChange?(.none)
            }
        }
        do {
            try p.run()
            proc = p
            activeMode = mode
            activeSerial = serial
            log("Streaming \(mode == .media ? "phone media" : "caller's voice") to Mac [\(serial)]")
            DispatchQueue.main.async { self.onStreamChange?(mode) }
        } catch {
            log("Failed to launch scrcpy: \(error)")
        }
    }

    func stop() {
        desiredMode = .none
        stopProcess()
        DispatchQueue.main.async { self.onStreamChange?(.none) }
    }

    private func stopProcess() {
        if let p = proc, p.isRunning { p.terminate() }
        proc = nil
        activeMode = .none
        activeSerial = nil
    }
}

// MARK: - Unified Reactive App State

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let audio = AdbAudioEngine()

    // User toggles — BOTH can stay ON at the same time!
    @Published var mediaEnabled: Bool {
        didSet {
            UserDefaults.standard.set(mediaEnabled, forKey: "mediaEnabled")
            reconcileAudio()
        }
    }
    @Published var callVoiceEnabled: Bool {
        didSet {
            UserDefaults.standard.set(callVoiceEnabled, forKey: "callVoiceEnabled")
            reconcileAudio()
        }
    }
    @Published var quietPhoneDuringCalls: Bool {
        didSet {
            UserDefaults.standard.set(quietPhoneDuringCalls, forKey: "quietPhoneDuringCalls")
            if !quietPhoneDuringCalls { restorePhoneCallVolume() }
        }
    }

    // Live connection status & discovered devices
    @Published var adbStatus = AdbStatus()
    @Published var discoveredDevices: [DiscoveredDevice] = []
    @Published var selectedSerial: String? {
        didSet { UserDefaults.standard.set(selectedSerial, forKey: "selectedSerial") }
    }
    @Published var connectingAddress: String?
    @Published var phoneFriendlyName: String?

    // Live audio stream status
    @Published var activeStream: ActiveStreamMode = .none

    // Live call state
    @Published var isRinging = false
    @Published var isInCall = false
    @Published var callerLabel: String = "Unknown Caller"
    @Published var callerSubLabel: String? = nil
    @Published var callStartedAt: Date?
    @Published var callElapsed: Int = 0

    // Synced Contacts & Recents from Android
    @Published var contacts: [PhoneContact] = []
    @Published var recents: [RecentCall] = []
    @Published var isSyncingContacts = false
    private var lastSyncedSerial: String?

    // Phone call volume save/restore so phone doesn't blast alongside Mac
    private var savedCallVolume: Int?
    private var savedCallVolumeSerial: String?

    // Ringtone preference
    static let ringtoneDir = "/System/Library/PrivateFrameworks/ToneLibrary.framework/Versions/A/Resources/Ringtones"
    static let availableRingtones: [(name: String, file: String)] = {
        let candidates: [(String, String)] = [
            ("Reflection", "Reflection.m4r"),
            ("Opening", "Opening.m4r"),
            ("Radial", "Radial-EncoreInfinitum.m4r"),
            ("Arpeggio", "Arpeggio-EncoreInfinitum.m4r"),
            ("Marimba", "Marimba.m4r"),
            ("Silk", "Silk.m4r"),
            ("Daybreak", "Daybreak-EncoreInfinitum.m4r"),
            ("Apex", "Apex.m4r"),
            ("Beacon", "Beacon.m4r"),
            ("Chimes", "Chimes.m4r"),
            ("Harp", "Harp.m4r"),
            ("Old Phone", "Old Phone.m4r")
        ]
        let existing = candidates.filter { FileManager.default.fileExists(atPath: "\(ringtoneDir)/\($0.1)") }
        return existing.isEmpty ? [("System Default", "")] : existing
    }()

    @Published var selectedRingtone: String {
        didSet { UserDefaults.standard.set(selectedRingtone, forKey: "selectedRingtone") }
    }
    @Published var isPreviewingRingtone = false

    // Feedback banner inside popover
    @Published var toastMessage: String?
    @Published var isSwitchingWifi = false
    @Published var pendingSearchQuery: String?

    private var pollTimer: Timer?
    private var tickTimer: Timer?
    private var ringtonePlayer: AVAudioPlayer?
    private var pollInFlight = false
    private var isSimulatingCall = false
    private var queuedCallQuery: String?

    var onCallBannerUpdate: (() -> Void)?
    var onStatusBarUpdate: (() -> Void)?
    var onOpenPanel: (() -> Void)?

    var isAnyConnected: Bool { adbStatus.isConnected }

    var displayPhoneName: String {
        if let n = phoneFriendlyName, !n.isEmpty { return n }
        if let m = adbStatus.model, !m.isEmpty { return m }
        return "Android Phone"
    }

    var connectionSummary: String {
        guard adbStatus.isConnected else { return "Disconnected" }
        return adbStatus.isWifi ? "Connected over Wi-Fi" : "Connected over USB"
    }

    private init() {
        let defs = UserDefaults.standard
        if defs.object(forKey: "mediaEnabled") == nil { defs.set(true, forKey: "mediaEnabled") }
        if defs.object(forKey: "callVoiceEnabled") == nil { defs.set(true, forKey: "callVoiceEnabled") }
        if defs.object(forKey: "quietPhoneDuringCalls") == nil { defs.set(true, forKey: "quietPhoneDuringCalls") }

        self.mediaEnabled = defs.bool(forKey: "mediaEnabled")
        self.callVoiceEnabled = defs.bool(forKey: "callVoiceEnabled")
        self.quietPhoneDuringCalls = defs.bool(forKey: "quietPhoneDuringCalls")
        self.selectedSerial = defs.string(forKey: "selectedSerial")

        let savedTone = defs.string(forKey: "selectedRingtone")
        let defaultTone = AppState.availableRingtones.first?.file ?? ""
        self.selectedRingtone = (savedTone != nil && AppState.availableRingtones.contains(where: { $0.file == savedTone }))
            ? savedTone! : defaultTone

        audio.onStreamChange = { [weak self] mode in
            Task { @MainActor in
                self?.activeStream = mode
                self?.onStatusBarUpdate?()
            }
        }
    }

    func start() {
        startPolling()
    }

    func shutdown() {
        pollTimer?.invalidate()
        tickTimer?.invalidate()
        stopRingtone()
        restorePhoneCallVolume()
        audio.stop()
    }

    func connectToDevice(_ dev: DiscoveredDevice) {
        if dev.isConnected {
            selectedSerial = dev.address
            if adbStatus.serial != dev.address {
                phoneFriendlyName = nil
                contacts = []
                recents = []
                lastSyncedSerial = nil
            }
            showToast("Switched to \(dev.label)")
            pollAdbOnce()
            return
        }
        connectAddress(dev.address, label: dev.label)
    }

    func connectAddress(_ rawAddress: String, label: String? = nil) {
        let trimmed = rawAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, connectingAddress == nil else { return }
        let target = trimmed.contains(":") ? trimmed : "\(trimmed):5555"
        connectingAddress = target
        DispatchQueue.global(qos: .userInitiated).async {
            let (ok, msg) = AdbAudioEngine.connect(address: target)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.connectingAddress = nil
                if ok {
                    self.selectedSerial = target
                    self.phoneFriendlyName = nil
                    self.contacts = []
                    self.recents = []
                    self.lastSyncedSerial = nil
                    self.showToast("Connected to \(label ?? target)")
                } else {
                    self.showToast(msg)
                }
                self.pollAdbOnce()
            }
        }
    }

    func disconnectDevice(_ dev: DiscoveredDevice) {
        if adbStatus.serial == dev.address {
            audio.stop()
            restorePhoneCallVolume()
        }
        if selectedSerial == dev.address { selectedSerial = nil }
        DispatchQueue.global(qos: .userInitiated).async {
            AdbAudioEngine.disconnect(address: dev.address)
            DispatchQueue.main.async { [weak self] in
                self?.showToast("Disconnected \(dev.address)")
                self?.pollAdbOnce()
            }
        }
    }

    func refreshDevices() {
        pollAdbOnce()
    }

    func switchToWifi() {
        guard !isSwitchingWifi else { return }
        isSwitchingWifi = true
        AdbAudioEngine.switchToWifi { [weak self] _, msg in
            Task { @MainActor in
                self?.isSwitchingWifi = false
                self?.showToast(msg)
                self?.pollAdbOnce()
            }
        }
    }

    func showToast(_ msg: String) {
        toastMessage = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
            if self?.toastMessage == msg { self?.toastMessage = nil }
        }
    }

    // MARK: Call Actions

    func answerCall() {
        if isSimulatingCall {
            isRinging = false
            isInCall = true
            callStartedAt = Date()
            stopRingtone()
            onCallBannerUpdate?()
            onStatusBarUpdate?()
            return
        }
        if let s = adbStatus.serial {
            DispatchQueue.global().async { AdbAudioEngine.answerCall(serial: s) }
        }
        stopRingtone()
        showToast("Answering call…")
    }

    func declineOrHangUp() {
        if isSimulatingCall {
            isSimulatingCall = false
            isRinging = false
            isInCall = false
            callStartedAt = nil
            stopRingtone()
            onCallBannerUpdate?()
            onStatusBarUpdate?()
            return
        }
        if let s = adbStatus.serial {
            DispatchQueue.global().async { AdbAudioEngine.endCall(serial: s) }
        }
        stopRingtone()
        restorePhoneCallVolume()
        showToast(isRinging ? "Declining call…" : "Ending call…")
    }

    func dial(_ raw: String, displayName: String? = nil) {
        let cleaned = raw.filter { "+0123456789*#".contains($0) }
        guard !cleaned.isEmpty else { return }
        if let dn = displayName, !dn.isEmpty {
            callerLabel = dn
            callerSubLabel = cleaned
        } else {
            let resolved = resolveContact(for: cleaned)
            callerLabel = resolved?.name ?? cleaned
            callerSubLabel = resolved != nil ? cleaned : nil
        }
        if let s = adbStatus.serial {
            DispatchQueue.global().async {
                let err = AdbAudioEngine.dial(serial: s, number: cleaned)
                if let msg = err {
                    DispatchQueue.main.async { [weak self] in self?.showToast(msg) }
                }
            }
        } else {
            showToast("Phone not connected")
            return
        }
        showToast("Calling \(callerLabel)…")
    }

    func resolveContact(for number: String) -> PhoneContact? {
        let digits = normalizePhoneDigits(number)
        guard digits.count >= 7 else { return nil }
        return contacts.first(where: { !$0.digits.isEmpty && $0.digits == digits })
    }

    func syncPhoneDirectory(force: Bool = false) {
        guard let serial = adbStatus.serial else { return }
        if !force && lastSyncedSerial == serial { return }
        guard !isSyncingContacts else { return }
        isSyncingContacts = true
        lastSyncedSerial = serial
        DispatchQueue.global(qos: .userInitiated).async {
            let devName = AdbAudioEngine.fetchDeviceName(serial: serial)
            let r = AdbAudioEngine.fetchRecents(serial: serial)
            let c = AdbAudioEngine.fetchContacts(serial: serial, fallbackRecents: r)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if let dn = devName { self.phoneFriendlyName = dn }
                self.contacts = c
                self.recents = r
                self.isSyncingContacts = false
                CachedDirectory.save(contacts: c, recents: r)
                log("Synced \(c.count) contacts and \(r.count) recent calls from \(self.displayPhoneName)")
                if let q = self.queuedCallQuery {
                    self.queuedCallQuery = nil
                    self.callByNameOrNumber(q)
                }
            }
        }
    }

    func previewIncomingCall() {
        isSimulatingCall = true
        callerLabel = "Demo Caller"
        callerSubLabel = "+1 (555) 019-2834"
        isRinging = true
        isInCall = false
        callStartedAt = nil
        startRingtone()
        onCallBannerUpdate?()
        onStatusBarUpdate?()
    }

    func dismissPopup() {
        if isSimulatingCall {
            isSimulatingCall = false
            isRinging = false
            isInCall = false
            callStartedAt = nil
            stopRingtone()
            onStatusBarUpdate?()
        }
    }

    // MARK: Siri / Shortcuts URL Handling (phoneheadset://)

    func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "phoneheadset" else { return }
        let host = (url.host ?? "").lowercased()
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = comps?.queryItems ?? []
        let param: (String) -> String? = { key in
            items.first(where: { $0.name.lowercased() == key })?.value
        }
        log("URL command: \(url.absoluteString)")

        switch host {
        case "call", "dial":
            let raw = param("q") ?? param("name") ?? param("number") ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let exact = (param("exact") == "1" || param("exact")?.lowercased() == "true")
            guard !query.isEmpty else {
                onOpenPanel?()
                return
            }
            callByNameOrNumber(query, exactName: exact)

        case "answer", "accept":
            answerCall()

        case "hangup", "decline", "end":
            declineOrHangUp()

        case "media":
            if let v = param("on")?.lowercased() {
                mediaEnabled = (v == "1" || v == "true" || v == "yes" || v == "on")
            } else {
                mediaEnabled.toggle()
            }
            showToast("Phone media on Mac: \(mediaEnabled ? "ON" : "OFF")")

        default:
            onOpenPanel?()
        }
    }

    func callByNameOrNumber(_ query: String, exactName: Bool = false) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // If it looks like a phone number (digits/+/spaces/dashes), dial directly
        let digitsOnly = trimmed.filter { $0.isNumber }
        let lettersOnly = trimmed.filter { $0.isLetter }
        if digitsOnly.count >= 3 && lettersOnly.isEmpty {
            dial(trimmed)
            return
        }

        // Exact contact name chosen from Siri's "Which one?" list -> dial directly (prefer most recently called number if duplicates)!
        if exactName {
            let exacts = contacts.filter { $0.name.lowercased() == trimmed.lowercased() }
            if let exact = exacts.first(where: { c in recents.contains(where: { normalizePhoneDigits($0.number) == c.digits }) }) ?? exacts.first {
                log("Siri/ExactMatch '\(trimmed)' => \(exact.name) (\(exact.number))")
                dial(exact.number, displayName: exact.name)
                return
            }
        }

        let cleaned = SmartContactMatcher.cleanQuery(trimmed)
        guard !cleaned.isEmpty else {
            onOpenPanel?()
            return
        }

        // If contacts haven't synced yet, queue and sync now
        if contacts.isEmpty && adbStatus.isConnected {
            queuedCallQuery = cleaned
            syncPhoneDirectory(force: true)
            showToast("Loading contacts to call \(cleaned)…")
            return
        }

        switch SmartContactMatcher.resolve(query: cleaned, contacts: contacts, recents: recents) {
        case .matched(let best, let score):
            log("Siri/SmartMatch '\(trimmed)' -> '\(cleaned)' => \(best.name) (\(best.number)) [score \(String(format: "%.2f", score))]")
            dial(best.number, displayName: best.name)

        case .ambiguous(let candidates):
            let names = candidates.prefix(3).map(\.name).joined(separator: ", ")
            log("Siri/SmartMatch '\(trimmed)' ambiguous: \(names)")
            pendingSearchQuery = cleaned
            showToast("Multiple matches for \"\(cleaned)\" — pick one")
            onOpenPanel?()

        case .noMatch:
            log("Siri/SmartMatch: no contact matched '\(trimmed)' (cleaned: '\(cleaned)')")
            pendingSearchQuery = cleaned
            showToast("No contact matched \"\(cleaned)\"")
            onOpenPanel?()
        }
    }

    // MARK: Phone Call Volume Management (prevents double audio on phone + Mac)

    private func lowerPhoneCallVolumeIfNeeded(serial: String) {
        guard quietPhoneDuringCalls, savedCallVolume == nil else { return }
        savedCallVolumeSerial = serial
        DispatchQueue.global(qos: .userInitiated).async {
            let current = AdbAudioEngine.getVoiceCallVolume(serial: serial) ?? 5
            AdbAudioEngine.setVoiceCallVolume(serial: serial, level: 1)
            DispatchQueue.main.async { [weak self] in
                self?.savedCallVolume = current
                log("Lowered phone earpiece volume (\(current) -> 1) so call plays on Mac only")
            }
        }
    }

    private func restorePhoneCallVolume() {
        guard let vol = savedCallVolume, let serial = savedCallVolumeSerial ?? adbStatus.serial else { return }
        savedCallVolume = nil
        savedCallVolumeSerial = nil
        DispatchQueue.global(qos: .utility).async {
            AdbAudioEngine.setVoiceCallVolume(serial: serial, level: vol)
            log("Restored phone earpiece volume to \(vol)")
        }
    }

    // MARK: Polling & State

    private func startPolling() {
        pollAdbOnce()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.9, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollAdbOnce() }
        }
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                if self.isInCall, let started = self.callStartedAt {
                    self.callElapsed = max(0, Int(Date().timeIntervalSince(started)))
                } else {
                    self.callElapsed = 0
                }
            }
        }
    }

    private func pollAdbOnce() {
        guard !pollInFlight else { return }
        pollInFlight = true
        let pref = selectedSerial
        DispatchQueue.global(qos: .utility).async {
            let (st, devices) = AdbAudioEngine.pollStatus(preferredSerial: pref)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.pollInFlight = false
                let changed = (st != self.adbStatus)
                if devices != self.discoveredDevices { self.discoveredDevices = devices }
                let serialChanged = (st.serial != self.adbStatus.serial)
                self.adbStatus = st
                if serialChanged {
                    self.phoneFriendlyName = nil
                    self.contacts = []
                    self.recents = []
                    self.lastSyncedSerial = nil
                }
                self.updateCallState()
                self.reconcileAudio()
                if st.isConnected && self.lastSyncedSerial != st.serial && !self.isSyncingContacts {
                    self.syncPhoneDirectory()
                }
                if changed { self.onStatusBarUpdate?() }
            }
        }
    }

    private func updateCallState() {
        if isSimulatingCall { return }

        let nowRinging = (adbStatus.callState == 1)
        let nowInCall = (adbStatus.callState == 2)

        if let n = adbStatus.incomingNumber, !n.isEmpty {
            if let match = resolveContact(for: n) {
                callerLabel = match.name
                callerSubLabel = n
            } else {
                callerLabel = n
                callerSubLabel = nil
            }
        } else if !nowRinging && !nowInCall {
            callerLabel = "Unknown Caller"
            callerSubLabel = nil
        }

        let wasRinging = isRinging
        let wasInCall = isInCall

        isRinging = nowRinging && !nowInCall
        isInCall = nowInCall

        if (wasInCall || wasRinging) && !isInCall && !isRinging {
            restorePhoneCallVolume()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.syncPhoneDirectory(force: true)
            }
        }

        if isInCall && !wasInCall {
            log("Call state: IN CALL (\(callerLabel))")
            callStartedAt = Date()
            callElapsed = 0
        } else if !isInCall {
            callStartedAt = nil
            callElapsed = 0
        }

        if isRinging && !wasRinging {
            log("Call state: INCOMING RINGING (\(callerLabel))")
            startRingtone()
        } else if !isRinging && wasRinging {
            stopRingtone()
        }

        if isRinging != wasRinging || isInCall != wasInCall {
            onCallBannerUpdate?()
            onStatusBarUpdate?()
        }
    }

    private func reconcileAudio() {
        guard let serial = adbStatus.serial else {
            audio.sync(desired: .none, serial: nil)
            return
        }
        let desired: ActiveStreamMode
        if (isInCall || isRinging) && callVoiceEnabled {
            desired = .callVoice
            lowerPhoneCallVolumeIfNeeded(serial: serial)
        } else if mediaEnabled {
            desired = .media
            restorePhoneCallVolume()
        } else {
            desired = .none
            restorePhoneCallVolume()
        }
        audio.sync(desired: desired, serial: serial)
    }

    // MARK: Ringtones

    func toggleRingtonePreview() {
        if isPreviewingRingtone {
            stopRingtone()
        } else {
            isPreviewingRingtone = true
            playRingtoneFile(loop: false)
        }
    }

    private func startRingtone() {
        isPreviewingRingtone = false
        playRingtoneFile(loop: true)
    }

    private func playRingtoneFile(loop: Bool) {
        ringtonePlayer?.stop()
        ringtonePlayer = nil
        let path = "\(AppState.ringtoneDir)/\(selectedRingtone)"
        let url = URL(fileURLWithPath: path)
        if !selectedRingtone.isEmpty,
           FileManager.default.fileExists(atPath: path),
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = loop ? -1 : 0
            player.volume = 0.85
            player.prepareToPlay()
            player.play()
            ringtonePlayer = player
            if !loop {
                let dur = max(1.0, player.duration)
                DispatchQueue.main.asyncAfter(deadline: .now() + dur) { [weak self] in
                    if self?.isPreviewingRingtone == true { self?.isPreviewingRingtone = false }
                }
            }
        } else {
            NSSound(named: "Ping")?.play()
        }
    }

    private func stopRingtone() {
        ringtonePlayer?.stop()
        ringtonePlayer = nil
        isPreviewingRingtone = false
    }
}

// MARK: - Smart Phonetic & Recents-Weighted Contact Matcher (On-Device, Zero-Dependency)

enum ContactMatchResult {
    case matched(PhoneContact, Double)
    case ambiguous([PhoneContact])
    case noMatch
}

enum SmartContactMatcher {
    private static let leadingFillers = [
        "hey siri", "please", "can you", "could you", "would you",
        "call", "dial", "ring", "phone", "connect", "to", "my"
    ]
    private static let trailingFillers = [
        "on android", "on phone", "for me", "please", "now"
    ]

    static func cleanQuery(_ raw: String) -> String {
        let allowed = raw.lowercased().map { ($0.isLetter || $0.isNumber || $0 == " ") ? $0 : " " }
        var s = String(allowed).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")

        var changed = true
        while changed {
            changed = false
            for f in leadingFillers {
                if s == f { return "" }
                if s.hasPrefix(f + " ") {
                    s = String(s.dropFirst(f.count + 1))
                    changed = true
                }
            }
            for f in trailingFillers {
                if s.hasSuffix(" " + f) {
                    s = String(s.dropLast(f.count + 1))
                    changed = true
                }
            }
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Normalizes English & South-Asian spellings to how they sound.
    static func phoneticKey(_ word: String) -> String {
        var s = word.lowercased().filter { $0.isLetter }
        if s.isEmpty { return "" }
        let pairs: [(String, String)] = [
            ("ph", "f"), ("gh", "g"), ("kh", "k"), ("dh", "d"), ("bh", "b"),
            ("th", "t"), ("ch", "c"), ("sh", "s"), ("zh", "s"), ("ck", "k"),
            ("aa", "a"), ("ah", "a"), ("ee", "i"), ("ea", "i"), ("ei", "i"),
            ("ie", "i"), ("oo", "u"), ("ou", "u"), ("au", "u"), ("ew", "u"),
            ("ai", "e"), ("ay", "e"), ("ow", "o")
        ]
        for (from, to) in pairs { s = s.replacingOccurrences(of: from, with: to) }
        s = s.replacingOccurrences(of: "q", with: "k")
            .replacingOccurrences(of: "c", with: "k")
            .replacingOccurrences(of: "w", with: "v")
            .replacingOccurrences(of: "z", with: "s")
            .replacingOccurrences(of: "y", with: "i")
            .replacingOccurrences(of: "x", with: "ks")

        // Drop non-initial silent 'h' and collapse consecutive duplicate characters
        var out = ""
        var prev: Character?
        for (idx, ch) in s.enumerated() {
            if idx > 0 && ch == "h" { continue }
            if ch == prev { continue }
            out.append(ch)
            prev = ch
        }
        return out
    }

    /// Consonant skeleton for stronger phonetic tolerance (e.g. "Saurabh" == "Sorab" -> "srb").
    static func consonantKey(_ word: String) -> String {
        let p = phoneticKey(word)
        guard p.count > 2 else { return p }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        var out = ""
        for (idx, ch) in p.enumerated() {
            if idx == 0 || !vowels.contains(ch) { out.append(ch) }
        }
        return out
    }

    static func resolve(query: String, contacts: [PhoneContact], recents: [RecentCall]) -> ContactMatchResult {
        let cleaned = cleanQuery(query)
        guard !cleaned.isEmpty, !contacts.isEmpty else { return .noMatch }

        // Build recency boost lookup by normalized phone digits
        var recencyBoost: [String: Double] = [:]
        for (idx, r) in recents.prefix(30).enumerated() {
            let d = normalizePhoneDigits(r.number)
            guard !d.isEmpty, recencyBoost[d] == nil else { continue }
            if idx < 3 { recencyBoost[d] = 0.08 }
            else if idx < 10 { recencyBoost[d] = 0.05 }
            else { recencyBoost[d] = 0.03 }
        }

        let qTokens = cleaned.split(separator: " ").map(String.init)
        var scored: [(contact: PhoneContact, score: Double)] = []

        for c in contacts {
            let s = scoreContact(c, fullQuery: cleaned, qTokens: qTokens, recentBoost: recencyBoost[c.digits] ?? 0)
            if s >= 0.62 {
                scored.append((c, s))
            }
        }
        scored.sort { $0.score > $1.score }

        guard let top = scored.first else { return .noMatch }
        if scored.count == 1 {
            return top.score >= 0.66 ? .matched(top.contact, top.score) : .noMatch
        }
        let second = scored[1]
        if top.score >= 0.72 && (top.score - second.score) >= 0.05 {
            return .matched(top.contact, top.score)
        }
        // Multiple close matches -> let user pick from top matches
        let close = scored.filter { top.score - $0.score < 0.05 }.map(\.contact)
        return close.count > 1 ? .ambiguous(close) : .matched(top.contact, top.score)
    }

    private static func scoreContact(_ c: PhoneContact, fullQuery: String, qTokens: [String], recentBoost: Double) -> Double {
        let nameLower = c.name.lowercased()
        // Exact full-name match must always beat partial/extra-word matches (e.g. "Dhruv Bro" > "Dhruv Bro 2")
        if nameLower == fullQuery { return 1.25 + recentBoost }

        let cTokens = nameLower
            .map { ($0.isLetter || $0.isNumber || $0 == " ") ? $0 : " " }
            .reduce(into: "") { $0.append($1) }
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard !cTokens.isEmpty else { return 0 }

        var total: Double = 0
        for qt in qTokens {
            let qPhon = phoneticKey(qt)
            let qCons = consonantKey(qt)
            var bestTokenScore: Double = 0

            for (idx, ct) in cTokens.enumerated() {
                var tokenScore: Double = 0
                if ct == qt { tokenScore = 1.0 }
                else {
                    if qt.count >= 2 && ct.hasPrefix(qt) { tokenScore = max(tokenScore, 0.92) }
                    if qt.count >= 3 && ct.contains(qt) { tokenScore = max(tokenScore, 0.82) }

                    let cPhon = phoneticKey(ct)
                    if !qPhon.isEmpty && qPhon == cPhon { tokenScore = max(tokenScore, 0.91) }
                    else if qPhon.count >= 2 && cPhon.hasPrefix(qPhon) { tokenScore = max(tokenScore, 0.84) }

                    let cCons = consonantKey(ct)
                    if qCons.count >= 3 && qCons == cCons { tokenScore = max(tokenScore, 0.86) }
                    else if qCons.count == 2 && qCons == cCons { tokenScore = max(tokenScore, 0.78) }

                    let simRaw = similarity(qt, ct)
                    let simPhon = similarity(qPhon, cPhon)
                    let simCons = (qCons.count >= 3 && cCons.count >= 3) ? similarity(qCons, cCons) : 0
                    tokenScore = max(tokenScore, simRaw * 0.95, simPhon * 0.92, simCons * 0.85)
                }
                // Slight preference for matching the contact's first name over middle/last words
                if idx == 0 && tokenScore >= 0.70 { tokenScore += 0.04 }
                bestTokenScore = max(bestTokenScore, tokenScore)
            }
            total += bestTokenScore
        }

        let avg = total / Double(qTokens.count)
        // Small preference for matching more of the contact's full name (e.g. "Maya Patel" > "Maya Patel Work Backup")
        let coverageBonus = 0.03 * (Double(min(qTokens.count, cTokens.count)) / Double(cTokens.count))
        return avg + coverageBonus + recentBoost
    }

    private static func similarity(_ a: String, _ b: String) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        let dist = levenshtein(a, b)
        return max(0, 1.0 - Double(dist) / Double(max(a.count, b.count)))
    }

    private static func levenshtein(_ a: String, _ b: String) -> Int {
        let s = Array(a), t = Array(b)
        if s.isEmpty { return t.count }
        if t.isEmpty { return s.count }
        var prev = Array(0...t.count)
        var curr = Array(repeating: 0, count: t.count + 1)
        for (i, sc) in s.enumerated() {
            curr[0] = i + 1
            for (j, tc) in t.enumerated() {
                let cost = (sc == tc) ? 0 : 1
                curr[j + 1] = min(prev[j + 1] + 1, curr[j] + 1, prev[j] + cost)
            }
            swap(&prev, &curr)
        }
        return prev[t.count]
    }
}
