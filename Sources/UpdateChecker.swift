// UpdateChecker.swift — Zero-dependency GitHub Releases update notifier for Phone Headset.
// Checks https://api.github.com/repos/igotlinux/PhoneHeadset/releases/latest at most once every 24h
// (opt-out toggle in Settings) or on manual user request. Never auto-downloads or self-overwrites.

import AppKit
import Foundation

// MARK: - Semantic Version Comparison

struct SemVer: Comparable, Equatable, Sendable {
    let major: Int
    let minor: Int
    let patch: Int
    let prerelease: String?

    static func parse(_ raw: String) -> SemVer? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        guard !s.isEmpty else { return nil }

        // Split off optional +build metadata
        if let plusIdx = s.firstIndex(of: "+") {
            s = String(s[..<plusIdx])
        }

        // Split off optional -prerelease tag
        let core: String
        let pre: String?
        if let dashIdx = s.firstIndex(of: "-") {
            core = String(s[..<dashIdx])
            let tail = String(s[s.index(after: dashIdx)...])
            pre = tail.isEmpty ? nil : tail
        } else {
            core = s
            pre = nil
        }

        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2 && parts.count <= 3 else { return nil }
        guard let maj = Int(parts[0]), let min = Int(parts[1]), maj >= 0, min >= 0 else { return nil }
        let pat: Int
        if parts.count == 3 {
            guard let p = Int(parts[2]), p >= 0 else { return nil }
            pat = p
        } else {
            pat = 0
        }
        return SemVer(major: maj, minor: min, patch: pat, prerelease: pre)
    }

    static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (.some, nil): return true   // 2.1.0-beta.1 < 2.1.0
        case (nil, .some): return false  // 2.1.0 > 2.1.0-beta.1
        case let (l?, r?): return l.localizedStandardCompare(r) == .orderedAscending
        }
    }

    static func isNewer(remote: String, than current: String) -> Bool {
        guard let r = parse(remote), let c = parse(current) else { return false }
        return r > c
    }
}

// MARK: - Release Info & Summary Extractor

struct UpdateRelease: Equatable, Sendable {
    let version: String       // e.g. "2.2.0"
    let tag: String           // e.g. "v2.2.0"
    let title: String         // e.g. "Phone Headset v2.2.0"
    let summary: String       // Concise 1-line highlight extracted from release notes
    let releaseURL: URL       // Strictly validated github.com/igotlinux/PhoneHeadset/releases/...
    let publishedAt: String?

    static let allowedReleasePrefix = "https://github.com/igotlinux/PhoneHeadset/releases/"

    /// Extracts a clean, user-readable highlight from GitHub release markdown notes.
    static func extractSummary(from body: String?) -> String {
        guard let body = body, !body.isEmpty else { return "" }
        for rawLine in body.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.hasPrefix("#") || line.hasPrefix("---") || line.hasPrefix("```") { continue }
            if line.hasPrefix("**Full Changelog") || line.hasPrefix("Thanks to") { continue }
            // Prefer bullet lines (actual changelog entries)
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                var clean = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                // Strip trailing commit hash like (`8811544`)
                if let range = clean.range(of: #"\s*\(`[0-9a-fA-F]{6,12}`\)\s*$"#, options: .regularExpression) {
                    clean.removeSubrange(range)
                }
                clean = clean.replacingOccurrences(of: "**", with: "")
                clean = clean.replacingOccurrences(of: "`", with: "")
                if clean.hasPrefix("@") { continue } // skip contributor handle bullet
                if !clean.isEmpty {
                    return clean.count > 120 ? String(clean.prefix(117)) + "…" : clean
                }
            }
        }
        return ""
    }
}

struct GitHubReleasePayload: Decodable, Sendable {
    let tag_name: String
    let name: String?
    let body: String?
    let html_url: String
    let draft: Bool?
    let prerelease: Bool?
    let published_at: String?
}

enum UpdateCheckStatus: Equatable, Sendable {
    case idle
    case checking
    case upToDate
    case available(UpdateRelease)
    case failed(String)
}

// MARK: - UpdateChecker Service

