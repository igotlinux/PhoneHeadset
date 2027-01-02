// Core.swift — Pure Bluetooth HFP/PBAP Engine, Mutual SSP Security, vCard 2.1/3.0 Parser, Smart Contact Matcher, AppState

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

// MARK: - Models & Local Cache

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
    let type: Int // 1=incoming, 2=outgoing, 3=missed
    let date: Date
}

struct PairingRequest: Equatable {
    let addr: String
    let passkey: String
    var deviceName: String?

    var formattedPasskey: String {
        if passkey.count == 6 {
            let idx = passkey.index(passkey.startIndex, offsetBy: 3)
            return "\(passkey[..<idx]) \(passkey[idx...])"
        }
        return passkey
    }
}

struct PanelLayout: Equatable {
    let panelWidth: CGFloat
    let panelHeight: CGFloat
    let hudCardWidth: CGFloat
    let hudCardHeight: CGFloat
    let isCompactMenuBar: Bool

    var hudWindowWidth: CGFloat { hudCardWidth + 7 }
    var hudWindowHeight: CGFloat { hudCardHeight + 7 }

    static func forScreen(_ screen: NSScreen?) -> PanelLayout {
        let target = screen ?? NSScreen.main
        let vf = target?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1512, height: 940)
        let fullW = target?.frame.width ?? 1512
        // 13" (1440/1470pt) & 14" (1512pt) MacBooks keep an icon-only status item so the notch
        // never hides our icon when macOS adds the orange Microphone indicator during a call.
        let compactMenu = fullW < 1650

        let rawPanelW: CGFloat
        let rawPanelH: CGFloat
        let rawHudW: CGFloat
        let rawHudH: CGFloat

        if vf.height < 860 || fullW <= 1470 {
            // 13" MacBook Air / Pro
            rawPanelW = 342
            rawPanelH = 448
            rawHudW = 334
            rawHudH = 74
        } else if vf.height < 1020 || fullW < 1680 {
            // 14"–15" MacBook
            rawPanelW = 360
            rawPanelH = 488
            rawHudW = 356
            rawHudH = 78
        } else {
            // 16" MacBook Pro & large external displays
            rawPanelW = 384
            rawPanelH = 540
            rawHudW = 376
            rawHudH = 82
        }

        return PanelLayout(
            panelWidth: min(rawPanelW, max(310, vf.width - 24)),
            panelHeight: min(rawPanelH, max(380, vf.height - 28)),
            hudCardWidth: min(rawHudW, max(300, vf.width - 32)),
            hudCardHeight: rawHudH,
            isCompactMenuBar: compactMenu
        )
    }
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

    static func clearAll() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/PhoneHeadset")
        for file in ["directory.json", "pb.vcf", "pb.vcf.tmp", "cch.vcf", "cch.vcf.tmp"] {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(file))
        }
    }
}

func normalizePhoneDigits(_ s: String) -> String {
    let d = s.filter { $0.isNumber }
    return d.count > 10 ? String(d.suffix(10)) : d
}

func sanitizeDialString(_ raw: String) -> String {
    raw.filter { "+0123456789*#".contains($0) }
}

// MARK: - Bluetooth PBAP vCard 2.1 / 3.0 Parser

enum VCardParser {
    private struct Card {
        var fn: String = ""
        var structuredName: String = ""
        var phones: [String] = []
        var callType: Int = 1 // 1=incoming, 2=outgoing, 3=missed
        var callDate: Date? = nil
    }

