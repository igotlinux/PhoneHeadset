// TranscriptsWindow.swift — Minimal Black & White Encrypted Transcripts Vault & Local Whisper Studio

import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum VaultTheme {
    static let bg = Color.white
    static let surface = Color(red: 0.957, green: 0.957, blue: 0.965) // #F4F4F6
    static let surfaceHover = Color(red: 0.905, green: 0.905, blue: 0.922)
    static let ink = Color.black
    static let inkMuted = Color.black.opacity(0.58)
    static let inkSubtle = Color.black.opacity(0.40)
    static let border = Color.black.opacity(0.09)
    static let borderStrong = Color.black.opacity(0.20)
    static let accentRed = Color(red: 0.84, green: 0.16, blue: 0.16)
    static let accentGreen = Color(red: 0.08, green: 0.62, blue: 0.30)
}

struct TranscriptsVaultView: View {
    @ObservedObject var manager: LocalTranscriptionManager
    @ObservedObject var appState: AppState

    @State private var selectedId: UUID? = nil
    @State private var searchQuery = ""
    @State private var passphraseInput = ""
    @State private var confirmPassphraseInput = ""
    @State private var vaultErrorMessage: String? = nil

    @State private var showPassphraseSheet = false
    @State private var currentPassInput = ""
    @State private var newPassInput = ""
    @State private var newPassConfirmInput = ""
    @State private var passSheetError: String? = nil

    @State private var showWipeConfirm = false
    @State private var showModelDrawer = false
    @State private var copiedId: UUID? = nil