@MainActor
final class UpdateChecker {
    static let latestReleaseAPI = URL(string: "https://api.github.com/repos/igotlinux/PhoneHeadset/releases/latest")!
    static let fallbackReleasesPage = URL(string: "https://github.com/igotlinux/PhoneHeadset/releases/latest")!
    static let brewUpgradeCommand = "brew upgrade --cask igotlinux/tap/phoneheadset"
    static let checkInterval: TimeInterval = 24 * 60 * 60

    static let autoCheckKey = "autoCheckUpdatesEnabled"
    static let lastCheckKey = "lastUpdateCheckTimestamp"
    static let skippedVersionKey = "skippedUpdateVersion"

    private let defaults: UserDefaults
    private var periodicTimer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var activeTask: Task<Void, Never>?

    var onStateChange: ((UpdateCheckStatus, Date?) -> Void)?

    private(set) var status: UpdateCheckStatus = .idle {
        didSet { onStateChange?(status, lastCheckedAt) }
    }

    var currentVersion: String {
        if let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String, !v.isEmpty {
            return v
        }
        return "2.1.0"
    }

    var autoCheckEnabled: Bool {
        get {
            if defaults.object(forKey: Self.autoCheckKey) == nil { return true }
            return defaults.bool(forKey: Self.autoCheckKey)
        }
        set {
            defaults.set(newValue, forKey: Self.autoCheckKey)
            if newValue {
                schedulePeriodicChecks()
                checkIfDue()
            } else {
                stopPeriodicChecks()
            }
        }
    }

    var lastCheckedAt: Date? {
        let ts = defaults.double(forKey: Self.lastCheckKey)
        return ts > 0 ? Date(timeIntervalSince1970: ts) : nil
    }

    var skippedVersion: String? {
        get { defaults.string(forKey: Self.skippedVersionKey) }
        set {
            if let v = newValue, !v.isEmpty {
                defaults.set(v, forKey: Self.skippedVersionKey)
            } else {
                defaults.removeObject(forKey: Self.skippedVersionKey)
            }
        }
    }

