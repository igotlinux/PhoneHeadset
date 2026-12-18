// UI.swift — Mac Phone-Style Popover (Contacts, Recents, Keypad, Audio) + Floating Call HUD

import AppKit
import SwiftUI

// MARK: - Formatting Helpers

func formatDuration(_ seconds: Int) -> String {
    let m = seconds / 60
    let s = seconds % 60
    return String(format: "%02d:%02d", m, s)
}

func formatRelativeDate(_ date: Date) -> String {
    let f = RelativeDateTimeFormatter()
    f.unitsStyle = .abbreviated
    return f.localizedString(for: date, relativeTo: Date())
}

// MARK: - Menu Bar Popover UI

enum PhoneTab: String, CaseIterable {
    case contacts = "Contacts"
    case recents = "Recents"
    case keypad = "Keypad"
    case audio = "Audio"
}

struct MenuPopoverView: View {
    @ObservedObject var state: AppState
    let onShowLog: () -> Void
    let onQuit: () -> Void

    @State private var tab: PhoneTab
    @State private var searchText = ""
    @State private var dialText = ""
    @State private var manualIP = ""

    init(state: AppState, initialTab: PhoneTab = .contacts, onShowLog: @escaping () -> Void, onQuit: @escaping () -> Void) {
        self.state = state
        self._tab = State(initialValue: initialTab)
        self.onShowLog = onShowLog
        self.onQuit = onQuit
    }