    static func parseContacts(at path: String) -> [PhoneContact] {
        guard !path.isEmpty, let raw = readText(path) else { return [] }
        let cards = parseCards(raw)
        var seen = Set<String>()
        var result: [PhoneContact] = []

        for card in cards {
            let bestName = !card.fn.isEmpty ? card.fn : card.structuredName
            for rawNum in card.phones {
                let number = rawNum.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !number.isEmpty else { continue }
                let displayName = bestName.isEmpty ? number : bestName
                let digits = normalizePhoneDigits(number)
                let key = "\(displayName.lowercased())|\(digits.isEmpty ? number : digits)"
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                result.append(PhoneContact(id: key, name: displayName, number: number, digits: digits))
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func parseRecents(at path: String) -> [RecentCall] {
        guard !path.isEmpty, let raw = readText(path) else { return [] }
        let cards = parseCards(raw)
        var result: [RecentCall] = []

        for (idx, card) in cards.enumerated() {
            guard let rawNum = card.phones.first?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawNum.isEmpty else { continue }
            let rawName = !card.fn.isEmpty ? card.fn : card.structuredName
            let name: String? = (rawName.isEmpty || rawName == rawNum) ? nil : rawName
            let dt = card.callDate ?? Date()
            result.append(RecentCall(
                id: "\(idx)-\(rawNum)-\(Int(dt.timeIntervalSince1970))",
                name: name,
                number: rawNum,
                type: card.callType,
                date: dt
            ))
        }
        return result.sorted { $0.date > $1.date }
    }

    private static func readText(_ path: String) -> String? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    private static func unfoldLines(_ raw: String) -> [String] {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")
        var out: [String] = []
        var pendingQP = false

        for line in rawLines {
            if pendingQP, !out.isEmpty {
                out[out.count - 1].append(line)
            } else if (line.hasPrefix(" ") || line.hasPrefix("\t")), !out.isEmpty {
                out[out.count - 1].append(String(line.dropFirst()))
            } else {
                out.append(line)
            }

            if let last = out.last {
                let upper = last.uppercased()
                if upper.contains("QUOTED-PRINTABLE") && last.hasSuffix("=") {
                    out[out.count - 1].removeLast()
                    pendingQP = true
                } else if pendingQP && last.hasSuffix("=") {
                    out[out.count - 1].removeLast()
                    pendingQP = true
                } else {
                    pendingQP = false
                }
            } else {
                pendingQP = false
            }
        }
        return out
    }

    private static func decodeQuotedPrintable(_ s: String) -> String {
        let bytes = Array(s.utf8)
        var decoded: [UInt8] = []
        decoded.reserveCapacity(bytes.count)
        var i = 0
        while i < bytes.count {
            if bytes[i] == 0x3D, i + 2 < bytes.count,
               let hi = hexVal(bytes[i + 1]), let lo = hexVal(bytes[i + 2]) {
                decoded.append((hi << 4) | lo)
                i += 3
            } else {
                decoded.append(bytes[i])
                i += 1
            }
        }
        return String(decoding: decoded, as: UTF8.self)
    }

    private static func hexVal(_ b: UInt8) -> UInt8? {
        switch b {
        case 0x30...0x39: return b - 0x30
        case 0x41...0x46: return b - 0x41 + 10
        case 0x61...0x66: return b - 0x61 + 10
        default: return nil
        }
    }

    private static func unescapeVCardValue(_ s: String) -> String {
        s.replacingOccurrences(of: "\\,", with: ",")
         .replacingOccurrences(of: "\\;", with: ";")
         .replacingOccurrences(of: "\\n", with: " ")
         .replacingOccurrences(of: "\\N", with: " ")
         .replacingOccurrences(of: "\\\\", with: "\\")
         .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseIrmcDate(_ s: String) -> Date? {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 15 else { return nil }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        if trimmed.hasSuffix("Z") {
            df.timeZone = TimeZone(secondsFromGMT: 0)
            df.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        } else {
            df.timeZone = TimeZone.current
            df.dateFormat = "yyyyMMdd'T'HHmmss"
        }
        return df.date(from: trimmed)
    }

    private static func parseCards(_ raw: String) -> [Card] {
        var cards: [Card] = []
        var current: Card? = nil

        for line in unfoldLines(raw) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let upper = trimmed.uppercased()
            if upper == "BEGIN:VCARD" {
                current = Card()
                continue
            }
            if upper == "END:VCARD" {
                if let c = current { cards.append(c) }
                current = nil
                continue
            }
            guard current != nil, let colonIdx = trimmed.firstIndex(of: ":") else { continue }
            let left = String(trimmed[..<colonIdx])
            let rawValue = String(trimmed[trimmed.index(after: colonIdx)...])
            let params = left.split(separator: ";").map { String($0).uppercased() }
            guard let propRaw = params.first else { continue }
            let prop = propRaw.split(separator: ".").last.map(String.init) ?? propRaw
            let isQP = params.contains(where: { $0.contains("QUOTED-PRINTABLE") })
            let value = isQP ? decodeQuotedPrintable(rawValue) : rawValue

            switch prop {
            case "FN":
                let clean = unescapeVCardValue(value)
                if !clean.isEmpty { current?.fn = clean }

            case "N":
                let parts = value.split(separator: ";", omittingEmptySubsequences: false).map {
                    unescapeVCardValue(String($0))
                }
                let family = parts.count > 0 ? parts[0] : ""
                let given  = parts.count > 1 ? parts[1] : ""
                let middle = parts.count > 2 ? parts[2] : ""
                let prefix = parts.count > 3 ? parts[3] : ""
                let suffix = parts.count > 4 ? parts[4] : ""
                let assembled = [prefix, given, middle, family, suffix]
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
                if !assembled.isEmpty { current?.structuredName = assembled }

            case "TEL":
                let clean = value
                    .replacingOccurrences(of: "tel:", with: "", options: .caseInsensitive)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { current?.phones.append(clean) }

            case "X-IRMC-CALL-DATETIME":
                let paramJoined = params.dropFirst().joined(separator: ";")
                if paramJoined.contains("DIALED") { current?.callType = 2 }
                else if paramJoined.contains("MISSED") { current?.callType = 3 }
                else { current?.callType = 1 }
                current?.callDate = parseIrmcDate(value)

            default:
                break
            }
        }
        return cards
    }
}

// MARK: - Away Timeout Option (Issue #1)

enum AwayTimeoutOption: Int, CaseIterable, Identifiable {
    case oneMinute = 60
    case threeMinutes = 180
    case fiveMinutes = 300
    case tenMinutes = 600
    case fifteenMinutes = 900
    case never = 0

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .oneMinute:      return "1 minute"
        case .threeMinutes:   return "3 minutes"
        case .fiveMinutes:    return "5 minutes"
        case .tenMinutes:     return "10 minutes"
        case .fifteenMinutes: return "15 minutes"
        case .never:          return "Never"
        }
    }
}

// MARK: - Pure Bluetooth Headset Engine (BTstack HFP + PBAP + Mutual SSP Security + CoreAudio AEC)

final class BluetoothHeadsetManager {
    static let savedBTPowerKey = "savedSystemBTPowerState"
    static let awayTimeoutKey = "btAwayTimeoutSeconds"
    static let reconnectBackoffSeconds: [TimeInterval] = [2, 5, 15]
    static let reconnectSteadyInterval: TimeInterval = 30
    static let connectWatchdogSeconds: TimeInterval = 22

    private var proc: Process?
    private var stdinPipe: Pipe?
    private var savedBTPower: Int32?
    private var isStopping = false
    private var startGen: UInt64 = 0

    private var reconnectTimer: Timer?
    private var connectWatchdogTimer: Timer?
    private var awayTimer: Timer?
    private var awaySince: Date?
    private var reconnectAttempt: Int = 0
    private var connectInFlight: Bool = false

    var awayTimeoutSeconds: TimeInterval = 300 {
        didSet {
            DispatchQueue.main.async { [weak self] in
                self?.rescheduleAwayTimer()
            }
        }
    }

    private(set) var isRunning = false
    private(set) var isConnected = false
    private(set) var isDiscoverable = false
    private(set) var isAwayPaused = false
    private(set) var isRinging = false
    private(set) var isInCall = false
    private(set) var isDialing = false
    private(set) var isScoOpen = false
    private(set) var isSyncingPBAP = false
    private(set) var scoCodec: String = ""
    private(set) var callerNumber: String?
    private(set) var callerAlpha: String?
    private(set) var remoteAddr: String?
    private(set) var remoteName: String?
    private(set) var pendingPairRequest: PairingRequest?
    private(set) var statusText: String = "Off"

    var onChange: (() -> Void)?
    var onPBAPDone: ((String, String) -> Void)?
    var onPBAPError: ((String) -> Void)?
    var onPairRequest: ((PairingRequest) -> Void)?
    var onSecurityBlocked: ((String) -> Void)?