    private var filteredTranscripts: [CallTranscript] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return manager.transcripts }
        return manager.transcripts.filter { $0.searchableText.contains(q) }
    }

    private var selectedTranscript: CallTranscript? {
        if let id = selectedId, let match = filteredTranscripts.first(where: { $0.id == id }) {
            return match
        }
        return filteredTranscripts.first
    }

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider().opacity(0.6)

            if manager.isTranscribing || manager.isRecordingMicTest {
                activeJobBanner
                Divider().opacity(0.6)
            }

            if showModelDrawer {
                modelManagerPanel
                Divider().opacity(0.6)
            }

            if !manager.vaultConfigured {
                vaultSetupView
            } else if !manager.vaultUnlocked {
                vaultLockedView
            } else {
                unlockedSplitView
            }
        }
        .frame(minWidth: 740, minHeight: 520)
        .background(VaultTheme.bg)
        .environment(\.colorScheme, .light)
        .onAppear {
            manager.refreshState()
            if selectedId == nil { selectedId = manager.transcripts.first?.id }
        }
        .onChange(of: manager.transcripts) { items in
            if selectedId == nil || !items.contains(where: { $0.id == selectedId }) {
                selectedId = items.first?.id
            }
        }
        .sheet(isPresented: $showPassphraseSheet) {
            changePassphraseSheet
        }
        .alert("Permanently Delete All Transcripts?", isPresented: $showWipeConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Wipe Vault", role: .destructive) {
                manager.wipeVault()
                appState.syncCaptureArming()
                passphraseInput = ""
                confirmPassphraseInput = ""
                selectedId = nil
            }
        } message: {
            Text("This permanently deletes vault.json and all encrypted .phtx transcript files on disk. This cannot be undone.")
        }
    }

    // MARK: - Top Toolbar

    private var topToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: manager.vaultUnlocked ? "lock.open.fill" : "lock.shield.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(VaultTheme.ink)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Encrypted Transcripts")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(VaultTheme.ink)
                    Text(toolbarSubtitle)
                        .font(.system(size: 10.5))
                        .foregroundColor(VaultTheme.inkMuted)
                }
            }

            Spacer()

            // Model drawer toggle
            Button(action: { withAnimation(.easeOut(duration: 0.16)) { showModelDrawer.toggle() } }) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(manager.activeModelURL != nil ? VaultTheme.accentGreen : VaultTheme.accentRed)
                        .frame(width: 6, height: 6)
                    Text(manager.activeModelURL != nil ? "Models" : "Download Model")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundColor(VaultTheme.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(showModelDrawer ? VaultTheme.surfaceHover : VaultTheme.surface)
                .overlay(Capsule().stroke(VaultTheme.border, lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Quick 5s Local Mic Test (Marathi / Hindi / English)
            Button(action: {
                if manager.isRecordingMicTest {
                    manager.stopMicTestEarly()
                } else {
                    manager.startMicTest(durationSeconds: 6)
                }
            }) {
                HStack(spacing: 5) {
                    Image(systemName: manager.isRecordingMicTest ? "stop.circle.fill" : "mic.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text(manager.isRecordingMicTest ? "Stop (\(manager.micTestSecondsLeft)s)" : "Test Mic")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundColor(manager.isRecordingMicTest ? .white : VaultTheme.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(manager.isRecordingMicTest ? VaultTheme.accentRed : VaultTheme.surface)
                .overlay(Capsule().stroke(manager.isRecordingMicTest ? Color.clear : VaultTheme.border, lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(manager.isTranscribing || manager.activeModelURL == nil)
            .opacity((manager.isTranscribing || manager.activeModelURL == nil) ? 0.45 : 1.0)
            .help("Record a 6-second Mac mic clip to test Marathi / Hindi / English local transcription")

            if manager.vaultUnlocked {
                Button(action: {
                    currentPassInput = ""
                    newPassInput = ""
                    newPassConfirmInput = ""
                    passSheetError = nil
                    showPassphraseSheet = true
                }) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 11.5))
                        .foregroundColor(VaultTheme.ink)
                        .frame(width: 28, height: 28)
                        .background(VaultTheme.surface)
                        .overlay(Circle().stroke(VaultTheme.border, lineWidth: 1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Change vault passphrase")

                Button(action: {
                    manager.lockVault()
                    passphraseInput = ""
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Lock")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(VaultTheme.ink)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(VaultTheme.bg)
    }

    private var toolbarSubtitle: String {
        if !manager.vaultConfigured {
            return "100% local whisper.cpp · Curve25519 + AES-256-GCM"
        }
        if !manager.vaultUnlocked {
            return "\(manager.sealedCount) sealed \(manager.sealedCount == 1 ? "call" : "calls") · Locked"
        }
        return "\(manager.transcripts.count) \(manager.transcripts.count == 1 ? "transcript" : "transcripts") · Auto-locks in 10 min"
    }

    // MARK: - Active Transcription / Mic Test Progress Banner

    private var activeJobBanner: some View {
        HStack(spacing: 10) {
            if manager.isRecordingMicTest {
                Circle().fill(VaultTheme.accentRed).frame(width: 8, height: 8)
                Text("Speak Marathi, Hindi, or English into your Mac mic… (\(manager.micTestSecondsLeft)s remaining)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(VaultTheme.ink)
                Spacer()
                Button("Transcribe Now") { manager.stopMicTestEarly() }
                    .font(.system(size: 11.5, weight: .medium))
            } else {
                ProgressView()
                    .controlSize(.small)
                Text(manager.transcribeStatus.isEmpty ? "Transcribing locally…" : manager.transcribeStatus)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(VaultTheme.ink)
                Spacer()
                ProgressView(value: manager.transcribeProgress)
                    .frame(width: 140)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(VaultTheme.surface)
    }

    // MARK: - Local Whisper Model Manager Drawer

    private var modelManagerPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("LOCAL WHISPER MODELS (APPLE METAL GPU)")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(VaultTheme.inkSubtle)
                Spacer()
                Button("Import .bin…") { pickCustomModelFile() }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(VaultTheme.ink)
                    .buttonStyle(.plain)
            }

            if let custom = manager.customModelPath {
                HStack {
                    Image(systemName: "doc.fill").font(.system(size: 11))
                    Text("Custom model: \(URL(fileURLWithPath: custom).lastPathComponent)")
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    Button("Clear") { manager.clearCustomModel() }
                        .font(.system(size: 11))
                }
                .padding(8)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(VaultTheme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            ForEach(WhisperLanguageCatalog.models) { spec in
                let installed = manager.isModelInstalled(spec.id)
                let isSelected = (manager.customModelPath == nil && manager.selectedModelId == spec.id)
                let isDownloading = (manager.downloadingModelId == spec.id)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(spec.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(VaultTheme.ink)
                            Text(spec.badge)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(VaultTheme.inkMuted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white)
                                .clipShape(Capsule())
                            if installed && isSelected {
                                Text("Active")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(VaultTheme.ink)
                                    .clipShape(Capsule())
                            }
                        }
                        Text(spec.summary)
                            .font(.system(size: 11))
                            .foregroundColor(VaultTheme.inkMuted)
                    }

                    Spacer()

                    if isDownloading {
                        VStack(alignment: .trailing, spacing: 3) {
                            HStack(spacing: 8) {
                                ProgressView(value: manager.downloadProgress)
                                    .frame(width: 110)
                                Button("Cancel") { manager.cancelDownload() }
                                    .font(.system(size: 11))
                            }
                            Text(manager.downloadDetail)
                                .font(.system(size: 10))
                                .foregroundColor(VaultTheme.inkMuted)
                        }
                    } else if installed {
                        HStack(spacing: 6) {
                            if !isSelected {
                                Button("Use") {
                                    manager.clearCustomModel()
                                    manager.selectedModelId = spec.id
                                    appState.syncCaptureArming()
                                }
                                .font(.system(size: 11, weight: .medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(VaultTheme.ink)
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                                .buttonStyle(.plain)
                            }
                            Button(action: {
                                manager.deleteModel(spec)
                                appState.syncCaptureArming()
                            }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 11))
                                    .foregroundColor(VaultTheme.accentRed)
                                    .frame(width: 26, height: 26)
                                    .background(Color.white)
                                    .overlay(Circle().stroke(VaultTheme.border, lineWidth: 1))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .help("Delete model from disk")
                        }
                    } else {
                        Button("Download") { manager.downloadModel(spec) }
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(VaultTheme.ink)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                            .disabled(manager.downloadingModelId != nil)
                    }
                }
                .padding(10)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected && installed ? VaultTheme.ink : VaultTheme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text("Language:")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(VaultTheme.inkMuted)
                    Picker("", selection: $manager.languageMode) {
                        ForEach(WhisperLanguageMode.allCases) { m in
                            Text(m.title).tag(m)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 195)
                    .controlSize(.small)
                }

                HStack(spacing: 6) {
                    Text("Names hint:")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(VaultTheme.inkMuted)
                    TextField("Optional names or terms (e.g. Pune, Didi, Jira)", text: $manager.customPrompt)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                }
            }
        }
        .padding(14)
        .background(VaultTheme.surface)
    }

    // MARK: - Vault Setup Screen

    private var vaultSetupView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "lock.shield")
                .font(.system(size: 36, weight: .light))
                .foregroundColor(VaultTheme.ink)

            VStack(spacing: 6) {
                Text("Create Encrypted Transcript Vault")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(VaultTheme.ink)
                Text("Transcripts are sealed locally using Curve25519 + AES-256-GCM (PBKDF2-HMAC-SHA256, 600k iterations). Other apps and Spotlight cannot read them without your passphrase.")
                    .font(.system(size: 12))
                    .foregroundColor(VaultTheme.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 440)
            }

            VStack(spacing: 10) {
                SecureField("Vault Passphrase (min 6 characters)", text: $passphraseInput)
                    .textFieldStyle(.roundedBorder)
                SecureField("Confirm Passphrase", text: $confirmPassphraseInput)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { createVaultAction() }

                if let err = vaultErrorMessage {
                    Text(err)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(VaultTheme.accentRed)
                }

                Button(action: createVaultAction) {
                    Text("Create Encrypted Vault")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(VaultTheme.ink)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: 320)

            Text("Because your passphrase is never stored on disk, a forgotten passphrase cannot be recovered. New calls still seal automatically even while the vault is locked.")
                .font(.system(size: 10.5))
                .foregroundColor(VaultTheme.inkSubtle)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if let preview = manager.lastMicTestTranscript {
                micTestQuickPreviewCard(preview)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Vault Locked Screen

    private var vaultLockedView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 32, weight: .light))
                .foregroundColor(VaultTheme.ink)

            VStack(spacing: 5) {
                Text("Vault Locked")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(VaultTheme.ink)
                Text(manager.sealedCount == 0
                     ? "Enter your passphrase to view or manage encrypted call transcripts."
                     : "\(manager.sealedCount) encrypted \(manager.sealedCount == 1 ? "transcript" : "transcripts") sealed on disk. Enter your passphrase to decrypt.")
                    .font(.system(size: 12))
                    .foregroundColor(VaultTheme.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
            }

            VStack(spacing: 10) {
                SecureField("Enter Vault Passphrase", text: $passphraseInput)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { unlockVaultAction() }

                if let err = vaultErrorMessage {
                    Text(err)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(VaultTheme.accentRed)
                }

                Button(action: unlockVaultAction) {
                    Text("Unlock Vault")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(VaultTheme.ink)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button("Reset & Wipe Vault…") { showWipeConfirm = true }
                    .font(.system(size: 11))
                    .foregroundColor(VaultTheme.inkSubtle)
                    .buttonStyle(.plain)
                    .padding(.top, 4)
            }
            .frame(maxWidth: 300)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Unlocked Two-Pane Transcript Browser

    private var unlockedSplitView: some View {
        HStack(spacing: 0) {
            // Left Sidebar: Call List
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(VaultTheme.inkSubtle)
                    TextField("Search transcripts…", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !searchQuery.isEmpty {
                        Button(action: { searchQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(VaultTheme.inkSubtle)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(VaultTheme.surface)
                .clipShape(Capsule())
                .padding(.horizontal, 10)
                .padding(.top, 10)

                if filteredTranscripts.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "waveform")
                            .font(.system(size: 24, weight: .light))
                            .foregroundColor(VaultTheme.inkSubtle)
                        Text(manager.transcripts.isEmpty ? "No transcripts yet" : "No matching calls")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(VaultTheme.inkMuted)
                        if manager.transcripts.isEmpty {
                            Text(manager.activeModelURL == nil
                                 ? "Download a local model above, then tap Test Mic or place a call."
                                 : "Tap Test Mic above to test Marathi / Hindi / English right now, or enable transcription for calls.")
                                .font(.system(size: 11))
                                .foregroundColor(VaultTheme.inkSubtle)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }
                        Spacer()
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 4) {
                            ForEach(filteredTranscripts) { item in
                                let isSel = (selectedTranscript?.id == item.id)
                                Button(action: {
                                    selectedId = item.id
                                    manager.bumpAutoLockTimer()
                                }) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(item.callerName)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundColor(isSel ? .white : VaultTheme.ink)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(item.formattedDuration)
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundColor(isSel ? .white.opacity(0.8) : VaultTheme.inkMuted)
                                        }
                                        HStack(spacing: 5) {
                                            Text(formatRelativeDate(item.createdAt))
                                                .font(.system(size: 10.5))
                                                .foregroundColor(isSel ? .white.opacity(0.75) : VaultTheme.inkMuted)
                                            Spacer()
                                            ForEach(item.languages.prefix(3), id: \.self) { code in
                                                Text(code.uppercased())
                                                    .font(.system(size: 9, weight: .semibold))
                                                    .foregroundColor(isSel ? VaultTheme.ink : VaultTheme.inkMuted)
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 1)
                                                    .background(isSel ? Color.white : Color.white.opacity(0.9))
                                                    .clipShape(Capsule())
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(isSel ? VaultTheme.ink : VaultTheme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                    }
                }

                Divider().opacity(0.5)
                HStack {
                    Button("Wipe All") { showWipeConfirm = true }
                        .font(.system(size: 10.5))
                        .foregroundColor(VaultTheme.accentRed)
                        .buttonStyle(.plain)
                    Spacer()
                    Text("AES-256-GCM")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(VaultTheme.inkSubtle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }
            .frame(width: 245)

            Divider().opacity(0.6)

            // Right Detail Pane
            if let call = selectedTranscript {
                transcriptDetailPane(call)
            } else {
                VStack(spacing: 8) {
                    Text("Select a call transcript")
                        .font(.system(size: 13))
                        .foregroundColor(VaultTheme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func transcriptDetailPane(_ call: CallTranscript) -> some View {
        VStack(spacing: 0) {
            // Call Header + Export Actions
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(call.callerName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(VaultTheme.ink)
                    HStack(spacing: 6) {
                        Text(callDateString(call.createdAt))
                        Text("·")
                        Text(call.formattedDuration)
                        Text("·")
                        Text(call.codec)
                        if !call.languages.isEmpty {
                            Text("·")
                            Text(call.languages.map { WhisperLanguageCatalog.displayName(for: $0) }.joined(separator: ", "))
                        }
                    }
                    .font(.system(size: 11))
                    .foregroundColor(VaultTheme.inkMuted)
                }

                Spacer()

                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(call.exportMarkdown(), forType: .string)
                    copiedId = call.id
                    manager.bumpAutoLockTimer()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        if copiedId == call.id { copiedId = nil }
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: copiedId == call.id ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10.5))
                        Text(copiedId == call.id ? "Copied" : "Copy")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(VaultTheme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(VaultTheme.surface)
                    .overlay(Capsule().stroke(VaultTheme.border, lineWidth: 1))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Menu {
                    Button("Export Markdown (.md)…") { exportCall(call, format: .markdown) }
                    Button("Export Plain Text (.txt)…") { exportCall(call, format: .plainText) }
                    Button("Export JSON (.json)…") { exportCall(call, format: .json) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10.5))
                        Text("Export")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(VaultTheme.ink)
                    .clipShape(Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button(action: { manager.deleteTranscript(id: call.id) }) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                        .foregroundColor(VaultTheme.accentRed)
                        .frame(width: 26, height: 26)
                        .background(VaultTheme.surface)
                        .overlay(Circle().stroke(VaultTheme.border, lineWidth: 1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Delete this transcript")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider().opacity(0.5)

            // Dialogue Bubbles
            if call.segments.isEmpty {
                VStack(spacing: 6) {
                    Spacer()
                    Text("No speech detected in this recording.")
                        .font(.system(size: 13))
                        .foregroundColor(VaultTheme.inkMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(call.segments) { seg in
                            HStack(alignment: .top) {
                                if seg.speaker == .you { Spacer(minLength: 48) }

                                VStack(alignment: seg.speaker == .you ? .trailing : .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(call.speakerLabel(for: seg.speaker))
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(VaultTheme.inkMuted)
                                        Text(seg.formattedTimestamp)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(VaultTheme.inkSubtle)
                                        if !seg.lang.isEmpty && seg.lang != "unknown" {
                                            Text(seg.lang.uppercased())
                                                .font(.system(size: 9, weight: .semibold))
                                                .foregroundColor(VaultTheme.inkMuted)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(VaultTheme.surface)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Text(seg.text)
                                        .font(.system(size: 13))
                                        .foregroundColor(seg.speaker == .you ? .white : VaultTheme.ink)
                                        .textSelection(.enabled)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .background(seg.speaker == .you ? VaultTheme.ink : VaultTheme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }

                                if seg.speaker == .remote { Spacer(minLength: 48) }
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func micTestQuickPreviewCard(_ item: CallTranscript) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("LATEST MIC TEST (UNSAVED UNTIL VAULT CREATED)")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(VaultTheme.inkSubtle)
            if item.segments.isEmpty {
                Text("No speech detected.")
                    .font(.system(size: 12))
                    .foregroundColor(VaultTheme.inkMuted)
            } else {
                ForEach(item.segments) { seg in
                    Text("[\(seg.lang.uppercased())] \(seg.text)")
                        .font(.system(size: 12.5))
                        .foregroundColor(VaultTheme.ink)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: 440, alignment: .leading)
        .background(VaultTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Change Passphrase Sheet

    private var changePassphraseSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Change Vault Passphrase")
                .font(.system(size: 15, weight: .semibold))
            Text("Re-wraps your vault key without re-encrypting existing calls.")
                .font(.system(size: 11.5))
                .foregroundColor(VaultTheme.inkMuted)

            SecureField("Current Passphrase", text: $currentPassInput)
                .textFieldStyle(.roundedBorder)
            SecureField("New Passphrase (min 6 characters)", text: $newPassInput)
                .textFieldStyle(.roundedBorder)
            SecureField("Confirm New Passphrase", text: $newPassConfirmInput)
                .textFieldStyle(.roundedBorder)

            if let err = passSheetError {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundColor(VaultTheme.accentRed)
            }

            HStack {
                Spacer()
                Button("Cancel") { showPassphraseSheet = false }
                Button("Update") {
                    guard newPassInput == newPassConfirmInput else {
                        passSheetError = "New passphrases do not match."
                        return
                    }
                    do {
                        try manager.changePassphrase(current: currentPassInput, newPass: newPassInput)
                        showPassphraseSheet = false
                    } catch {
                        passSheetError = error.localizedDescription
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    // MARK: - Actions & Export

    private func createVaultAction() {
        vaultErrorMessage = nil
        guard passphraseInput.count >= 6 else {
            vaultErrorMessage = "Passphrase must be at least 6 characters."
            return
        }
        guard passphraseInput == confirmPassphraseInput else {
            vaultErrorMessage = "Passphrases do not match."
            return
        }
        do {
            try manager.setupVault(passphrase: passphraseInput)
            appState.syncCaptureArming()
            passphraseInput = ""
            confirmPassphraseInput = ""
        } catch {
            vaultErrorMessage = error.localizedDescription
        }
    }

    private func unlockVaultAction() {
        vaultErrorMessage = nil
        do {
            try manager.unlockVault(passphrase: passphraseInput)
            passphraseInput = ""
        } catch {
            vaultErrorMessage = error.localizedDescription
        }
    }

    private func pickCustomModelFile() {
        let panel = NSOpenPanel()
        panel.title = "Select whisper.cpp GGML Model (.bin)"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.data]
        if panel.runModal() == .OK, let url = panel.url {
            if manager.importLocalModel(from: url) {
                appState.syncCaptureArming()
            }
        }
    }

    private enum ExportFormat { case markdown, plainText, json }

    private func exportCall(_ call: CallTranscript, format: ExportFormat) {
        manager.bumpAutoLockTimer()
        let panel = NSSavePanel()
        let safeName = call.callerName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HHmm"
        let stamp = df.string(from: call.createdAt)
        let base = "Transcript-\(safeName.isEmpty ? "Call" : safeName)-\(stamp)"

        switch format {
        case .markdown:
            panel.nameFieldStringValue = "\(base).md"
            panel.allowedContentTypes = [.plainText]
        case .plainText:
            panel.nameFieldStringValue = "\(base).txt"
            panel.allowedContentTypes = [.plainText]
        case .json:
            panel.nameFieldStringValue = "\(base).json"
            panel.allowedContentTypes = [.json]
        }

        if panel.runModal() == .OK, let url = panel.url {
            do {
                switch format {
                case .markdown:
                    try call.exportMarkdown().write(to: url, atomically: true, encoding: .utf8)
                case .plainText:
                    try call.exportPlainText().write(to: url, atomically: true, encoding: .utf8)
                case .json:
                    if let data = call.exportJSON() {
                        try data.write(to: url, options: .atomic)
                    }
                }
                log("Transcription: exported \(url.lastPathComponent)")
            } catch {
                log("Transcription: export failed: \(error.localizedDescription)")
            }
        }
    }

    private func callDateString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df.string(from: date)
    }
}

// MARK: - Window Controller (Locks Vault on Close)

@MainActor
final class TranscriptsWindowController: NSObject, NSWindowDelegate {
    let window: NSWindow
    private let manager: LocalTranscriptionManager

    init(manager: LocalTranscriptionManager, appState: AppState) {
        self.manager = manager
        self.window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "Phone Headset — Encrypted Transcripts (Beta)"
        window.minSize = NSSize(width: 720, height: 500)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: TranscriptsVaultView(manager: manager, appState: appState))
        window.center()
    }

    func show() {
        manager.refreshState()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Auto-lock encrypted vault whenever the transcripts window is closed
        manager.lockVault()
    }
}
