// Transcription.swift — 100% Local Encrypted Call Transcription (whisper.cpp Metal + Curve25519/AES-256-GCM Vault)
// Zero cloud APIs. Dual-track speaker split (You vs Caller), per-utterance language detection
// (Marathi / Hindi / English / mixed calls), asymmetric sealing while locked, and export (.md/.txt/.json).

import AppKit
import AVFoundation
import Combine
import CommonCrypto
import CryptoKit
import Foundation

// MARK: - Transcript Data Models

enum TranscriptSpeaker: String, Codable, Equatable {
    case you
    case remote
}

struct TranscriptSegment: Identifiable, Codable, Equatable {
    let id: UUID
    let speaker: TranscriptSpeaker
    let startMs: Int
    let endMs: Int
    let lang: String
    let text: String

    init(id: UUID = UUID(), speaker: TranscriptSpeaker, startMs: Int, endMs: Int, lang: String, text: String) {
        self.id = id
        self.speaker = speaker
        self.startMs = startMs
        self.endMs = endMs
        self.lang = lang
        self.text = text
    }

    var formattedTimestamp: String {
        let totalSec = max(0, startMs / 1000)
        let m = totalSec / 60
        let s = totalSec % 60
        return String(format: "%02d:%02d", m, s)
    }
}

struct CallTranscript: Identifiable, Codable, Equatable {
    let id: UUID
    let createdAt: Date
    let callerName: String
    let callerNumber: String?
    let codec: String
    let durationMs: Int
    let modelId: String
    let languages: [String]
    let segments: [TranscriptSegment]

    var formattedDuration: String {
        formatDuration(max(0, durationMs / 1000))
    }

    var searchableText: String {
        let body = segments.map(\.text).joined(separator: " ")
        return "\(callerName) \(callerNumber ?? "") \(languages.joined(separator: " ")) \(body)".lowercased()
    }

    func speakerLabel(for speaker: TranscriptSpeaker) -> String {
        speaker == .you ? "You" : callerName
    }

    func exportMarkdown() -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        var out: [String] = []
        out.append("# Call Transcript — \(callerName)")
        out.append("")
        out.append("- **Date:** \(df.string(from: createdAt))")
        if let num = callerNumber, !num.isEmpty, num != callerName {
            out.append("- **Number:** \(num)")
        }
        out.append("- **Duration:** \(formattedDuration)")
        out.append("- **Audio:** \(codec)")
        if !languages.isEmpty {
            out.append("- **Detected Languages:** \(languages.map { WhisperLanguageCatalog.displayName(for: $0) }.joined(separator: ", "))")
        }
        out.append("- **Local Model:** `\(modelId)`")
        out.append("")
        out.append("---")
        out.append("")
        if segments.isEmpty {
            out.append("_No speech detected._")
        } else {
            for seg in segments {
                let who = speakerLabel(for: seg.speaker)
                let langTag = seg.lang.isEmpty || seg.lang == "unknown" ? "" : " `\(seg.lang.uppercased())`"
                out.append("`[\(seg.formattedTimestamp)]` **\(who)**\(langTag): \(seg.text)")
                out.append("")
            }
        }
        return out.joined(separator: "\n")
    }

    func exportPlainText() -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        var out: [String] = []
        out.append("Call Transcript — \(callerName)")
        out.append("Date: \(df.string(from: createdAt)) | Duration: \(formattedDuration) | Audio: \(codec)")
        if let num = callerNumber, !num.isEmpty, num != callerName {
            out.append("Number: \(num)")
        }
        if !languages.isEmpty {
            out.append("Languages: \(languages.map { WhisperLanguageCatalog.displayName(for: $0) }.joined(separator: ", "))")
        }
        out.append(String(repeating: "-", count: 60))
        if segments.isEmpty {
            out.append("(No speech detected)")
        } else {
            for seg in segments {
                let who = speakerLabel(for: seg.speaker)
                let langTag = seg.lang.isEmpty || seg.lang == "unknown" ? "" : " [\(seg.lang.uppercased())]"
                out.append("[\(seg.formattedTimestamp)] \(who)\(langTag): \(seg.text)")
            }
        }
        return out.joined(separator: "\n") + "\n"
    }

    func exportJSON() -> Data? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try? enc.encode(self)
    }
}

// MARK: - Curated Local Whisper Models & Language Modes

struct WhisperModelSpec: Identifiable, Equatable {
    let id: String
    let name: String
    let filename: String
    let approxSizeMB: Int
    let summary: String
    let downloadURL: URL

    var badge: String { "\(approxSizeMB) MB" }
}

enum WhisperLanguageMode: String, CaseIterable, Identifiable {
    case auto = "auto"
    case mr = "mr"
    case hi = "hi"
    case en = "en"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto (Mixed MR / HI / EN)"
        case .mr:   return "Marathi (मराठी)"
        case .hi:   return "Hindi (हिन्दी)"
        case .en:   return "English"
        }
    }
}