    var body: some View {
        VStack(spacing: 10) {
            headerSection

            if state.isRinging || state.isInCall {
                activeCallCard
            }

            // Segmented Tab Bar
            Picker("", selection: $tab) {
                ForEach(PhoneTab.allCases, id: \.self) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Tab Content
            Group {
                switch tab {
                case .contacts: contactsTab
                case .recents:  recentsTab
                case .keypad:   keypadTab
                case .audio:    audioTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let toast = state.toastMessage {
                Text(toast)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.16))
                    .cornerRadius(8)
            }

            footerSection
        }
        .padding(14)
        .frame(width: 360, height: 480)
        .background(.ultraThickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.18), lineWidth: 1)
        )
        .onChange(of: state.pendingSearchQuery) { _, newVal in
            if let q = newVal, !q.isEmpty {
                tab = .contacts
                searchText = q
                state.pendingSearchQuery = nil
            }
        }
    }

    // MARK: Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(state.isAnyConnected ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15))
                    .frame(width: 34, height: 34)
                Image(systemName: state.isInCall ? "phone.arrow.up.right.fill" :
                        state.isRinging ? "phone.badge.waveform.fill" :
                        state.activeStream != .none ? "headphones" : "iphone")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(state.isAnyConnected ? .green : .secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(state.displayPhoneName)
                    .font(.headline)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(state.isAnyConnected ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(state.connectionSummary)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Live stream pill
            if state.activeStream != .none {
                HStack(spacing: 4) {
                    Image(systemName: state.activeStream == .media ? "music.note" : "waveform")
                        .font(.caption2)
                    Text(state.activeStream == .media ? "Media" : "Call")
                        .font(.caption2.bold())
                }
                .foregroundColor(.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.15))
                .clipShape(Capsule())
            }
        }
    }

    // MARK: Active / Incoming Call Card

    private var activeCallCard: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.isRinging ? "INCOMING CALL" : "IN CALL • \(formatDuration(state.callElapsed))")
                        .font(.caption2.bold())
                        .foregroundColor(state.isRinging ? .green : .secondary)
                    Text(state.callerLabel)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let sub = state.callerSubLabel {
                        Text(sub)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                if state.activeStream == .callVoice {
                    Label("Voice on Mac", systemImage: "speaker.wave.2.fill")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.15))
                        .cornerRadius(6)
                }
            }

            HStack(spacing: 8) {
                if state.isRinging {
                    Button(action: { state.answerCall() }) {
                        Label("Answer", systemImage: "phone.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                Button(action: { state.declineOrHangUp() }) {
                    Label(state.isRinging ? "Decline" : "Hang Up", systemImage: "phone.down.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(10)
        .background(Color(NSColor.controlBackgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(state.isRinging ? Color.green.opacity(0.6) : Color.secondary.opacity(0.2), lineWidth: 1)
        )
        .cornerRadius(10)
    }

    // MARK: Tab 1 — Contacts

    private var filteredContacts: [PhoneContact] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return state.contacts }
        return state.contacts.filter {
            $0.name.lowercased().contains(q) || $0.number.lowercased().contains(q) || $0.digits.contains(q)
        }
    }

    private var contactsTab: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    TextField("Search \(state.contacts.count) contacts…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.subheadline)
                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)

                Button(action: { state.syncPhoneDirectory(force: true) }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(state.isSyncingContacts || !state.adbStatus.isConnected)
                .help("Sync contacts from phone")
            }

            if state.isSyncingContacts && state.contacts.isEmpty {
                VStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Syncing contacts from phone…")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredContacts.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.title2)
                        .foregroundColor(.secondary)
                    Text(state.contacts.isEmpty ? "No contacts loaded yet" : "No matching contacts")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if state.contacts.isEmpty && state.adbStatus.isConnected {
                        Button("Sync Now") { state.syncPhoneDirectory(force: true) }
                            .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(filteredContacts) { c in
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor.opacity(0.16))
                                        .frame(width: 30, height: 30)
                                    Text(c.initials)
                                        .font(.caption2.bold())
                                        .foregroundColor(.accentColor)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.name)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                    Text(c.number)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(action: { state.dial(c.number, displayName: c.name) }) {
                                    Image(systemName: "phone.fill")
                                        .font(.caption)
                                        .foregroundColor(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Color.green)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Call \(c.name)")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
                            .cornerRadius(8)
                        }
                    }
                }
            }
        }
    }

    // MARK: Tab 2 — Recents

    private var recentsTab: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Recent Calls")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: { state.syncPhoneDirectory(force: true) }) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.caption2)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(state.isSyncingContacts || !state.adbStatus.isConnected)
            }

            if state.recents.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.title2)
                        .foregroundColor(.secondary)
                    Text("No recent calls loaded")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(state.recents) { r in
                            let displayName = r.name ?? state.resolveContact(for: r.number)?.name ?? r.number
                            HStack(spacing: 10) {
                                Image(systemName: recentIcon(r.type))
                                    .font(.caption.bold())
                                    .foregroundColor(r.type == 3 || r.type == 5 ? .red : (r.type == 2 ? .blue : .green))
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(displayName)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(r.type == 3 ? .red : .primary)
                                        .lineLimit(1)
                                    Text("\(r.number) • \(formatRelativeDate(r.date))")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(action: { state.dial(r.number, displayName: displayName) }) {
                                    Image(systemName: "phone.fill")
                                        .font(.caption)
                                        .foregroundColor(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Color.green)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Call \(displayName)")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
                            .cornerRadius(8)
                        }
                    }
                }
            }
        }
    }

    private func recentIcon(_ type: Int) -> String {
        switch type {
        case 2: return "phone.arrow.up.right"
        case 3: return "phone.arrow.down.left"
        case 5: return "phone.down"
        default: return "phone.arrow.down.left"
        }
    }

    // MARK: Tab 3 — Keypad

    private let keypadRows: [[(String, String)]] = [
        [("1", ""), ("2", "ABC"), ("3", "DEF")],
        [("4", "GHI"), ("5", "JKL"), ("6", "MNO")],
        [("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")],
        [("*", ""), ("0", "+"), ("#", "")]
    ]

    private var keypadTab: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                HStack {
                    TextField("Enter number", text: $dialText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .onSubmit { triggerDial() }
                    if !dialText.isEmpty {
                        Button(action: { dialText.removeLast() }) {
                            Image(systemName: "delete.left.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)

                if let match = state.resolveContact(for: dialText) {
                    Text(match.name)
                        .font(.caption.weight(.medium))
                        .foregroundColor(.green)
                }
            }

            VStack(spacing: 6) {
                ForEach(0..<keypadRows.count, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(keypadRows[row], id: \.0) { key in
                            Button(action: { dialText.append(key.0) }) {
                                VStack(spacing: 0) {
                                    Text(key.0)
                                        .font(.system(size: 16, weight: .semibold))
                                    if !key.1.isEmpty {
                                        Text(key.1)
                                            .font(.system(size: 8, weight: .medium))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .frame(width: 78, height: 42)
                                .background(Color(NSColor.controlBackgroundColor))
                                .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Button(action: triggerDial) {
                Label("Call", systemImage: "phone.fill")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                    .frame(width: 140, height: 34)
                    .background(dialText.trimmingCharacters(in: .whitespaces).isEmpty ? Color.green.opacity(0.4) : Color.green)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(dialText.trimmingCharacters(in: .whitespaces).isEmpty || !state.isAnyConnected)
            .padding(.top, 2)
        }
    }

    private func triggerDial() {
        let n = dialText.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        state.dial(n)
        dialText = ""
    }

    // MARK: Tab 4 — Audio & Connections

    private var audioTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("AUDIO ON MAC")
                    .font(.caption2.bold())
                    .foregroundColor(.secondary)

                VStack(spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Play phone media on Mac")
                                .font(.subheadline.weight(.medium))
                            Text(mediaSubtitle)
                                .font(.caption2)
                                .foregroundColor(state.activeStream == .media ? .green : .secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $state.mediaEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Play caller's voice on Mac")
                                .font(.subheadline.weight(.medium))
                            Text(callVoiceSubtitle)
                                .font(.caption2)
                                .foregroundColor(state.activeStream == .callVoice ? .green : .secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $state.callVoiceEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Quiet phone during calls")
                                .font(.subheadline.weight(.medium))
                            Text("Lowers phone earpiece to min, restores after call")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $state.quietPhoneDuringCalls)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }

                    Divider()

                    HStack {
                        Text("Ringtone")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Picker("", selection: $state.selectedRingtone) {
                            ForEach(AppState.availableRingtones, id: \.file) { r in
                                Text(r.name).tag(r.file)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 118)
                        .controlSize(.small)

                        Button(action: { state.toggleRingtonePreview() }) {
                            Image(systemName: state.isPreviewingRingtone ? "stop.fill" : "play.fill")
                                .font(.caption2)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(state.isPreviewingRingtone ? "Stop preview" : "Preview ringtone")
                    }
                }
                .padding(10)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)

                HStack {
                    Text("DISCOVERED DEVICES")
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                    Spacer()
                    if state.discoveredDevices.contains(where: { $0.transport == .usb && $0.isConnected }) {
                        Button(state.isSwitchingWifi ? "…" : "USB → Wi-Fi") {
                            state.switchToWifi()
                        }
                        .controlSize(.mini)
                        .disabled(state.isSwitchingWifi)
                    }
                    Button(action: { state.refreshDevices() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption2)
                    }
                    .buttonStyle(.borderless)
                    .help("Scan for USB & Wi-Fi devices")
                }

                VStack(spacing: 6) {
                    if state.discoveredDevices.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "wifi.slash")
                                .foregroundColor(.secondary)
                                .font(.caption)
                            Text("No phones found yet. Plug in USB or enable Wireless debugging on same Wi-Fi.")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                    } else {
                        ForEach(state.discoveredDevices) { dev in
                            let isActive = (state.adbStatus.serial == dev.address && dev.isConnected)
                            let isBusy = (state.connectingAddress == dev.address)
                            HStack(spacing: 8) {
                                Image(systemName: dev.transport == .usb ? "cable.connector" :
                                        (dev.transport == .mdns ? "antenna.radiowaves.left.and.right" : "wifi"))
                                    .foregroundColor(isActive ? .green : (dev.isConnected ? .blue : .secondary))
                                    .frame(width: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 4) {
                                        Text(isActive ? state.displayPhoneName : dev.label)
                                            .font(.caption.weight(.medium))
                                            .lineLimit(1)
                                        if dev.transport == .mdns {
                                            Text("Nearby")
                                                .font(.system(size: 9, weight: .semibold))
                                                .foregroundColor(.blue)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Color.blue.opacity(0.15))
                                                .cornerRadius(4)
                                        }
                                    }
                                    Text(dev.address + (dev.isOffline ? " • offline" : ""))
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if isActive {
                                    HStack(spacing: 4) {
                                        Text("Active")
                                            .font(.caption2.bold())
                                            .foregroundColor(.green)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.15))
                                            .cornerRadius(5)
                                        if dev.transport == .wifi {
                                            Button(action: { state.disconnectDevice(dev) }) {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundColor(.secondary)
                                                    .font(.caption)
                                            }
                                            .buttonStyle(.plain)
                                            .help("Disconnect")
                                        }
                                    }
                                } else {
                                    Button(isBusy ? "…" : (dev.isConnected ? "Use" : "Connect")) {
                                        state.connectToDevice(dev)
                                    }
                                    .controlSize(.small)
                                    .disabled(isBusy)
                                }
                            }
                            if dev.id != state.discoveredDevices.last?.id {
                                Divider()
                            }
                        }
                    }

                    Divider()

                    HStack(spacing: 6) {
                        TextField("IP:port (e.g. 192.168.1.42:5555)", text: $manualIP)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                            .onSubmit { triggerManualConnect() }
                        Button(state.connectingAddress != nil ? "…" : "Connect") {
                            triggerManualConnect()
                        }
                        .controlSize(.small)
                        .disabled(manualIP.trimmingCharacters(in: .whitespaces).isEmpty || state.connectingAddress != nil)
                    }
                }
                .padding(10)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)
            }
        }
    }

    private func triggerManualConnect() {
        let addr = manualIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !addr.isEmpty else { return }
        state.connectAddress(addr)
        manualIP = ""
    }

    private var mediaSubtitle: String {
        if !state.mediaEnabled { return "Off" }
        if !state.adbStatus.isConnected { return "Waiting for phone (Wi-Fi or USB)" }
        if state.activeStream == .media { return "● Streaming now" }
        if state.activeStream == .callVoice { return "Paused for active call (auto-resumes)" }
        return "Starting…"
    }

    private var callVoiceSubtitle: String {
        if !state.callVoiceEnabled { return "Off" }
        if !state.adbStatus.isConnected { return "Waiting for phone (Wi-Fi or USB)" }
        if state.activeStream == .callVoice { return "● Streaming caller voice now" }
        return "Ready — auto-switches during calls"
    }

    // MARK: Footer

    private var footerSection: some View {
        HStack {
            Button("Test Call Popup") { state.previewIncomingCall() }
                .buttonStyle(.link)
                .font(.caption)
            Spacer()
            Button("Log…", action: onShowLog)
                .buttonStyle(.link)
                .font(.caption)
            Text("•").foregroundColor(.secondary).font(.caption)
            Button("Quit", action: onQuit)
                .buttonStyle(.link)
                .font(.caption)
                .foregroundColor(.red)
        }
    }
}

