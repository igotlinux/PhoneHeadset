// UI.swift — Minimal Black & White Editorial macOS Phone Panel + Floating Call HUD (matches website)

import AppKit
import SwiftUI

// MARK: - Design Tokens (Matches PhoneHeadset Website)

private enum Theme {
    static let bg = Color.white
    static let surface = Color(red: 0.957, green: 0.957, blue: 0.965) // #F4F4F6
    static let ink = Color.black
    static let inkMuted = Color.black.opacity(0.55)
    static let inkSubtle = Color.black.opacity(0.38)
    static let border = Color.black.opacity(0.09)
    static let borderStrong = Color.black.opacity(0.22)
    static let callGreen = Color(red: 0.08, green: 0.68, blue: 0.32)
    static let callRed = Color(red: 0.86, green: 0.18, blue: 0.18)
}

// MARK: - Brand Mark (Two rotated rounded bars at -35deg, matching website navbar)

private struct BrandMark: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                .fill(Theme.ink)
                .frame(width: size * 0.42, height: size * 0.15)
                .rotationEffect(.degrees(-35))
                .offset(x: -size * 0.12, y: -size * 0.04)
            RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                .fill(Theme.ink)
                .frame(width: size * 0.42, height: size * 0.15)
                .rotationEffect(.degrees(-35))
                .offset(x: size * 0.12, y: size * 0.10)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Minimal Pill Toggle (Matches B&W Aesthetic)

private struct MinimalToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button(action: { withAnimation(.easeOut(duration: 0.16)) { isOn.toggle() } }) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Theme.ink : Color.black.opacity(0.14))
                    .frame(width: 34, height: 20)
                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .padding(3)
            }
        }
        .buttonStyle(.plain)
    }
}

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