    private static var btHandle: UnsafeMutableRawPointer? = {
        dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_LAZY)
    }()

    static func getSystemBTPower() -> Int32? {
        guard let h = btHandle, let sym = dlsym(h, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        typealias Fn = @convention(c) () -> Int32
        return unsafeBitCast(sym, to: Fn.self)()
    }

    private static func setSystemBTPower(_ state: Int32) {
        guard let h = btHandle, let sym = dlsym(h, "IOBluetoothPreferenceSetControllerPowerState") else { return }
        typealias Fn = @convention(c) (Int32) -> Void
        unsafeBitCast(sym, to: Fn.self)(state)
    }

    /// Triggers macOS Bluetooth TCC permission upfront (read-only; does not toggle BT power).
    static func requestBluetoothPermissionUpfront() {
        _ = getSystemBTPower()
    }

    /// If the previous session crashed or was force-quit while macOS Bluetooth was paused,
    /// restore the persisted pre-headset Bluetooth power state first and clear the saved flag.
    @discardableResult
    static func restoreSystemBTIfNeededOnLaunch() -> Bool {
        let defs = UserDefaults.standard
        guard let saved = defs.object(forKey: savedBTPowerKey) as? Int else { return false }
        log("BT recovery: previous session left saved Bluetooth state (\(saved)) — restoring macOS Bluetooth")
        if saved != 0 {
            setSystemBTPower(Int32(saved))
        }
        defs.removeObject(forKey: savedBTPowerKey)
        defs.synchronize()
        return saved != 0
    }

    static var helperPath: String? {
        if let dir = Bundle.main.executableURL?.deletingLastPathComponent() {
            let bundled = dir.appendingPathComponent("phoneheadset-bt").path
            if FileManager.default.isExecutableFile(atPath: bundled) { return bundled }
        }
        return nil
    }

    private var savedPairedAddr: String? {
        if let a = remoteAddr, !a.isEmpty { return a }
        if let stored = UserDefaults.standard.string(forKey: "lastBTPhoneAddr"), !stored.isEmpty {
            return stored
        }
        return nil
    }

    private var canAutoReconnect: Bool {
        isRunning && !isStopping && !isConnected && !isDiscoverable && pendingPairRequest == nil && savedPairedAddr != nil
    }

    func start() {
        guard !isRunning else { return }
        guard let helper = BluetoothHeadsetManager.helperPath else {
            statusText = "Bluetooth helper missing in app bundle"
            log("BT: phoneheadset-bt not found in app bundle")
            notify()
            return
        }
        cancelReconnectAndAwayTimers()
        startGen &+= 1
        let gen = startGen
        isAwayPaused = false
        isStopping = false
        isRunning = true
        statusText = "Switching off macOS Bluetooth…"
        notify()

        let defs = UserDefaults.standard
        let prevPower: Int32
        if let persisted = defs.object(forKey: Self.savedBTPowerKey) as? Int {
            prevPower = Int32(persisted)
        } else {
            prevPower = BluetoothHeadsetManager.getSystemBTPower() ?? 1
            defs.set(Int(prevPower), forKey: Self.savedBTPowerKey)
            defs.synchronize()
        }
        savedBTPower = prevPower

        let currentPower = BluetoothHeadsetManager.getSystemBTPower() ?? prevPower
        if currentPower != 0 {
            log("BT: pausing macOS system Bluetooth (saved power=\(prevPower), restores on off/quit/crash)")
            BluetoothHeadsetManager.setSystemBTPower(0)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + (currentPower != 0 ? 1.3 : 0.1)) { [weak self] in
            guard let self = self, self.startGen == gen, self.isRunning, !self.isStopping else { return }
            self.launchHelper(path: helper)
        }
    }

    private func launchHelper(path: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = errPipe

        var outBuf = Data()
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard !d.isEmpty else { return }
            outBuf.append(d)
            while let nl = outBuf.firstIndex(of: 0x0A) {
                let lineData = outBuf.subdata(in: 0..<nl)
                outBuf.removeSubrange(0...nl)
                if let line = String(data: lineData, encoding: .utf8), !line.isEmpty {
                    DispatchQueue.main.async { self?.handleEventLine(line) }
                }
            }
        }
        errPipe.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { return }
            for line in s.split(separator: "\n") { log("bt-helper: \(line)") }
        }
        p.terminationHandler = { [weak self] pr in
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            DispatchQueue.main.async {
                guard let self = self, self.proc === pr else { return }
                log("BT: helper exited (\(pr.terminationStatus))")
                self.cancelReconnectAndAwayTimers()
                self.proc = nil
                self.stdinPipe = nil
                let wasStopping = self.isStopping
                self.resetState(status: wasStopping ? (self.isAwayPaused ? "Phone is away. Bluetooth is back on." : "Off") : "Stopped — toggle on to retry")
                self.restoreSystemBT()
                self.notify()
            }
        }