// MARK: - Floating Top-Right Call HUD (Incoming & Active Call Banner)

struct FloatingCallBannerView: View {
    @ObservedObject var state: AppState
    let onDismiss: () -> Void
    @State private var pulse = false
    @State private var isHovering = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(pulse ? 0.35 : 0.18))
                        .frame(width: 44, height: 44)
                        .scaleEffect(state.isRinging && pulse ? 1.12 : 1.0)
                        .animation(state.isRinging ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default, value: pulse)
                    Image(systemName: state.isRinging ? "phone.arrow.down.left.fill" : "phone.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.green)
                }
                .onAppear { pulse = true }

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.isRinging ? "Incoming Call • \(state.displayPhoneName)" : "In Call • \(formatDuration(state.callElapsed))")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(state.isRinging ? .green : .secondary)
                    Text(state.callerLabel)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    if let sub = state.callerSubLabel {
                        Text(sub)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    } else if state.isInCall {
                        Text(state.activeStream == .callVoice ? "Caller voice playing on Mac" : "Audio on phone")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    if state.isRinging {
                        Button(action: { state.declineOrHangUp() }) {
                            Image(systemName: "phone.down.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.red)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Decline")

                        Button(action: { state.answerCall() }) {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.green)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Answer")
                    } else {
                        Button(action: { state.declineOrHangUp() }) {
                            Label("End", systemImage: "phone.down.fill")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(width: 356, height: 78)
            .background(.ultraThickMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.18), lineWidth: 1)
            )
            .padding(.top, 7)
            .padding(.leading, 7)

            // Small macOS-style hover dismiss button on top-left corner
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.primary.opacity(0.85))
                    .frame(width: 20, height: 20)
                    .background(.regularMaterial)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.primary.opacity(0.22), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .opacity(isHovering ? 1 : 0)
            .scaleEffect(isHovering ? 1 : 0.85)
            .animation(.easeOut(duration: 0.14), value: isHovering)
            .help("Hide popup")
        }
        .frame(width: 363, height: 85, alignment: .topLeading)
        .onHover { isHovering = $0 }
    }
}