enum WhisperLanguageCatalog {
    static let models: [WhisperModelSpec] = [
        WhisperModelSpec(
            id: "large-v3-turbo-q5_0",
            name: "Large v3 Turbo (Q5_0)",
            filename: "ggml-large-v3-turbo-q5_0.bin",
            approxSizeMB: 574,
            summary: "Recommended — Marathi, Hindi & English + mixed calls",
            downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin")!
        ),
        WhisperModelSpec(
            id: "large-v3-turbo-q8_0",
            name: "Large v3 Turbo (Q8_0)",
            filename: "ggml-large-v3-turbo-q8_0.bin",
            approxSizeMB: 874,
            summary: "Higher Devanagari precision (16 GB+ RAM recommended)",
            downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q8_0.bin")!
        ),
        WhisperModelSpec(
            id: "small-q5_1",
            name: "Small (Q5_1)",
            filename: "ggml-small-q5_1.bin",
            approxSizeMB: 190,
            summary: "Compact quick test — good English, basic Hindi, limited Marathi",
            downloadURL: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin")!
        )
    ]

    static func model(for id: String) -> WhisperModelSpec {
        models.first(where: { $0.id == id }) ?? models[0]
    }

    static func displayName(for code: String) -> String {
        switch code.lowercased() {
        case "mr": return "Marathi"
        case "hi": return "Hindi"
        case "en": return "English"
        case "gu": return "Gujarati"
        case "ta": return "Tamil"
        case "te": return "Telugu"
        case "kn": return "Kannada"
        case "bn": return "Bengali"
        case "pa": return "Punjabi"
        case "ur": return "Urdu"
        case "unknown", "": return "Auto"
        default: return code.uppercased()
        }
    }
}

// MARK: - Curve25519 + AES-256-GCM Encrypted Transcript Vault
//
// Security model (transparent & works reliably with ad-hoc signed builds):
// - On setup, generates a Curve25519 key pair.
// - The Private Key is wrapped with AES-256-GCM using a 256-bit key derived from your Vault
//   Passphrase via PBKDF2-HMAC-SHA256 (600,000 iterations + 32-byte random salt).
// - The Public Key lives in vault.json so completed calls can be sealed into <uuid>.phtx
//   EVEN WHILE THE VAULT IS LOCKED (ECDH ephemeral key + HKDF-SHA256 + AES-256-GCM).
// - Plaintext caller names, numbers, and dialogue are NEVER stored unencrypted on disk.
// - Reading or exporting requires unlocking the Private Key in RAM with your passphrase.

enum VaultError: LocalizedError {
    case notInitialized
    case alreadyInitialized
    case passphraseTooShort
    case wrongPassphrase
    case locked
    case corruptVault
    case cryptoFailure

    var errorDescription: String? {
        switch self {
        case .notInitialized:    return "Encrypted vault is not set up yet."
        case .alreadyInitialized: return "Vault is already configured."
        case .passphraseTooShort: return "Passphrase must be at least 6 characters."
        case .wrongPassphrase:   return "Incorrect vault passphrase."
        case .locked:            return "Unlock the vault with your passphrase first."
        case .corruptVault:      return "Vault metadata could not be read."
        case .cryptoFailure:     return "Encryption or decryption failed."
        }
    }
}

private struct VaultHeader: Codable {
    let version: Int
    let kdf: String
    let iterations: Int
    let saltB64: String
    let publicKeyB64: String
    let wrappedPrivateKeyB64: String
}

private struct SealedTranscriptEnvelope: Codable {
    let version: Int
    let id: String
    let createdAt: TimeInterval
    let ephemeralPublicKeyB64: String
    let ciphertextB64: String
}

final class EncryptedTranscriptVault {
    static let pbkdf2Iterations: Int = 600_000
    private static let vaultKeyAAD = Data("PhoneHeadset-VaultKey-v1".utf8)
    private static let hkdfInfo = Data("PhoneHeadset-Transcript-v1".utf8)

    let rootDir: URL
    private var unlockedPrivateKey: Curve25519.KeyAgreement.PrivateKey?

    init(rootDir: URL = EncryptedTranscriptVault.defaultDirectory) {
        self.rootDir = rootDir
    }