        do {
            try p.run()
            proc = p
            stdinPipe = inPipe
            statusText = "Starting Bluetooth controller…"
            log("BT: launched phoneheadset-bt")
            notify()
        } catch {
            log("BT: launch failed: \(error)")
            cancelReconnectAndAwayTimers()
            resetState(status: "Launch failed")
            restoreSystemBT()
            notify()
        }
    }

    func stop() {
        startGen &+= 1
        cancelReconnectAndAwayTimers()
        guard isRunning || proc != nil || savedBTPower != nil else {
            if isAwayPaused {
                isAwayPaused = false
                statusText = "Off"
                notify()
            }
            return
        }
        isStopping = true
        isAwayPaused = false
        terminateHelperAndRestore(status: "Off")
    }

    private func stopForPhoneAway() {
        cancelReconnectAndAwayTimers()
        guard isRunning || proc != nil || savedBTPower != nil else { return }
        isStopping = true
        isAwayPaused = true
        terminateHelperAndRestore(status: "Phone is away. Bluetooth is back on.")
    }

    private func terminateHelperAndRestore(status: String) {
        send("QUIT")
        if let p = proc, p.isRunning {
            p.terminate()
            p.waitUntilExit()
        }
        proc = nil
        stdinPipe = nil
        resetState(status: status)
        restoreSystemBT()
        notify()
    }

    private func restoreSystemBT() {
        let defs = UserDefaults.standard
        let prev: Int32? = savedBTPower ?? (defs.object(forKey: Self.savedBTPowerKey) as? Int).map { Int32($0) }
        savedBTPower = nil
        if let p = prev {
            if p != 0 {
                log("BT: restoring macOS system Bluetooth")
                BluetoothHeadsetManager.setSystemBTPower(p)
            }
            defs.removeObject(forKey: Self.savedBTPowerKey)
            defs.synchronize()
        }
    }

    private func resetState(status: String) {
        isRunning = false
        isConnected = false
        isDiscoverable = false
        isRinging = false
        isInCall = false
        isDialing = false
        isScoOpen = false
        isSyncingPBAP = false
        scoCodec = ""
        callerNumber = nil
        callerAlpha = nil
        pendingPairRequest = nil
        statusText = status
    }

    // MARK: - Reconnect Backoff (2s, 5s, 15s, then 30s) & Away Timeout

    private func cancelReconnectAndAwayTimers() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
        connectWatchdogTimer?.invalidate()
        connectWatchdogTimer = nil
        awayTimer?.invalidate()
        awayTimer = nil
        awaySince = nil
        reconnectAttempt = 0
        connectInFlight = false
    }

    private func startAwayWindowIfNeeded() {
        guard canAutoReconnect else { return }
        if awaySince == nil {
            awaySince = Date()
        }
        rescheduleAwayTimer()
    }

    private func rescheduleAwayTimer() {
        awayTimer?.invalidate()
        awayTimer = nil
        guard canAutoReconnect, let started = awaySince, awayTimeoutSeconds > 0 else { return }
        let remaining = max(0.5, awayTimeoutSeconds - Date().timeIntervalSince(started))
        awayTimer = Timer.scheduledTimer(withTimeInterval: remaining, repeats: false) { [weak self] _ in
            self?.handleAwayTimeout()
        }
    }

    private func handleAwayTimeout() {
        awayTimer?.invalidate()
        awayTimer = nil
        guard canAutoReconnect else { return }
        log("BT: phone away for \(Int(awayTimeoutSeconds))s — stopping helper and restoring macOS Bluetooth")
        stopForPhoneAway()
    }

    static func nextBackoffDelay(forAttempt attempt: Int) -> TimeInterval {
        if attempt < reconnectBackoffSeconds.count {
            return reconnectBackoffSeconds[attempt]
        }
        return reconnectSteadyInterval
    }

    private func scheduleNextReconnect() {
        guard canAutoReconnect else {
            cancelReconnectAndAwayTimers()
            return
        }
        startAwayWindowIfNeeded()
        reconnectTimer?.invalidate()
        connectWatchdogTimer?.invalidate()
        connectWatchdogTimer = nil

        let delay = Self.nextBackoffDelay(forAttempt: reconnectAttempt)
        let attemptNum = reconnectAttempt + 1
        reconnectAttempt += 1
        statusText = "Waiting for paired phone (retry in \(Int(delay))s)…"
        log("BT: phone unreachable — scheduling reconnect #\(attemptNum) in \(Int(delay))s")

        reconnectTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            self?.performReconnectAttempt()
        }
    }

    private func performReconnectAttempt() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
        guard canAutoReconnect, let addr = savedPairedAddr else {
            cancelReconnectAndAwayTimers()
            return
        }
        connectInFlight = true
        statusText = "Reconnecting to paired phone…"
        log("BT: reconnect attempt #\(reconnectAttempt) -> CONNECT \(addr)")
        send("CONNECT \(addr)")
        startConnectWatchdog()
        notify()
    }

    private func startConnectWatchdog() {
        connectWatchdogTimer?.invalidate()
        connectWatchdogTimer = Timer.scheduledTimer(withTimeInterval: Self.connectWatchdogSeconds, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.connectWatchdogTimer = nil
            guard self.connectInFlight, self.canAutoReconnect else { return }
            self.connectInFlight = false
            log("BT: connect attempt timed out — backing off")
            self.scheduleNextReconnect()
            self.notify()
        }
    }

    func send(_ cmd: String) {
        guard let h = stdinPipe?.fileHandleForWriting,
              let data = (cmd + "\n").data(using: .utf8) else { return }
        try? h.write(contentsOf: data)
    }

    func startPairing() {
        cancelReconnectAndAwayTimers()
        isAwayPaused = false
        send("PAIR")
    }
    func acceptPairing(addr: String) {
        pendingPairRequest = nil
        send("PAIR_ACCEPT \(addr)")
        notify()
    }
    func rejectPairing(addr: String) {
        pendingPairRequest = nil
        send("PAIR_REJECT \(addr)")
        notify()
    }
    func syncPhonebook() { send("SYNC_PBAP") }
    func answer() { send("ANSWER") }
    func hangUp() { send("HANGUP") }
    func dial(_ number: String) { send("DIAL \(number)") }
    func sendDTMF(_ ch: String) { send("DTMF \(ch)") }

    func forgetPairedPhone() {
        cancelReconnectAndAwayTimers()
        isAwayPaused = false
        if let addr = remoteAddr ?? UserDefaults.standard.string(forKey: "lastBTPhoneAddr"), !addr.isEmpty {
            send("FORGET \(addr)")
        } else {
            send("PAIR")
        }
        remoteAddr = nil
        remoteName = nil
        pendingPairRequest = nil
        UserDefaults.standard.removeObject(forKey: "lastBTPhoneAddr")
        UserDefaults.standard.removeObject(forKey: "lastBTPhoneName")
        statusText = "Pairing mode (90s) — pair \"PhoneHeadset\" on phone"
        notify()
    }

    private func handleEventLine(_ line: String) {
        guard let data = line.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let ev = obj["event"] else { return }

        switch ev {
        case "ready":
            let addr = obj["addr"] ?? ""
            log("BT: controller ready [\(addr)]")
            if let last = savedPairedAddr {
                log("BT: locked to paired phone \(last) — reconnecting (non-discoverable)")
                isDiscoverable = false
                connectInFlight = true
                reconnectAttempt = 0
                startAwayWindowIfNeeded()
                statusText = "Reconnecting to paired phone…"
                send("CONNECT \(last)")
                startConnectWatchdog()
            } else {
                cancelReconnectAndAwayTimers()
                log("BT: no paired phone yet — opening 90s pairing window")
                send("PAIR")
            }
        case "discoverable":
            cancelReconnectAndAwayTimers()
            isDiscoverable = true
            if !isConnected {
                statusText = "Pairing mode (90s) — select \"PhoneHeadset\" on phone"
            }
        case "pair_window_closed":
            isDiscoverable = false
            pendingPairRequest = nil
            if !isConnected {
                statusText = "Locked (hidden) — click Pair New to add a phone"
            }
        case "pair_request":
            cancelReconnectAndAwayTimers()
            let addr = obj["addr"] ?? ""
            let passkey = obj["passkey"] ?? ""
            if !addr.isEmpty && !passkey.isEmpty {
                let req = PairingRequest(addr: addr, passkey: passkey, deviceName: nil)
                pendingPairRequest = req
                statusText = "Confirm pairing code \(req.formattedPasskey)"
                log("BT: mutual pairing confirmation required for \(addr) [code \(passkey)]")
                onPairRequest?(req)
            }
        case "pair_cancelled":
            pendingPairRequest = nil
            if !isConnected {
                statusText = isDiscoverable ? "Pairing mode — waiting for phone" : "Waiting for paired phone"
            }
        case "security_blocked":
            let addr = obj["addr"] ?? "unknown"
            log("BT SECURITY: blocked unauthorized request from \(addr)")
            onSecurityBlocked?(addr)
        case "connected":
            cancelReconnectAndAwayTimers()
            isAwayPaused = false
            isConnected = true
            isDiscoverable = false
            pendingPairRequest = nil
            remoteAddr = obj["addr"]
            if let a = remoteAddr, !a.isEmpty {
                UserDefaults.standard.set(a, forKey: "lastBTPhoneAddr")
            }
            statusText = "Connected · Mac mic & speaker ready"
            log("BT: phone connected [\(remoteAddr ?? "?")]")
        case "remote_name":
            if let n = obj["name"], !n.isEmpty {
                if var req = pendingPairRequest {
                    req.deviceName = n
                    pendingPairRequest = req
                } else {
                    remoteName = n
                    UserDefaults.standard.set(n, forKey: "lastBTPhoneName")
                }
            }
        case "connect_failed":
            let st = obj["status"] ?? "?"
            connectInFlight = false
            connectWatchdogTimer?.invalidate()
            connectWatchdogTimer = nil
            log("BT: connect attempt failed (status=\(st))")
            if canAutoReconnect {
                scheduleNextReconnect()
            } else if !isConnected {
                statusText = isDiscoverable ? "Pairing mode — waiting for phone" : "Waiting for paired phone"
            }
        case "disconnected":
            connectInFlight = false
            connectWatchdogTimer?.invalidate()
            connectWatchdogTimer = nil
            isConnected = false
            isRinging = false
            isInCall = false
            isDialing = false
            isScoOpen = false
            isSyncingPBAP = false
            callerNumber = nil
            callerAlpha = nil
            log("BT: phone disconnected")
            if canAutoReconnect {
                scheduleNextReconnect()
            } else {
                cancelReconnectAndAwayTimers()
                statusText = isDiscoverable ? "Pairing mode — waiting for phone" : "Waiting for paired phone"
            }
        case "ring":
            let ringing = (obj["ringing"] != "false")
            isRinging = ringing
            if !ringing && !isInCall { callerNumber = nil; callerAlpha = nil }
        case "caller_id":
            if let n = obj["number"], !n.isEmpty { callerNumber = n }
            if let a = obj["alpha"], !a.isEmpty { callerAlpha = a }
        case "call_active":
            let active = (obj["active"] == "true")
            isInCall = active
            isDialing = false
            if active {
                isRinging = false
            } else {
                isRinging = false
                callerNumber = nil
                callerAlpha = nil
            }
        case "call_indicator":
            let name = obj["name"] ?? ""
            let val = Int(obj["value"] ?? "0") ?? 0
            if name == "call" {
                isInCall = (val > 0)
                if val > 0 { isRinging = false; isDialing = false }
                else if !isRinging && !isDialing { callerNumber = nil; callerAlpha = nil }
            } else if name == "callsetup" {
                if val == 1 {
                    isRinging = true
                    isDialing = false
                } else if val == 2 || val == 3 {
                    isRinging = false
                    isDialing = true
                } else {
                    isRinging = false
                    isDialing = false
                }
            }
        case "sco_open":
            isScoOpen = true
            scoCodec = obj["codec"] ?? "SCO"
            statusText = "In Call · \(scoCodec)"
            log("BT: SCO audio open (\(scoCodec))")
        case "sco_closed":
            isScoOpen = false
            scoCodec = ""
            if isConnected { statusText = "Connected · Mac mic & speaker ready" }
        case "pbap_start":
            isSyncingPBAP = true
            log("BT: syncing contacts & recents over PBAP…")
        case "pbap_done":
            isSyncingPBAP = false
            let cPath = obj["contacts_path"] ?? ""
            let rPath = obj["recents_path"] ?? ""
            onPBAPDone?(cPath, rPath)
        case "pbap_error":
            isSyncingPBAP = false
            let msg = obj["message"] ?? "Bluetooth contact sync failed"
            log("BT PBAP: \(msg)")
            onPBAPError?(msg)
        case "error":
            let msg = obj["message"] ?? "Bluetooth error"
            log("BT error: \(msg)")
        default:
            break
        }
        notify()
    }

    private func notify() {
        DispatchQueue.main.async { self.onChange?() }
    }
}