    var isHomebrewInstall: Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: "/opt/homebrew/Caskroom/phoneheadset")
            || fm.fileExists(atPath: "/usr/local/Caskroom/phoneheadset")
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func start() {
        guard autoCheckEnabled else { return }
        schedulePeriodicChecks()
        // Wait 4 seconds after launch so Bluetooth recovery and permissions stay snappy
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
            self?.checkIfDue()
        }
    }

    func stop() {
        stopPeriodicChecks()
        activeTask?.cancel()
        activeTask = nil
    }

    private func schedulePeriodicChecks() {
        stopPeriodicChecks()
        // Re-check every 6 hours whether 24h has elapsed (covers long-running menu-bar sessions)
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 6 * 60 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkIfDue() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.checkIfDue() }
        }
    }

    private func stopPeriodicChecks() {
        periodicTimer?.invalidate()
        periodicTimer = nil
        if let obs = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            wakeObserver = nil
        }
    }

    func isCheckDue(now: Date = Date()) -> Bool {
        guard autoCheckEnabled else { return false }
        guard let last = lastCheckedAt else { return true }
        return now.timeIntervalSince(last) >= Self.checkInterval
    }

    func checkIfDue() {
        guard isCheckDue() else { return }
        checkNow(manual: false)
    }

    func skipRelease(_ release: UpdateRelease) {
        skippedVersion = release.version
        status = .idle
        log("Update: skipped v\(release.version)")
    }

    /// Parses raw GitHub Releases API JSON into an UpdateRelease if strictly newer than `currentVersion`.
    nonisolated static func evaluatePayload(_ data: Data, currentVersion: String) throws -> UpdateRelease? {
        let payload = try JSONDecoder().decode(GitHubReleasePayload.self, from: data)
        if payload.draft == true || payload.prerelease == true {
            return nil
        }
        guard SemVer.isNewer(remote: payload.tag_name, than: currentVersion) else {
            return nil
        }
        guard payload.html_url.hasPrefix(UpdateRelease.allowedReleasePrefix),
              let url = URL(string: payload.html_url) else {
            return nil
        }
        let normalized = payload.tag_name.hasPrefix("v") || payload.tag_name.hasPrefix("V")
            ? String(payload.tag_name.dropFirst())
            : payload.tag_name
        return UpdateRelease(
            version: normalized,
            tag: payload.tag_name,
            title: (payload.name?.isEmpty == false) ? payload.name! : "Phone Headset \(payload.tag_name)",
            summary: UpdateRelease.extractSummary(from: payload.body),
            releaseURL: url,
            publishedAt: payload.published_at
        )
    }

    /// Parses a redirected GitHub release URL (`https://github.com/igotlinux/PhoneHeadset/releases/tag/vX.Y.Z`)
    /// used as a rate-limit-free fallback when api.github.com returns HTTP 403/429 on shared IPs.
    nonisolated static func evaluateRedirectURL(_ finalURL: URL, currentVersion: String) -> UpdateRelease? {
        let str = finalURL.absoluteString
        let prefix = "https://github.com/igotlinux/PhoneHeadset/releases/tag/"
        guard str.hasPrefix(prefix) else { return nil }
        let tag = String(str.dropFirst(prefix.count))
            .components(separatedBy: CharacterSet(charactersIn: "/?#"))
            .first ?? ""
        guard !tag.isEmpty, SemVer.isNewer(remote: tag, than: currentVersion) else { return nil }
        let normalized = (tag.hasPrefix("v") || tag.hasPrefix("V")) ? String(tag.dropFirst()) : tag
        return UpdateRelease(
            version: normalized,
            tag: tag,
            title: "Phone Headset \(tag)",
            summary: "",
            releaseURL: finalURL,
            publishedAt: nil
        )
    }

    private static func fetchReleaseViaRedirectFallback(session: URLSession, currentVersion: String) async throws -> UpdateRelease? {
        var req = URLRequest(url: fallbackReleasesPage)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 10
        req.setValue("PhoneHeadset/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let (_, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse,
              (200...399).contains(http.statusCode),
              let finalURL = http.url else {
            throw URLError(.badServerResponse)
        }
        return evaluateRedirectURL(finalURL, currentVersion: currentVersion)
    }

    func checkNow(manual: Bool) {
        if case .checking = status { return }
        let version = currentVersion
        if manual {
            status = .checking
        }

        activeTask?.cancel()
        activeTask = Task { [weak self] in
            var req = URLRequest(url: Self.latestReleaseAPI)
            req.httpMethod = "GET"
            req.timeoutInterval = 10
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("PhoneHeadset/\(version)", forHTTPHeaderField: "User-Agent")

            let cfg = URLSessionConfiguration.ephemeral
            cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
            cfg.urlCache = nil
            cfg.httpCookieStorage = nil
            let session = URLSession(configuration: cfg)

            do {
                let (data, response) = try await session.data(for: req)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse else {
                    throw URLError(.badServerResponse)
                }
                let release: UpdateRelease?
                if (200...299).contains(http.statusCode) {
                    release = try Self.evaluatePayload(data, currentVersion: version)
                } else if http.statusCode == 403 || http.statusCode == 429 {
                    // Shared-IP GitHub API rate limit -> seamlessly fall back to releases/latest redirect
                    log("Update: API rate-limited (HTTP \(http.statusCode)); falling back to release redirect")
                    release = try await Self.fetchReleaseViaRedirectFallback(session: session, currentVersion: version)
                } else {
                    let msg = "GitHub returned HTTP \(http.statusCode)"
                    await MainActor.run {
                        guard let self = self else { return }
                        log("Update: check failed (\(msg))")
                        if manual {
                            self.status = .failed(msg)
                        }
                    }
                    session.invalidateAndCancel()
                    return
                }
                await MainActor.run {
                    guard let self = self else { return }
                    self.defaults.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
                    if let rel = release {
                        if !manual && self.skippedVersion == rel.version {
                            log("Update: v\(rel.version) available (skipped by user)")
                            self.status = .idle
                        } else {
                            if manual {
                                self.skippedVersion = nil
                            }
                            log("Update: v\(rel.version) available (current v\(version))")
                            self.status = .available(rel)
                        }
                    } else {
                        log("Update: up to date (v\(version))")
                        self.status = manual ? .upToDate : .idle
                    }
                }
            } catch is CancellationError {
                // Ignored
            } catch {
                await MainActor.run {
                    guard let self = self else { return }
                    log("Update: check error (\(error.localizedDescription))")
                    if manual {
                        self.status = .failed("Could not reach GitHub — check internet")
                    }
                }
            }
            session.invalidateAndCancel()
        }
    }
}