// MARK: - Menu Bar Panel UI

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

    init(state: AppState, initialTab: PhoneTab = .contacts, initialDial: String = "", onShowLog: @escaping () -> Void, onQuit: @escaping () -> Void) {
        self.state = state
        self._tab = State(initialValue: initialTab)
        self._dialText = State(initialValue: initialDial)
        self.onShowLog = onShowLog
        self.onQuit = onQuit
    }

    var body: some View {
        VStack(spacing: 12) {
            headerSection

            if state.isRinging || state.isInCall {
                activeCallCard
            }

            // Custom minimal pill tab bar
            HStack(spacing: 3) {
                ForEach(PhoneTab.allCases, id: \.self) { t in
                    let selected = (tab == t)
                    Button(action: { withAnimation(.easeOut(duration: 0.15)) { tab = t } }) {
                        Text(t.rawValue)
                            .font(.system(size: 11.5, weight: selected ? .medium : .regular))
                            .foregroundColor(selected ? .white : Theme.inkMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(selected ? Theme.ink : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Theme.surface)
            .clipShape(Capsule())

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
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            footerSection
        }
        .padding(16)
        .frame(width: 360, height: 488)
        .background(Theme.bg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.borderStrong, lineWidth: 1)
        )
        .environment(\.colorScheme, .light)
        .onReceive(state.$pendingSearchQuery) { newVal in
            if let q = newVal, !q.isEmpty {
                tab = .contacts
                searchText = q
                state.pendingSearchQuery = nil
            }
        }
    }

    // MARK: Header

    private var headerSection: some View {
        HStack(spacing: 8) {
            BrandMark(size: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(state.displayPhoneName)
                    .font(.system(size: 14.5, weight: .medium))
                    .tracking(-0.3)
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(state.isAnyConnected ? Theme.ink : Theme.inkSubtle)
                        .frame(width: 6, height: 6)
                    Text(state.connectionSummary)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.inkMuted)
                        .lineLimit(1)
                }
            }

            Spacer()

            // Status pill (black when streaming, light gray when idle)
            HStack(spacing: 5) {
                Circle()
                    .fill(state.activeStream != .none ? Color.white : Theme.inkSubtle)
                    .frame(width: 5, height: 5)
                Text(state.activeStream == .media ? "Media" :
                     state.activeStream == .callVoice ? "Call Audio" : "Idle")
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundColor(state.activeStream != .none ? .white : Theme.inkMuted)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(state.activeStream != .none ? Theme.ink : Theme.surface)
            .clipShape(Capsule())
        }
    }

    // MARK: Active / Incoming Call Card

    private var activeCallCard: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.isRinging ? "INCOMING CALL" : "IN CALL • \(formatDuration(state.callElapsed))")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundColor(Theme.inkMuted)
                    Text(state.callerLabel)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    if let sub = state.callerSubLabel {
                        Text(sub)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.inkMuted)
                    }
                }
                Spacer()
                if state.activeStream == .callVoice {
                    Text("On Mac")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.ink)
                        .clipShape(Capsule())
                }
            }

            HStack(spacing: 8) {
                if state.isRinging {
                    Button(action: { state.answerCall() }) {
                        Label("Answer", systemImage: "phone.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(Theme.callGreen)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Button(action: { state.declineOrHangUp() }) {
                    Label(state.isRinging ? "Decline" : "Hang Up", systemImage: "phone.down.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(Theme.callRed)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(Theme.inkSubtle)
                        .font(.system(size: 11.5))
                    TextField("Search \(state.contacts.count) contacts…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.ink)
                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Theme.inkSubtle)
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.surface)
                .clipShape(Capsule())

                Button(action: { state.syncPhoneDirectory(force: true) }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .frame(width: 28, height: 28)
                        .background(Theme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(state.isSyncingContacts || !state.adbStatus.isConnected)
                .help("Sync contacts from phone")
            }

            if state.isSyncingContacts && state.contacts.isEmpty {
                VStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Syncing contacts…")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredContacts.isEmpty {
                VStack(spacing: 8) {
                    Text(state.contacts.isEmpty ? "No contacts loaded yet" : "No matching contacts")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.inkMuted)
                    if state.contacts.isEmpty && state.adbStatus.isConnected {
                        Button("Sync Now") { state.syncPhoneDirectory(force: true) }
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Theme.ink)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredContacts) { c in
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(Color.white)
                                        .frame(width: 30, height: 30)
                                        .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                                    Text(c.initials)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(Theme.ink)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(Theme.ink)
                                        .lineLimit(1)
                                    Text(c.number)
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.inkMuted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(action: { state.dial(c.number, displayName: c.name) }) {
                                    Image(systemName: "phone.fill")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Theme.ink)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Call \(c.name)")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                Text("RECENT CALLS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)
                Spacer()
                Button(action: { state.syncPhoneDirectory(force: true) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise").font(.system(size: 10))
                        Text("Refresh").font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.surface)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(state.isSyncingContacts || !state.adbStatus.isConnected)
            }

            if state.recents.isEmpty {
                VStack(spacing: 6) {
                    Text("No recent calls loaded")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(state.recents) { r in
                            let displayName = r.name ?? state.resolveContact(for: r.number)?.name ?? r.number
                            HStack(spacing: 10) {
                                Image(systemName: recentIcon(r.type))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(r.type == 3 || r.type == 5 ? Theme.callRed : Theme.inkMuted)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(displayName)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(r.type == 3 ? Theme.callRed : Theme.ink)
                                        .lineLimit(1)
                                    Text("\(r.number) • \(formatRelativeDate(r.date))")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.inkMuted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button(action: { state.dial(r.number, displayName: displayName) }) {
                                    Image(systemName: "phone.fill")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Theme.ink)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Call \(displayName)")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func recentIcon(_ type: Int) -> String {
        switch type {
        case 2: return "arrow.up.right"
        case 3: return "arrow.down.left"
        case 5: return "xmark"
        default: return "arrow.down.left"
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
            VStack(spacing: 3) {
                HStack {
                    TextField("Enter number", text: $dialText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 22, weight: .light))
                        .tracking(-0.5)
                        .foregroundColor(Theme.ink)
                        .multilineTextAlignment(.center)
                        .onSubmit { triggerDial() }
                    if !dialText.isEmpty {
                        Button(action: { dialText.removeLast() }) {
                            Image(systemName: "delete.left")
                                .font(.system(size: 13))
                                .foregroundColor(Theme.inkMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if let match = state.resolveContact(for: dialText) {
                    Text(match.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Theme.ink)
                }
            }

            VStack(spacing: 6) {
                ForEach(0..<keypadRows.count, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(keypadRows[row], id: \.0) { key in
                            Button(action: { dialText.append(key.0) }) {
                                VStack(spacing: 0) {
                                    Text(key.0)
                                        .font(.system(size: 16, weight: .regular))
                                        .foregroundColor(Theme.ink)
                                    if !key.1.isEmpty {
                                        Text(key.1)
                                            .font(.system(size: 8, weight: .medium))
                                            .tracking(0.6)
                                            .foregroundColor(Theme.inkSubtle)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(Theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Button(action: triggerDial) {
                HStack(spacing: 7) {
                    Image(systemName: "phone.fill").font(.system(size: 12))
                    Text("Call").font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(.white)
                .frame(width: 150, height: 34)
                .background(dialText.trimmingCharacters(in: .whitespaces).isEmpty ? Color.black.opacity(0.25) : Theme.ink)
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

    // MARK: Tab 4 — Audio & Discovered Devices

    private var audioTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("AUDIO ROUTING")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Play phone media on Mac")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text(mediaSubtitle)
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.inkMuted)
                        }
                        Spacer()
                        MinimalToggle(isOn: $state.mediaEnabled)
                    }

                    Divider().opacity(0.45)

                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Play caller's voice on Mac")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text(callVoiceSubtitle)
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.inkMuted)
                        }
                        Spacer()
                        MinimalToggle(isOn: $state.callVoiceEnabled)
                    }

                    Divider().opacity(0.45)

                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Quiet phone during calls")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text("Lowers earpiece to min, restores after")
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.inkMuted)
                        }
                        Spacer()
                        MinimalToggle(isOn: $state.quietPhoneDuringCalls)
                    }

                    Divider().opacity(0.45)

                    HStack {
                        Text("Ringtone")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(Theme.ink)
                        Spacer()
                        Picker("", selection: $state.selectedRingtone) {
                            ForEach(AppState.availableRingtones, id: \.file) { r in
                                Text(r.name).tag(r.file)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 112)
                        .controlSize(.small)

                        Button(action: { state.toggleRingtonePreview() }) {
                            Image(systemName: state.isPreviewingRingtone ? "stop.fill" : "play.fill")
                                .font(.system(size: 9.5))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Theme.ink)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(state.isPreviewingRingtone ? "Stop preview" : "Preview ringtone")
                    }
                }
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack {
                    Text("DISCOVERED DEVICES")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundColor(Theme.inkSubtle)
                    Spacer()
                    if state.discoveredDevices.contains(where: { $0.transport == .usb && $0.isConnected }) {
                        Button(state.isSwitchingWifi ? "…" : "USB → Wi-Fi") {
                            state.switchToWifi()
                        }
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Theme.ink)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                        .disabled(state.isSwitchingWifi)
                    }
                    Button(action: { state.refreshDevices() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Theme.inkMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Scan for USB & Wi-Fi devices")
                }

                VStack(spacing: 8) {
                    if state.discoveredDevices.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "wifi.slash")
                                .foregroundColor(Theme.inkSubtle)
                                .font(.system(size: 11.5))
                            Text("No phones found yet. Plug in USB or enable Wireless debugging on same Wi-Fi.")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.inkMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(state.discoveredDevices) { dev in
                            let isActive = (state.adbStatus.serial == dev.address && dev.isConnected)
                            let isBusy = (state.connectingAddress == dev.address)
                            HStack(spacing: 8) {
                                Image(systemName: dev.transport == .usb ? "cable.connector" :
                                        (dev.transport == .mdns ? "antenna.radiowaves.left.and.right" : "wifi"))
                                    .foregroundColor(isActive ? Theme.ink : Theme.inkMuted)
                                    .font(.system(size: 12))
                                    .frame(width: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 5) {
                                        Text(isActive ? state.displayPhoneName : dev.label)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Theme.ink)
                                            .lineLimit(1)
                                        if dev.transport == .mdns {
                                            Text("Nearby")
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundColor(Theme.inkMuted)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(Color.white)
                                                .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(dev.address + (dev.isOffline ? " • offline" : ""))
                                        .font(.system(size: 10.5))
                                        .foregroundColor(Theme.inkMuted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if isActive {
                                    HStack(spacing: 5) {
                                        Text("Active")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Theme.ink)
                                            .clipShape(Capsule())
                                        if dev.transport == .wifi {
                                            Button(action: { state.disconnectDevice(dev) }) {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundColor(Theme.inkMuted)
                                                    .frame(width: 20, height: 20)
                                                    .background(Color.white)
                                                    .clipShape(Circle())
                                            }
                                            .buttonStyle(.plain)
                                            .help("Disconnect")
                                        }
                                    }
                                } else {
                                    Button(isBusy ? "…" : (dev.isConnected ? "Use" : "Connect")) {
                                        state.connectToDevice(dev)
                                    }
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(Theme.ink)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.white)
                                    .overlay(Capsule().stroke(Theme.borderStrong, lineWidth: 1))
                                    .clipShape(Capsule())
                                    .buttonStyle(.plain)
                                    .disabled(isBusy)
                                }
                            }
                            if dev.id != state.discoveredDevices.last?.id {
                                Divider().opacity(0.45)
                            }
                        }
                    }

                    Divider().opacity(0.45)

                    HStack(spacing: 6) {
                        TextField("IP:port (e.g. 192.168.1.42:5555)", text: $manualIP)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                            .onSubmit { triggerManualConnect() }
                        Button(state.connectingAddress != nil ? "…" : "Connect") {
                            triggerManualConnect()
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(manualIP.trimmingCharacters(in: .whitespaces).isEmpty ? Color.black.opacity(0.25) : Theme.ink)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                        .disabled(manualIP.trimmingCharacters(in: .whitespaces).isEmpty || state.connectingAddress != nil)
                    }
                }
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        if !state.adbStatus.isConnected { return "Waiting for phone" }
        if state.activeStream == .media { return "Streaming now" }
        if state.activeStream == .callVoice { return "Paused during call" }
        return "Starting…"
    }

    private var callVoiceSubtitle: String {
        if !state.callVoiceEnabled { return "Off" }
        if !state.adbStatus.isConnected { return "Waiting for phone" }
        if state.activeStream == .callVoice { return "Streaming caller voice" }
        return "Auto-switches during calls"
    }

    // MARK: Footer

    private var footerSection: some View {
        HStack {
            Button(action: { state.previewIncomingCall() }) {
                Text("Test Call Popup")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.inkMuted)
            }
            .buttonStyle(.plain)
            Spacer()
            Button(action: onShowLog) {
                Text("Log")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.inkMuted)
            }
            .buttonStyle(.plain)
            Text("·").foregroundColor(Theme.inkSubtle).font(.caption)
            Button(action: onQuit) {
                Text("Quit")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.ink)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 2)
    }
}

// MARK: - Floating Top-Right Call HUD (Minimal B&W Card + Hover Dismiss)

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
                        .fill(Theme.surface)
                        .frame(width: 42, height: 42)
                        .scaleEffect(state.isRinging && pulse ? 1.08 : 1.0)
                        .animation(state.isRinging ? .easeInOut(duration: 0.75).repeatForever(autoreverses: true) : .default, value: pulse)
                    Image(systemName: state.isRinging ? "phone.arrow.down.left.fill" : "phone.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.ink)
                }
                .onAppear { pulse = true }

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.isRinging ? "Incoming Call · \(state.displayPhoneName)" : "In Call · \(formatDuration(state.callElapsed))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Theme.inkMuted)
                    Text(state.callerLabel)
                        .font(.system(size: 15, weight: .medium))
                        .tracking(-0.3)
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    if let sub = state.callerSubLabel {
                        Text(sub)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.inkMuted)
                            .lineLimit(1)
                    } else if state.isInCall {
                        Text(state.activeStream == .callVoice ? "Caller voice on Mac" : "Audio on phone")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.inkMuted)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    if state.isRinging {
                        Button(action: { state.declineOrHangUp() }) {
                            Image(systemName: "phone.down.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Theme.callRed)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Decline")

                        Button(action: { state.answerCall() }) {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Theme.callGreen)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Answer")
                    } else {
                        Button(action: { state.declineOrHangUp() }) {
                            Label("End", systemImage: "phone.down.fill")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Theme.callRed)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(width: 356, height: 78)
            .background(Theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.borderStrong, lineWidth: 1)
            )
            .padding(.top, 7)
            .padding(.leading, 7)

            // Small macOS-style hover dismiss button on top-left corner
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Theme.ink)
                    .frame(width: 20, height: 20)
                    .background(Theme.bg)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.borderStrong, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .opacity(isHovering ? 1 : 0)
            .scaleEffect(isHovering ? 1 : 0.85)
            .animation(.easeOut(duration: 0.14), value: isHovering)
            .help("Hide popup")
        }
        .frame(width: 363, height: 85, alignment: .topLeading)
        .environment(\.colorScheme, .light)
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

// MARK: - Anchored Menu Panel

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
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 488),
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