// MARK: - Unified Reactive App State (Pure Bluetooth)

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let bt = BluetoothHeadsetManager()
    let updater = UpdateChecker()

    // In-app GitHub Releases update checker
    @Published var autoCheckUpdates: Bool {
        didSet { updater.autoCheckEnabled = autoCheckUpdates }
    }
    @Published var updateStatus: UpdateCheckStatus = .idle
    @Published var lastUpdateCheck: Date?

    var availableUpdate: UpdateRelease? {
        if case .available(let release) = updateStatus { return release }
        return nil
    }

    var currentAppVersion: String { updater.currentVersion }
    var isHomebrewInstall: Bool { updater.isHomebrewInstall }

    // Bluetooth Headset Mode
    private var suppressBTToggleSideEffect = false
    @Published var btEnabled: Bool = false {
        didSet {
            guard btEnabled != oldValue, !suppressBTToggleSideEffect else { return }
            if btEnabled { bt.start() } else { bt.stop() }
        }
    }
    @Published var btStatus: String = "Off"
    @Published var btConnected: Bool = false
    @Published var btDiscoverable: Bool = false
    @Published var btAwayPaused: Bool = false
    @Published var btScoActive: Bool = false
    @Published var btScoCodec: String = ""
    @Published var pairedPhoneName: String?
    @Published var pairedPhoneAddr: String?
    @Published var pendingPairRequest: PairingRequest?
    @Published var awayTimeout: AwayTimeoutOption {
        didSet {
            UserDefaults.standard.set(awayTimeout.rawValue, forKey: BluetoothHeadsetManager.awayTimeoutKey)
            bt.awayTimeoutSeconds = TimeInterval(awayTimeout.rawValue)
        }
    }

    // Live call state + overlay/panel routing
    @Published var isRinging = false
    @Published var isInCall = false
    @Published var callOverlayDismissed = false
    @Published var callerLabel: String = "Unknown Caller"
    @Published var callerSubLabel: String? = nil
    @Published var callStartedAt: Date?
    @Published var callElapsed: Int = 0

    // Bluetooth-synced Contacts & Recents
    @Published var contacts: [PhoneContact] = []
    @Published var recents: [RecentCall] = []
    @Published var isSyncingContacts = false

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

    @Published var toastMessage: String?
    @Published var pendingSearchQuery: String?
    @Published var siriShortcutInstalled: Bool = false
    @Published var isSettingUpSiri: Bool = false
    @Published var layout: PanelLayout = PanelLayout.forScreen(NSScreen.main)

    func updateLayout(for screen: NSScreen?) {
        let next = PanelLayout.forScreen(screen)
        if next != layout {
            layout = next
        }
    }

    private var tickTimer: Timer?
    private var ringtonePlayer: AVAudioPlayer?
    private var isSimulatingCall = false
    private var queuedCallQuery: String?

    var onCallBannerUpdate: (() -> Void)?
    var onStatusBarUpdate: (() -> Void)?
    var onOpenPanel: (() -> Void)?

    var displayPhoneName: String {
        if let n = pairedPhoneName, !n.isEmpty { return n }
        return "Phone Headset"
    }

    var connectionSummary: String {
        if pendingPairRequest != nil { return "Confirm pairing request…" }
        if btScoActive { return "In Call · \(btScoCodec.isEmpty ? "Mac Mic + Speaker" : btScoCodec)" }
        if btConnected { return "Connected over Bluetooth" }
        if btAwayPaused { return "Phone is away. Bluetooth is back on." }
        return btEnabled ? btStatus : "Bluetooth Off"
    }

    var shouldShowInPanelCallCard: Bool {
        (isRinging || isInCall) && callOverlayDismissed
    }

    var shouldShowFloatingCallHUD: Bool {
        (isRinging || isInCall) && !callOverlayDismissed
    }

    private init() {
        let defs = UserDefaults.standard
        self.autoCheckUpdates = updater.autoCheckEnabled
        self.lastUpdateCheck = updater.lastCheckedAt
        self.pairedPhoneName = defs.string(forKey: "lastBTPhoneName")
        self.pairedPhoneAddr = defs.string(forKey: "lastBTPhoneAddr")

        let initialTimeout: AwayTimeoutOption
        if defs.object(forKey: BluetoothHeadsetManager.awayTimeoutKey) != nil,
           let savedTimeout = AwayTimeoutOption(rawValue: defs.integer(forKey: BluetoothHeadsetManager.awayTimeoutKey)) {
            initialTimeout = savedTimeout
        } else {
            initialTimeout = .fiveMinutes
        }
        self.awayTimeout = initialTimeout
        bt.awayTimeoutSeconds = TimeInterval(initialTimeout.rawValue)

        let savedTone = defs.string(forKey: "selectedRingtone")
        let defaultTone = AppState.availableRingtones.first?.file ?? ""
        self.selectedRingtone = (savedTone != nil && AppState.availableRingtones.contains(where: { $0.file == savedTone }))
            ? savedTone! : defaultTone

        if let cache = CachedDirectory.load() {
            self.contacts = cache.contacts
            self.recents = cache.recents
        }

        bt.onChange = { [weak self] in
            Task { @MainActor in self?.syncFromBT() }
        }
        bt.onPBAPDone = { [weak self] cPath, rPath in
            Task { @MainActor in self?.importPBAPFiles(contactsPath: cPath, recentsPath: rPath) }
        }
        bt.onPBAPError = { [weak self] msg in
            Task { @MainActor in
                self?.isSyncingContacts = false
                self?.showToast(msg)
            }
        }
        bt.onPairRequest = { [weak self] req in
            Task { @MainActor in
                self?.pendingPairRequest = req
                self?.onOpenPanel?()
            }
        }
        bt.onSecurityBlocked = { [weak self] addr in
            Task { @MainActor in
                self?.showToast("Blocked unauthorized Bluetooth device (\(addr))")
            }
        }
        updater.onStateChange = { [weak self] status, checkedAt in
            Task { @MainActor in
                guard let self = self else { return }
                self.updateStatus = status
                self.lastUpdateCheck = checkedAt
            }
        }
    }

    func start() {
        // Restore macOS Bluetooth first if the previous session crashed or was force-quit
        if BluetoothHeadsetManager.restoreSystemBTIfNeededOnLaunch() {
            showToast("Restored macOS Bluetooth from previous session")
        }
        requestPermissionsOnLaunch()
        checkSiriShortcutStatus()
        updater.start()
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

    /// Ask for Microphone and Bluetooth permissions upfront when opening the app.
    private func requestPermissionsOnLaunch() {
        BluetoothHeadsetManager.requestBluetoothPermissionUpfront()
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if micStatus == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                log("Permissions: microphone granted = \(granted)")
            }
        } else {
            log("Permissions: microphone status = \(micStatus == .authorized ? "authorized" : "denied/restricted")")
        }
    }

    func shutdown() {
        tickTimer?.invalidate()
        updater.stop()
        stopRingtone()
        bt.stop()
    }

    func checkForUpdatesManually() {
        updater.checkNow(manual: true)
    }

    func skipAvailableUpdate() {
        guard let rel = availableUpdate else { return }
        updater.skipRelease(rel)
    }

    func openAvailableUpdateRelease() {
        let url = availableUpdate?.releaseURL ?? UpdateChecker.fallbackReleasesPage
        NSWorkspace.shared.open(url)
    }

    func copyBrewUpgradeCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(UpdateChecker.brewUpgradeCommand, forType: .string)
        showToast("Copied: \(UpdateChecker.brewUpgradeCommand)")
    }

    private func syncFromBT() {
        btStatus = bt.statusText
        btConnected = bt.isConnected
        btDiscoverable = bt.isDiscoverable
        btAwayPaused = bt.isAwayPaused
        btScoActive = bt.isScoOpen
        btScoCodec = bt.scoCodec
        isSyncingContacts = bt.isSyncingPBAP
        pendingPairRequest = bt.pendingPairRequest
        if let n = bt.remoteName, !n.isEmpty { pairedPhoneName = n }
        if let a = bt.remoteAddr, !a.isEmpty { pairedPhoneAddr = a }
        if !bt.isRunning && btEnabled {
            suppressBTToggleSideEffect = true
            btEnabled = false
            suppressBTToggleSideEffect = false
        }
        updateCallState()
        onStatusBarUpdate?()
    }

    func reconnectAfterAway() {
        btEnabled = true
    }

    func acceptPendingPairing() {
        guard let req = pendingPairRequest else { return }
        pendingPairRequest = nil
        bt.acceptPairing(addr: req.addr)
        showToast("Pairing accepted for \(req.deviceName ?? req.addr)")
    }

    func rejectPendingPairing() {
        guard let req = pendingPairRequest else { return }
        pendingPairRequest = nil
        bt.rejectPairing(addr: req.addr)
        showToast("Rejected pairing request from \(req.deviceName ?? req.addr)")
    }

    func syncPhoneDirectory() {
        guard btConnected else {
            showToast("Turn on Bluetooth and connect your phone first")
            return
        }
        isSyncingContacts = true
        bt.syncPhonebook()
    }

    func forgetPairedPhone() {
        bt.forgetPairedPhone()
        pairedPhoneName = nil
        pairedPhoneAddr = nil
        pendingPairRequest = nil
        showToast("Forgot paired phone — pair \"PhoneHeadset\" on your phone")
    }

    func clearSavedContacts() {
        contacts = []
        recents = []
        CachedDirectory.clearAll()
        log("Cleared saved contacts, recent calls, and PBAP cache from Mac")
        showToast("Cleared saved contacts & recents from Mac")
    }

    private func importPBAPFiles(contactsPath: String, recentsPath: String) {
        isSyncingContacts = true
        let existingContacts = contacts
        let existingRecents = recents
        DispatchQueue.global(qos: .userInitiated).async {
            let parsedContacts = contactsPath.isEmpty ? existingContacts : VCardParser.parseContacts(at: contactsPath)
            let parsedRecents = recentsPath.isEmpty ? existingRecents : VCardParser.parseRecents(at: recentsPath)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if !contactsPath.isEmpty { self.contacts = parsedContacts }
                if !recentsPath.isEmpty { self.recents = parsedRecents }
                self.isSyncingContacts = false
                CachedDirectory.save(contacts: self.contacts, recents: self.recents)
                log("Bluetooth PBAP synced \(self.contacts.count) contacts and \(self.recents.count) recent calls")
                if let q = self.queuedCallQuery {
                    self.queuedCallQuery = nil
                    self.callByNameOrNumber(q)
                }
            }
        }
    }

    func showToast(_ msg: String) {
        toastMessage = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
            if self?.toastMessage == msg { self?.toastMessage = nil }
        }
    }

    // MARK: Siri Shortcut Setup & Detection

    func checkSiriShortcutStatus() {
        DispatchQueue.global(qos: .utility).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            p.arguments = ["list"]
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = FileHandle.nullDevice
            var found = false
            do {
                try p.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                if let out = String(data: data, encoding: .utf8) {
                    found = out.split(separator: "\n").contains {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("Call on Phone") == .orderedSame
                    }
                }
            } catch {}
            DispatchQueue.main.async { [weak self] in
                self?.siriShortcutInstalled = found
            }
        }
    }

    func setupSiriShortcut() {
        guard !isSettingUpSiri else { return }
        isSettingUpSiri = true
        let downloads = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        let dest = downloads.appendingPathComponent("Call on Phone.shortcut")
        let bundled = Bundle.main.url(forResource: "Call-on-Phone", withExtension: "shortcut")

        DispatchQueue.global(qos: .userInitiated).async {
            var ready = false
            let fm = FileManager.default
            try? fm.createDirectory(at: downloads, withIntermediateDirectories: true)

            if let src = bundled, fm.fileExists(atPath: src.path) {
                try? fm.removeItem(at: dest)
                if (try? fm.copyItem(at: src, to: dest)) != nil {
                    try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: dest.path)
                    ready = true
                }
            } else if let remote = URL(string: "https://igotlinux.github.io/PhoneHeadset/Call-on-Phone.shortcut"),
                      let data = try? Data(contentsOf: remote), !data.isEmpty {
                try? data.write(to: dest)
                try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: dest.path)
                ready = true
            }

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.isSettingUpSiri = false
                if ready {
                    log("Siri: opening \(dest.path) in Apple Shortcuts")
                    NSWorkspace.shared.open(dest)
                    self.showToast("Click 'Add Shortcut' in Shortcuts, then allow scripts once")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in self?.checkSiriShortcutStatus() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) { [weak self] in self?.checkSiriShortcutStatus() }
                } else {
                    log("Siri: failed to prepare Call-on-Phone.shortcut")
                    self.showToast("Could not open shortcut — check your connection and try again")
                }
            }
        }
    }

    func launchSiri() {
        log("Siri: activating macOS Siri voice assistant")
        let candidates = [
            "/System/Applications/Siri.app",
            "/System/Library/CoreServices/Siri.app"
        ]
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            let url = URL(fileURLWithPath: path)
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, err in
                if let err = err {
                    log("Siri: openApplication failed: \(err)")
                }
            }
            return
        }
        showToast("Enable Siri in System Settings → Apple Intelligence & Siri")
    }

    // MARK: Call Actions & Overlay / Panel Transition

    func answerCall() {
        log("UI: Answer clicked (sim=\(isSimulatingCall), bt=\(btConnected))")
        if isSimulatingCall {
            isRinging = false
            isInCall = true
            callStartedAt = Date()
            stopRingtone()
            onCallBannerUpdate?()
            onStatusBarUpdate?()
            return
        }
        guard btConnected else { return }
        bt.answer()
        stopRingtone()
        showToast("Answering call…")
    }

    func declineOrHangUp() {
        log("UI: HangUp/Decline clicked (sim=\(isSimulatingCall), bt=\(btConnected), ring=\(isRinging), inCall=\(isInCall))")
        if isSimulatingCall {
            isSimulatingCall = false
            isRinging = false
            isInCall = false
            callOverlayDismissed = false
            callStartedAt = nil
            stopRingtone()
            onCallBannerUpdate?()
            onStatusBarUpdate?()
            return
        }
        guard btConnected else { return }
        bt.hangUp()
        stopRingtone()
        showToast(isRinging ? "Declining call…" : "Ending call…")
    }

    func dial(_ raw: String, displayName: String? = nil) {
        let cleaned = sanitizeDialString(raw)
        guard !cleaned.isEmpty else { return }
        guard btConnected else {
            showToast("Turn on Bluetooth to place calls")
            return
        }
        if let dn = displayName, !dn.isEmpty {
            callerLabel = dn
            callerSubLabel = cleaned
        } else {
            let resolved = resolveContact(for: cleaned)
            callerLabel = resolved?.name ?? cleaned
            callerSubLabel = resolved != nil ? cleaned : nil
        }
        bt.dial(cleaned)
        showToast("Calling \(callerLabel)…")
    }

    func sendDTMF(_ key: String) {
        guard btConnected, isInCall else { return }
        bt.sendDTMF(key)
    }

    func resolveContact(for number: String) -> PhoneContact? {
        let digits = normalizePhoneDigits(number)
        guard digits.count >= 7 else { return nil }
        return contacts.first(where: { !$0.digits.isEmpty && $0.digits == digits })
    }

    func previewIncomingCall() {
        isSimulatingCall = true
        callerLabel = "Demo Caller"
        callerSubLabel = "+1 (555) 019-2834"
        isRinging = true
        isInCall = false
        callOverlayDismissed = false
        callStartedAt = nil
        startRingtone()
        onCallBannerUpdate?()
        onStatusBarUpdate?()
    }

    /// Triggered by the floating Call HUD's top-left X button (does NOT end the call — moves card into the panel).
    func dismissOverlayToPanel() {
        guard isRinging || isInCall else { return }
        callOverlayDismissed = true
        onCallBannerUpdate?()
    }

    /// Pops the call banner back out as a floating overlay.
    func restoreCallOverlay() {
        guard isRinging || isInCall else { return }
        callOverlayDismissed = false
        onCallBannerUpdate?()
    }

    private func updateCallState() {
        if isSimulatingCall { return }

        let nowRinging = bt.isRinging
        let nowInCall = bt.isInCall || bt.isDialing || bt.isScoOpen

        if let n = bt.callerNumber, !n.isEmpty {
            if let match = resolveContact(for: n) {
                callerLabel = match.name
                callerSubLabel = n
            } else if let alpha = bt.callerAlpha, !alpha.isEmpty {
                callerLabel = alpha
                callerSubLabel = n
            } else {
                callerLabel = n
                callerSubLabel = nil
            }
        } else if !nowRinging && !nowInCall {
            callerLabel = "Unknown Caller"
            callerSubLabel = nil
        }

        let wasActive = isRinging || isInCall
        let wasRinging = isRinging
        let wasInCall = isInCall

        isRinging = nowRinging && !bt.isInCall
        isInCall = nowInCall && !isRinging
        let isActive = isRinging || isInCall

        // New call started -> show floating overlay cleanly (hide in-panel card)
        if isActive && !wasActive {
            callOverlayDismissed = false
        }

        // Call ended -> reset overlay state and refresh recents over Bluetooth PBAP
        if wasActive && !isActive {
            callOverlayDismissed = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                guard let self = self, self.btConnected, !self.isInCall, !self.isRinging else { return }
                self.syncPhoneDirectory()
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

        default:
            onOpenPanel?()
        }
    }

    func callByNameOrNumber(_ query: String, exactName: Bool = false) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let digitsOnly = trimmed.filter { $0.isNumber }
        let lettersOnly = trimmed.filter { $0.isLetter }
        if digitsOnly.count >= 3 && lettersOnly.isEmpty {
            dial(trimmed)
            return
        }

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

        if contacts.isEmpty && btConnected {
            queuedCallQuery = cleaned
            syncPhoneDirectory()
            showToast("Syncing Bluetooth contacts to call \(cleaned)…")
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
            if s >= 0.62 { scored.append((c, s)) }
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
        let close = scored.filter { top.score - $0.score < 0.05 }.map(\.contact)
        return close.count > 1 ? .ambiguous(close) : .matched(top.contact, top.score)
    }

    private static func scoreContact(_ c: PhoneContact, fullQuery: String, qTokens: [String], recentBoost: Double) -> Double {
        let nameLower = c.name.lowercased()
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
                if idx == 0 && tokenScore >= 0.70 { tokenScore += 0.04 }
                bestTokenScore = max(bestTokenScore, tokenScore)
            }
            total += bestTokenScore
        }

        let avg = total / Double(qTokens.count)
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