    static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PhoneHeadset/transcripts", isDirectory: true)
    }

    private var headerURL: URL { rootDir.appendingPathComponent("vault.json") }

    var isConfigured: Bool {
        FileManager.default.fileExists(atPath: headerURL.path)
    }

    var isUnlocked: Bool {
        unlockedPrivateKey != nil
    }

    func sealedFileCount() -> Int {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: rootDir.path) else { return 0 }
        return items.filter { $0.hasSuffix(".phtx") }.count
    }

    private func ensurePrivateDirectory() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: rootDir.path) {
            try fm.createDirectory(at: rootDir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } else {
            try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: rootDir.path)
        }
    }

    private func writePrivateFile(_ data: Data, to url: URL) throws {
        try ensurePrivateDirectory()
        try data.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private static func randomBytes(_ count: Int) throws -> Data {
        var buf = Data(count: count)
        let rc = buf.withUnsafeMutableBytes { ptr in
            SecRandomCopyBytes(kSecRandomDefault, count, ptr.baseAddress!)
        }
        guard rc == errSecSuccess else { throw VaultError.cryptoFailure }
        return buf
    }

    private static func deriveKEK(passphrase: String, salt: Data, iterations: Int) throws -> SymmetricKey {
        let passData = Data(passphrase.utf8)
        var derived = [UInt8](repeating: 0, count: 32)
        let status = passData.withUnsafeBytes { passPtr in
            salt.withUnsafeBytes { saltPtr in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passPtr.baseAddress?.assumingMemoryBound(to: Int8.self),
                    passData.count,
                    saltPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    UInt32(iterations),
                    &derived,
                    derived.count
                )
            }
        }
        guard status == kCCSuccess else { throw VaultError.cryptoFailure }
        defer { for i in derived.indices { derived[i] = 0 } }
        return SymmetricKey(data: derived)
    }

    func initializeVault(passphrase: String) throws {
        guard passphrase.count >= 6 else { throw VaultError.passphraseTooShort }
        guard !isConfigured else { throw VaultError.alreadyInitialized }

        let priv = Curve25519.KeyAgreement.PrivateKey()
        let salt = try Self.randomBytes(32)
        let kek = try Self.deriveKEK(passphrase: passphrase, salt: salt, iterations: Self.pbkdf2Iterations)
        let sealedPriv = try AES.GCM.seal(priv.rawRepresentation, using: kek, authenticating: Self.vaultKeyAAD)
        guard let combined = sealedPriv.combined else { throw VaultError.cryptoFailure }

        let header = VaultHeader(
            version: 1,
            kdf: "PBKDF2-HMAC-SHA256",
            iterations: Self.pbkdf2Iterations,
            saltB64: salt.base64EncodedString(),
            publicKeyB64: priv.publicKey.rawRepresentation.base64EncodedString(),
            wrappedPrivateKeyB64: combined.base64EncodedString()
        )
        let data = try JSONEncoder().encode(header)
        try writePrivateFile(data, to: headerURL)
        self.unlockedPrivateKey = priv
    }

    func unlock(passphrase: String) throws {
        guard isConfigured else { throw VaultError.notInitialized }
        let raw = try Data(contentsOf: headerURL)
        guard let header = try? JSONDecoder().decode(VaultHeader.self, from: raw),
              let salt = Data(base64Encoded: header.saltB64),
              let wrapped = Data(base64Encoded: header.wrappedPrivateKeyB64) else {
            throw VaultError.corruptVault
        }
        let kek = try Self.deriveKEK(passphrase: passphrase, salt: salt, iterations: header.iterations)
        do {
            let box = try AES.GCM.SealedBox(combined: wrapped)
            let privBytes = try AES.GCM.open(box, using: kek, authenticating: Self.vaultKeyAAD)
            let priv = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privBytes)
            self.unlockedPrivateKey = priv
        } catch {
            throw VaultError.wrongPassphrase
        }
    }

    func lock() {
        unlockedPrivateKey = nil
    }

    func changePassphrase(currentPassphrase: String, newPassphrase: String) throws {
        guard newPassphrase.count >= 6 else { throw VaultError.passphraseTooShort }
        try unlock(passphrase: currentPassphrase)
        guard let priv = unlockedPrivateKey else { throw VaultError.locked }

        let newSalt = try Self.randomBytes(32)
        let newKEK = try Self.deriveKEK(passphrase: newPassphrase, salt: newSalt, iterations: Self.pbkdf2Iterations)
        let sealedPriv = try AES.GCM.seal(priv.rawRepresentation, using: newKEK, authenticating: Self.vaultKeyAAD)
        guard let combined = sealedPriv.combined else { throw VaultError.cryptoFailure }

        let header = VaultHeader(
            version: 1,
            kdf: "PBKDF2-HMAC-SHA256",
            iterations: Self.pbkdf2Iterations,
            saltB64: newSalt.base64EncodedString(),
            publicKeyB64: priv.publicKey.rawRepresentation.base64EncodedString(),
            wrappedPrivateKeyB64: combined.base64EncodedString()
        )
        let data = try JSONEncoder().encode(header)
        try writePrivateFile(data, to: headerURL)
    }

    /// Seals a transcript to disk using ONLY the vault's Curve25519 public key.
    /// Works even when the vault is locked so incoming/outgoing calls are never missed.
    func sealAndSave(_ transcript: CallTranscript) throws {
        guard isConfigured else { throw VaultError.notInitialized }
        let rawHeader = try Data(contentsOf: headerURL)
        guard let header = try? JSONDecoder().decode(VaultHeader.self, from: rawHeader),
              let pubData = Data(base64Encoded: header.publicKeyB64),
              let vaultPub = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: pubData) else {
            throw VaultError.corruptVault
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let plaintext = try enc.encode(transcript)

        let ephemeral = Curve25519.KeyAgreement.PrivateKey()
        let shared = try ephemeral.sharedSecretFromKeyAgreement(with: vaultPub)
        let aad = Data(transcript.id.uuidString.utf8)
        let symKey = shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: aad,
            sharedInfo: Self.hkdfInfo,
            outputByteCount: 32
        )

        let sealed = try AES.GCM.seal(plaintext, using: symKey, authenticating: aad)
        guard let combined = sealed.combined else { throw VaultError.cryptoFailure }

        let envelope = SealedTranscriptEnvelope(
            version: 1,
            id: transcript.id.uuidString,
            createdAt: transcript.createdAt.timeIntervalSince1970,
            ephemeralPublicKeyB64: ephemeral.publicKey.rawRepresentation.base64EncodedString(),
            ciphertextB64: combined.base64EncodedString()
        )
        let outData = try JSONEncoder().encode(envelope)
        let fileURL = rootDir.appendingPathComponent("\(transcript.id.uuidString).phtx")
        try writePrivateFile(outData, to: fileURL)
    }

    func loadAllDecrypted() throws -> [CallTranscript] {
        guard let priv = unlockedPrivateKey else { throw VaultError.locked }
        guard let files = try? FileManager.default.contentsOfDirectory(at: rootDir, includingPropertiesForKeys: nil) else {
            return []
        }

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        var out: [CallTranscript] = []

        for url in files where url.pathExtension == "phtx" {
            guard let raw = try? Data(contentsOf: url),
                  let env = try? JSONDecoder().decode(SealedTranscriptEnvelope.self, from: raw),
                  let ephData = Data(base64Encoded: env.ephemeralPublicKeyB64),
                  let ctData = Data(base64Encoded: env.ciphertextB64),
                  let ephPub = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: ephData),
                  let shared = try? priv.sharedSecretFromKeyAgreement(with: ephPub) else {
                continue
            }
            let aad = Data(env.id.utf8)
            let symKey = shared.hkdfDerivedSymmetricKey(
                using: SHA256.self,
                salt: aad,
                sharedInfo: Self.hkdfInfo,
                outputByteCount: 32
            )
            if let box = try? AES.GCM.SealedBox(combined: ctData),
               let plain = try? AES.GCM.open(box, using: symKey, authenticating: aad),
               let transcript = try? dec.decode(CallTranscript.self, from: plain) {
                out.append(transcript)
            }
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    func deleteTranscript(id: UUID) {
        let url = rootDir.appendingPathComponent("\(id.uuidString).phtx")
        try? FileManager.default.removeItem(at: url)
    }

    func wipeAll() {
        lock()
        try? FileManager.default.removeItem(at: rootDir)
    }
}