@MainActor
final class FloatingCallHUD {
    private var panel: NSPanel?
    private var dismissed = false
    private var wasActive = false

    func update(state: AppState) {
        let shouldShow = state.isRinging || state.isInCall
        if !shouldShow {
            dismissed = false
            wasActive = false
            hide()
            return
        }
        // Reset dismissal when a brand-new call begins
        if !wasActive {
            dismissed = false
            wasActive = true
        }
        if !dismissed {
            show(state: state)
        }
    }

    private func dismiss(state: AppState) {
        dismissed = true
        state.dismissPopup()
        hide()
    }

    private func show(state: AppState) {
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 363, height: 85),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .statusBar
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.isMovableByWindowBackground = true
            p.contentView = NSHostingView(rootView: FloatingCallBannerView(state: state, onDismiss: { [weak self] in
                self?.dismiss(state: state)
            }))
            panel = p
        }
        if let screen = NSScreen.main, let p = panel {
            let vf = screen.visibleFrame
            let x = vf.maxX - p.frame.width - 12
            let y = vf.maxY - p.frame.height - 8
            p.setFrameOrigin(NSPoint(x: x, y: y))
            p.orderFrontRegardless()
        }
    }

    private func hide() {
        panel?.orderOut(nil)
    }
}

// MARK: - Anchored Menu Panel (replaces buggy NSPopover on notched MacBooks)

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MenuPanelController {
    private let panel: KeyablePanel
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?

    var isShown: Bool { panel.isVisible }

    init(rootView: MenuPopoverView) {
        panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 480),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.contentView = NSHostingView(rootView: rootView)
    }

    func toggle(relativeTo button: NSStatusBarButton) {
        if isShown {
            close()
        } else {
            show(relativeTo: button)
        }
    }

    func show(relativeTo button: NSStatusBarButton) {
        let screen = button.window?.screen ?? NSScreen.main
        if let vf = screen?.visibleFrame {
            let panelW = panel.frame.width
            let panelH = panel.frame.height
            let btnMidX = button.window?.frame.midX ?? (vf.maxX - panelW / 2 - 12)
            // Center directly under the menu bar icon, clamped cleanly inside visibleFrame (below menu bar & notch)
            let x = min(max(btnMidX - panelW / 2, vf.minX + 8), vf.maxX - panelW - 8)
            let y = vf.maxY - panelH - 4
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        removeMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                Task { @MainActor in self?.close() }
                return nil
            }
            return event
        }
    }

    func close() {
        panel.orderOut(nil)
        removeMonitors()
    }

    private func removeMonitors() {
        if let m = globalClickMonitor { NSEvent.removeMonitor(m); globalClickMonitor = nil }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m); localKeyMonitor = nil }
    }
}

// MARK: - Log Window

final class LogWindow {
    let window: NSWindow
    let textView: NSTextView

    init() {
        let scroll = NSTextView.scrollableTextView()
        textView = scroll.documentView as! NSTextView
        textView.isEditable = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.string = AppLog.shared.lines.joined(separator: "\n")
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 380),
                          styleMask: [.titled, .closable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Phone Headset – Log"
        window.contentView = scroll
        window.isReleasedWhenClosed = false
        window.center()
    }

    func append(_ line: String) {
        textView.string += (textView.string.isEmpty ? "" : "\n") + line
        textView.scrollToEndOfDocument(nil)
    }
}