// MARK: - Local Whisper Transcription Manager (Model Downloads + Runner + Mic Test)

@MainActor
final class LocalTranscriptionManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = LocalTranscriptionManager()

    let vault = EncryptedTranscriptVault()

    // Opt-in feature flag — strictly OFF by default
    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "localTranscriptionEnabled")
            onToggleChanged?(isEnabled)
        }
    }
    @Published var selectedModelId: String {
        didSet { UserDefaults.standard.set(selectedModelId, forKey: "whisperModelId") }
    }
    @Published var languageMode: WhisperLanguageMode {
        didSet { UserDefaults.standard.set(languageMode.rawValue, forKey: "whisperLanguageMode") }
    }
    @Published var customPrompt: String {
        didSet { UserDefaults.standard.set(customPrompt, forKey: "whisperCustomPrompt") }
    }

    // Vault reactive state
    @Published var vaultConfigured: Bool = false
    @Published var vaultUnlocked: Bool = false
    @Published var sealedCount: Int = 0
    @Published var transcripts: [CallTranscript] = []

    // Model download state
    @Published var downloadingModelId: String? = nil
    @Published var downloadProgress: Double = 0
    @Published var downloadDetail: String = ""
    @Published var installedModelIds: Set<String> = []
    @Published var customModelPath: String? = nil

    // Active transcription job state
    @Published var isTranscribing: Bool = false
    @Published var transcribeProgress: Double = 0
    @Published var transcribeStatus: String = ""

    // 5-second local Mic Test state
    @Published var isRecordingMicTest: Bool = false
    @Published var micTestSecondsLeft: Int = 0
    @Published var lastMicTestTranscript: CallTranscript? = nil

    var onToggleChanged: ((Bool) -> Void)?
    var onNotifyUser: ((String) -> Void)?

    private var downloadSession: URLSession?
    private var activeDownloadTask: URLSessionDownloadTask?
    private var activeWhisperProc: Process?
    private var micRecorder: AVAudioRecorder?
    private var micTestTimer: Timer?
    private var autoLockTimer: Timer?

    nonisolated static var modelsDirectory: URL {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PhoneHeadset/models", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    nonisolated static var captureTempDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PhoneHeadset/.capture_tmp", isDirectory: true)
    }

    static var whisperHelperPath: String? {
        if let dir = Bundle.main.executableURL?.deletingLastPathComponent() {
            let bundled = dir.appendingPathComponent("phoneheadset-whisper").path
            if FileManager.default.isExecutableFile(atPath: bundled) { return bundled }
        }
        return nil
    }

    var helperAvailable: Bool { Self.whisperHelperPath != nil }

    var activeModelURL: URL? {
        if let custom = customModelPath, FileManager.default.fileExists(atPath: custom) {
            return URL(fileURLWithPath: custom)
        }
        let spec = WhisperLanguageCatalog.model(for: selectedModelId)
        let url = Self.modelsDirectory.appendingPathComponent(spec.filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    var isReadyForCalls: Bool {
        isEnabled && helperAvailable && activeModelURL != nil && vaultConfigured
    }

    private override init() {
        let defs = UserDefaults.standard
        self.isEnabled = defs.bool(forKey: "localTranscriptionEnabled")
        self.selectedModelId = defs.string(forKey: "whisperModelId") ?? WhisperLanguageCatalog.models[0].id
        self.languageMode = WhisperLanguageMode(rawValue: defs.string(forKey: "whisperLanguageMode") ?? "auto") ?? .auto
        self.customPrompt = defs.string(forKey: "whisperCustomPrompt") ?? ""
        self.customModelPath = defs.string(forKey: "whisperCustomModelPath")
        super.init()

        refreshState()
        cleanupOrphanedCaptures()
    }

    func refreshState() {
        vaultConfigured = vault.isConfigured
        vaultUnlocked = vault.isUnlocked
        sealedCount = vault.sealedFileCount()

        var found = Set<String>()
        for spec in WhisperLanguageCatalog.models {
            let url = Self.modelsDirectory.appendingPathComponent(spec.filename)
            if FileManager.default.fileExists(atPath: url.path) {
                found.insert(spec.id)
            }
        }
        installedModelIds = found
        if let custom = customModelPath, !FileManager.default.fileExists(atPath: custom) {
            customModelPath = nil
            UserDefaults.standard.removeObject(forKey: "whisperCustomModelPath")
        }
    }

    func cleanupOrphanedCaptures() {
        let dir = Self.captureTempDirectory
        guard let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for url in items where url.pathExtension == "wav" {
            Self.secureDeleteFile(at: url.path)
        }
    }

    nonisolated static func secureDeleteFile(at path: String) {
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else { return }
        // Truncate before unlinking so temp call audio does not linger
        if let fh = FileHandle(forWritingAtPath: path) {
            try? fh.truncate(atOffset: 0)
            try? fh.close()
        }
        try? FileManager.default.removeItem(atPath: path)
    }

    // MARK: - Vault Actions

    func setupVault(passphrase: String) throws {
        try vault.initializeVault(passphrase: passphrase)
        vaultConfigured = true
        vaultUnlocked = true
        transcripts = []
        sealedCount = vault.sealedFileCount()
        bumpAutoLockTimer()
        log("Transcription: initialized Curve25519 + AES-256-GCM encrypted vault")
    }

    func unlockVault(passphrase: String) throws {
        try vault.unlock(passphrase: passphrase)
        vaultUnlocked = true
        transcripts = try vault.loadAllDecrypted()
        sealedCount = transcripts.count
        bumpAutoLockTimer()
        log("Transcription: vault unlocked (\(transcripts.count) transcripts)")
    }

    func lockVault() {
        autoLockTimer?.invalidate()
        autoLockTimer = nil
        vault.lock()
        vaultUnlocked = false
        transcripts = []
        lastMicTestTranscript = nil
        sealedCount = vault.sealedFileCount()
    }

    func bumpAutoLockTimer() {
        autoLockTimer?.invalidate()
        guard vaultUnlocked else { return }
        autoLockTimer = Timer.scheduledTimer(withTimeInterval: 600, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.lockVault()
                log("Transcription: auto-locked encrypted vault after 10 minutes of inactivity")
            }
        }
    }

    func changePassphrase(current: String, newPass: String) throws {
        try vault.changePassphrase(currentPassphrase: current, newPassphrase: newPass)
        bumpAutoLockTimer()
        log("Transcription: vault passphrase updated")
    }

    func deleteTranscript(id: UUID) {
        vault.deleteTranscript(id: id)
        transcripts.removeAll { $0.id == id }
        sealedCount = vault.sealedFileCount()
        bumpAutoLockTimer()
    }

    func wipeVault() {
        vault.wipeAll()
        vaultConfigured = false
        vaultUnlocked = false
        transcripts = []
        sealedCount = 0
        lastMicTestTranscript = nil
        log("Transcription: wiped encrypted transcript vault")
    }

    // MARK: - Model Download & Management

    func isModelInstalled(_ id: String) -> Bool {
        installedModelIds.contains(id)
    }

    func downloadModel(_ spec: WhisperModelSpec) {
        guard downloadingModelId == nil else { return }
        downloadingModelId = spec.id
        downloadProgress = 0
        downloadDetail = "Connecting…"

        let cfg = URLSessionConfiguration.default
        cfg.waitsForConnectivity = true
        let sess = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        downloadSession = sess
        let task = sess.downloadTask(with: spec.downloadURL)
        activeDownloadTask = task
        task.resume()
        log("Transcription: downloading local model \(spec.filename) (~\(spec.approxSizeMB) MB)")
    }

    func cancelDownload() {
        activeDownloadTask?.cancel()
        activeDownloadTask = nil
        downloadSession?.invalidateAndCancel()
        downloadSession = nil
        downloadingModelId = nil
        downloadProgress = 0
        downloadDetail = ""
        log("Transcription: model download cancelled")
    }

    func deleteModel(_ spec: WhisperModelSpec) {
        let url = Self.modelsDirectory.appendingPathComponent(spec.filename)
        try? FileManager.default.removeItem(at: url)
        refreshState()
        log("Transcription: deleted local model \(spec.filename)")
    }

    func importLocalModel(from sourceURL: URL) -> Bool {
        guard Self.hasValidGGMLMagic(at: sourceURL) else {
            onNotifyUser?("Not a valid whisper.cpp GGML .bin model file")
            return false
        }
        customModelPath = sourceURL.path
        UserDefaults.standard.set(sourceURL.path, forKey: "whisperCustomModelPath")
        refreshState()
        log("Transcription: linked custom local model at \(sourceURL.lastPathComponent)")
        return true
    }

    func clearCustomModel() {
        customModelPath = nil
        UserDefaults.standard.removeObject(forKey: "whisperCustomModelPath")
        refreshState()
    }

    nonisolated static func hasValidGGMLMagic(at url: URL) -> Bool {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? fh.close() }
        guard let head = try? fh.read(upToCount: 4), head.count == 4 else { return false }
        // GGML_FILE_MAGIC = 0x67676d6c ("lmgg" in little-endian)
        let magic = head.withUnsafeBytes { $0.load(as: UInt32.self) }
        return magic == 0x67676d6c
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : 1
        let pct = min(1.0, max(0.0, Double(totalBytesWritten) / Double(expected)))
        let doneMB = Double(totalBytesWritten) / 1_048_576.0
        let totalMB = Double(totalBytesExpectedToWrite) / 1_048_576.0
        let detail = totalBytesExpectedToWrite > 0
            ? String(format: "%.0f / %.0f MB", doneMB, totalMB)
            : String(format: "%.0f MB", doneMB)
        Task { @MainActor in
            self.downloadProgress = pct
            self.downloadDetail = detail
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let specId: String = {
            if let url = downloadTask.originalRequest?.url,
               let match = WhisperLanguageCatalog.models.first(where: { $0.downloadURL == url }) {
                return match.id
            }
            return WhisperLanguageCatalog.models[0].id
        }()
        let spec = WhisperLanguageCatalog.model(for: specId)
        let dest = Self.modelsDirectory.appendingPathComponent(spec.filename)

        var ok = false
        var errMsg = "Downloaded file is not a valid GGML Whisper model"
        if Self.hasValidGGMLMagic(at: location) {
            do {
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: location, to: dest)
                ok = true
            } catch {
                errMsg = "Could not save model: \(error.localizedDescription)"
            }
        }

        Task { @MainActor in
            self.activeDownloadTask = nil
            self.downloadSession?.finishTasksAndInvalidate()
            self.downloadSession = nil
            self.downloadingModelId = nil
            self.downloadProgress = 0
            self.downloadDetail = ""
            self.refreshState()
            if ok {
                self.selectedModelId = spec.id
                self.clearCustomModel()
                log("Transcription: model ready (\(spec.filename))")
                self.onNotifyUser?("Local model ready: \(spec.name)")
            } else {
                log("Transcription: model download validation failed — \(errMsg)")
                self.onNotifyUser?(errMsg)
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        Task { @MainActor in
            self.activeDownloadTask = nil
            self.downloadSession?.invalidateAndCancel()
            self.downloadSession = nil
            self.downloadingModelId = nil
            self.downloadProgress = 0
            self.downloadDetail = ""
            log("Transcription: download failed: \(error.localizedDescription)")
            self.onNotifyUser?("Model download failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Transcribe Completed Call (Dual Track)

    func transcribeCapturedCall(localPath: String, remotePath: String, callerName: String, callerNumber: String?, codec: String) {
        guard isEnabled else {
            Self.secureDeleteFile(at: localPath)
            Self.secureDeleteFile(at: remotePath)
            return
        }
        guard let helper = Self.whisperHelperPath else {
            log("Transcription: phoneheadset-whisper binary missing in bundle")
            Self.secureDeleteFile(at: localPath)
            Self.secureDeleteFile(at: remotePath)
            return
        }
        guard let modelURL = activeModelURL else {
            log("Transcription: no local Whisper model installed — skipping call")
            onNotifyUser?("Download a local Whisper model in Settings to transcribe calls")
            Self.secureDeleteFile(at: localPath)
            Self.secureDeleteFile(at: remotePath)
            return
        }
        guard vault.isConfigured else {
            log("Transcription: encrypted vault not set up — skipping call")
            onNotifyUser?("Set a Vault Passphrase in Encrypted Transcripts to save calls")
            Self.secureDeleteFile(at: localPath)
            Self.secureDeleteFile(at: remotePath)
            return
        }

        let lang = languageMode.rawValue
        let prompt = customPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelLabel = customModelPath != nil ? modelURL.lastPathComponent : selectedModelId

        runWhisperJob(
            helperPath: helper,
            modelURL: modelURL,
            modelLabel: modelLabel,
            localPath: localPath,
            remotePath: remotePath,
            callerName: callerName,
            callerNumber: callerNumber,
            codec: codec,
            lang: lang,
            prompt: prompt,
            isMicTest: false
        )
    }

    // MARK: - Quick 5-Second Local Mic Test (Marathi / Hindi / English)

    func startMicTest(durationSeconds: Int = 5) {
        guard !isRecordingMicTest, !isTranscribing else { return }
        guard let helper = Self.whisperHelperPath else {
            onNotifyUser?("phoneheadset-whisper helper missing in app bundle")
            return
        }
        guard let modelURL = activeModelURL else {
            onNotifyUser?("Download a local Whisper model first")
            return
        }

        let dir = Self.captureTempDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let wavURL = dir.appendingPathComponent("mictest_\(Int(Date().timeIntervalSince1970)).wav")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]

        do {
            let rec = try AVAudioRecorder(url: wavURL, settings: settings)
            rec.prepareToRecord()
            guard rec.record() else {
                onNotifyUser?("Could not start Mac microphone recording")
                return
            }
            micRecorder = rec
            isRecordingMicTest = true
            micTestSecondsLeft = durationSeconds
            lastMicTestTranscript = nil
            log("Transcription: recording \(durationSeconds)s local mic test (speak Marathi, Hindi, or English)…")

            micTestTimer?.invalidate()
            micTestTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self else { return }
                    self.micTestSecondsLeft -= 1
                    if self.micTestSecondsLeft <= 0 {
                        self.finishMicTest(wavURL: wavURL, helper: helper, modelURL: modelURL)
                    }
                }
            }
        } catch {
            log("Transcription: mic test failed: \(error.localizedDescription)")
            onNotifyUser?("Microphone recording failed: \(error.localizedDescription)")
        }
    }

    func stopMicTestEarly() {
        guard isRecordingMicTest, let rec = micRecorder,
              let helper = Self.whisperHelperPath, let modelURL = activeModelURL else { return }
        finishMicTest(wavURL: rec.url, helper: helper, modelURL: modelURL)
    }

    private func finishMicTest(wavURL: URL, helper: String, modelURL: URL) {
        micTestTimer?.invalidate()
        micTestTimer = nil
        micRecorder?.stop()
        micRecorder = nil
        isRecordingMicTest = false
        micTestSecondsLeft = 0

        let lang = languageMode.rawValue
        let prompt = customPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelLabel = customModelPath != nil ? modelURL.lastPathComponent : selectedModelId

        runWhisperJob(
            helperPath: helper,
            modelURL: modelURL,
            modelLabel: modelLabel,
            localPath: wavURL.path,
            remotePath: nil,
            callerName: "Mic Test",
            callerNumber: nil,
            codec: "Mac Mic 16kHz",
            lang: lang,
            prompt: prompt,
            isMicTest: true
        )
    }

    // MARK: - Subprocess Execution (phoneheadset-whisper)

    private func runWhisperJob(
        helperPath: String,
        modelURL: URL,
        modelLabel: String,
        localPath: String?,
        remotePath: String?,
        callerName: String,
        callerNumber: String?,
        codec: String,
        lang: String,
        prompt: String,
        isMicTest: Bool
    ) {
        isTranscribing = true
        transcribeProgress = 0.05
        transcribeStatus = "Loading \(modelLabel) on Apple Metal…"
        log("Transcription: starting local whisper job for \(callerName) [lang=\(lang), model=\(modelLabel)]")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            defer {
                if let lp = localPath { Self.secureDeleteFile(at: lp) }
                if let rp = remotePath { Self.secureDeleteFile(at: rp) }
            }

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: helperPath)
            var args = ["--model", modelURL.path, "--lang", lang]
            if let lp = localPath, !lp.isEmpty { args += ["--local", lp] }
            if let rp = remotePath, !rp.isEmpty { args += ["--remote", rp] }
            if !prompt.isEmpty { args += ["--prompt", prompt] }
            proc.arguments = args

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            var segments: [TranscriptSegment] = []
            var durationMs = 0
            var elapsedMs = 0
            var helperError: String? = nil

            let parseLine: (String) -> Void = { line in
                guard let data = line.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let ev = obj["event"] as? String else { return }

                switch ev {
                case "loaded":
                    Task { @MainActor in self?.transcribeStatus = "Transcribing locally on Metal GPU…" }
                case "plan":
                    let total = obj["total"] as? Int ?? 0
                    durationMs = obj["duration_ms"] as? Int ?? 0
                    Task { @MainActor in
                        self?.transcribeStatus = total > 0 ? "Transcribing \(total) speech segments…" : "No speech detected"
                    }
                case "progress":
                    let done = obj["done"] as? Int ?? 0
                    let total = max(1, obj["total"] as? Int ?? 1)
                    let pct = min(0.98, 0.1 + 0.88 * (Double(done) / Double(total)))
                    Task { @MainActor in
                        self?.transcribeProgress = pct
                        self?.transcribeStatus = "Transcribing \(done)/\(total)…"
                    }
                case "segment":
                    let spkRaw = obj["speaker"] as? String ?? "you"
                    let spk: TranscriptSpeaker = (spkRaw == "remote") ? .remote : .you
                    let sMs = obj["start_ms"] as? Int ?? 0
                    let eMs = obj["end_ms"] as? Int ?? sMs
                    let lg = obj["lang"] as? String ?? "unknown"
                    let txt = (obj["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !txt.isEmpty {
                        segments.append(TranscriptSegment(speaker: spk, startMs: sMs, endMs: eMs, lang: lg, text: txt))
                    }
                case "done":
                    durationMs = obj["duration_ms"] as? Int ?? durationMs
                    elapsedMs = obj["elapsed_ms"] as? Int ?? 0
                case "error":
                    helperError = obj["message"] as? String ?? "Unknown whisper error"
                default:
                    break
                }
            }

            errPipe.fileHandleForReading.readabilityHandler = { h in
                let chunk = h.availableData
                guard !chunk.isEmpty, let s = String(data: chunk, encoding: .utf8) else { return }
                for l in s.split(separator: "\n") { log("whisper: \(l)") }
            }

            do {
                try proc.run()
                Task { @MainActor in self?.activeWhisperProc = proc }

                // Synchronously drain stdout until EOF so no final JSON line is ever missed or raced
                var outBuf = Data()
                let outHandle = outPipe.fileHandleForReading
                while true {
                    let chunk = outHandle.availableData
                    if chunk.isEmpty { break }
                    outBuf.append(chunk)
                    while let nl = outBuf.firstIndex(of: 0x0A) {
                        let lineData = outBuf.subdata(in: 0..<nl)
                        outBuf.removeSubrange(0...nl)
                        if let line = String(data: lineData, encoding: .utf8), !line.isEmpty {
                            parseLine(line)
                        }
                    }
                }
                if !outBuf.isEmpty, let rem = String(data: outBuf, encoding: .utf8) {
                    for l in rem.split(separator: "\n") { parseLine(String(l)) }
                }
                proc.waitUntilExit()
            } catch {
                helperError = "Failed to launch phoneheadset-whisper: \(error.localizedDescription)"
            }

            errPipe.fileHandleForReading.readabilityHandler = nil

            segments.sort { $0.startMs < $1.startMs }
            let langs = Array(Set(segments.map(\.lang).filter { !$0.isEmpty && $0 != "unknown" })).sorted()
            let transcript = CallTranscript(
                id: UUID(),
                createdAt: Date(),
                callerName: callerName,
                callerNumber: callerNumber,
                codec: codec,
                durationMs: durationMs,
                modelId: modelLabel,
                languages: langs,
                segments: segments
            )

            Task { @MainActor in
                guard let self = self else { return }
                self.activeWhisperProc = nil
                self.isTranscribing = false
                self.transcribeProgress = 0
                self.transcribeStatus = ""

                if let err = helperError {
                    log("Transcription error: \(err)")
                    self.onNotifyUser?("Transcription failed: \(err)")
                    return
                }

                if isMicTest {
                    self.lastMicTestTranscript = transcript
                }

                if self.vault.isConfigured && (!transcript.segments.isEmpty || !isMicTest) {
                    do {
                        try self.vault.sealAndSave(transcript)
                        self.sealedCount = self.vault.sealedFileCount()
                        if self.vaultUnlocked {
                            self.transcripts.insert(transcript, at: 0)
                            self.bumpAutoLockTimer()
                        }
                        let secStr = String(format: "%.1fs", Double(elapsedMs) / 1000.0)
                        log("Transcription: sealed encrypted transcript (\(transcript.segments.count) segments, \(secStr))")
                        self.onNotifyUser?(
                            transcript.segments.isEmpty
                                ? "Call saved (no speech detected)"
                                : "Saved encrypted transcript for \(callerName) (\(transcript.segments.count) lines)"
                        )
                    } catch {
                        log("Transcription: failed to seal transcript: \(error.localizedDescription)")
                        self.onNotifyUser?("Could not encrypt transcript: \(error.localizedDescription)")
                    }
                } else if isMicTest {
                    let preview = transcript.segments.map(\.text).joined(separator: " ")
                    self.onNotifyUser?(preview.isEmpty ? "Mic test finished (no speech detected)" : "Mic test transcribed (\(transcript.segments.count) lines)")
                }
            }
        }
    }

    func shutdown() {
        micTestTimer?.invalidate()
        micRecorder?.stop()
        if let p = activeWhisperProc, p.isRunning { p.terminate() }
        lockVault()
        cleanupOrphanedCaptures()
    }
}
