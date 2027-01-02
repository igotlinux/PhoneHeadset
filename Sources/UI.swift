// UI.swift — Minimal Black & White Pure-Bluetooth macOS Phone Panel + Floating Call HUD

import AppKit
import SwiftUI

// MARK: - Design Tokens (Matches PhoneHeadset Website)

private enum Theme {
    static let bg = Color.white
    static let surface = Color(red: 0.957, green: 0.957, blue: 0.965) // #F4F4F6
    static let surfaceHover = Color(red: 0.905, green: 0.905, blue: 0.922)
    static let ink = Color.black
    static let inkMuted = Color.black.opacity(0.55)
    static let inkSubtle = Color.black.opacity(0.38)
    static let border = Color.black.opacity(0.09)
    static let borderStrong = Color.black.opacity(0.22)
    static let callGreen = Color(red: 0.08, green: 0.68, blue: 0.32)
    static let callRed = Color(red: 0.86, green: 0.18, blue: 0.18)
}

// MARK: - Leak-Proof Pointing Hand Cursor & Full-Surface Interactive Button Styles

private struct PointerCursorModifier: ViewModifier {
    var enabled: Bool = true
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                guard enabled else {
                    if isHovered { isHovered = false; NSCursor.pop() }
                    return
                }
                if hovering && !isHovered {
                    isHovered = true
                    NSCursor.pointingHand.push()
                } else if !hovering && isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
            }
    }
}

/// Full-surface tactile button style.
/// IMPORTANT on macOS SwiftUI inside NSPanel: every button places its fill shape as the bottom
/// layer of a ZStack (foreground hit-test geometry, never bare .background(Color.clear)) so
/// clicking ANY pixel of the pill, circle, or tile triggers immediately — never just the text!
private struct TactileButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    var pressedOpacity: Double = 0.84
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
            .modifier(PointerCursorModifier(enabled: enabled))
    }
}

/// Dedicated dialer key button style: entire tile is hit-testable, hovers gray, flashes solid black on press.
private struct KeypadTileButton: View {
    let digit: String
    let letters: String
    let height: CGFloat
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            KeypadTileLabel(digit: digit, letters: letters, height: height, isHovered: isHovered)
        }
        .buttonStyle(KeypadTileStyle())
        .onHover { isHovered = $0 }
    }
}

private struct KeypadTileLabel: View {
    let digit: String
    let letters: String
    let height: CGFloat
    let isHovered: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isHovered ? Theme.surfaceHover : Theme.surface)
            VStack(spacing: 0) {
                Text(digit)
                    .font(.system(size: height < 36 ? 15 : 17, weight: .regular))
                    .foregroundColor(Theme.ink)
                if !letters.isEmpty {
                    Text(letters)
                        .font(.system(size: 8, weight: .medium))
                        .tracking(0.6)
                        .foregroundColor(Theme.inkSubtle)
                }
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

private struct KeypadTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.black.opacity(configuration.isPressed ? 0.14 : 0))
                    .allowsHitTesting(false)
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .modifier(PointerCursorModifier(enabled: true))
    }
}

// MARK: - Brand Mark (Two rotated rounded bars at -35deg)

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

// MARK: - Minimal Pill Toggle

private struct MinimalToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button(action: { withAnimation(.easeOut(duration: 0.16)) { isOn.toggle() } }) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Theme.ink : Color.black.opacity(0.14))
                    .frame(width: 36, height: 20)
                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .padding(3)
                    .allowsHitTesting(false)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle(scale: 0.94, pressedOpacity: 0.9))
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
    case settings = "Settings"
}

struct MenuPopoverView: View {
    @ObservedObject var state: AppState
    let onShowLog: () -> Void
    let onQuit: () -> Void

    @State private var tab: PhoneTab
    @State private var searchText = ""
    @State private var dialText = ""
    @State private var hoveredTab: PhoneTab?
    @State private var hoveredRowId: String?
    @State private var dialingRowId: String?
    @State private var pairPulse = false
    @State private var pastePulse = false
    @State private var clearCachePulse = false
    @State private var brewCopyPulse = false
    @State private var syncSpinAngle: Double = 0

    init(state: AppState, initialTab: PhoneTab = .contacts, initialDial: String = "", onShowLog: @escaping () -> Void, onQuit: @escaping () -> Void) {
        self.state = state
        self._tab = State(initialValue: initialTab)
        self._dialText = State(initialValue: initialDial)
        self.onShowLog = onShowLog
        self.onQuit = onQuit
    }

    var body: some View {
        VStack(spacing: 11) {
            headerSection

            if let pairReq = state.pendingPairRequest {
                pairingApprovalCard(pairReq)
            }

            if state.btAwayPaused && !state.btEnabled {
                awayPausedBanner
            }

            if let update = state.availableUpdate, state.pendingPairRequest == nil, !state.shouldShowInPanelCallCard {
                updateAvailableBanner(update)
            }

            // Only show the in-panel call card if the user dismissed the floating overlay with X
            if state.shouldShowInPanelCallCard {
                activeCallCard
            }

            // Minimal pill tab bar — ZStack foreground fill makes 100% of every pill clickable
            HStack(spacing: 3) {
                ForEach(PhoneTab.allCases, id: \.self) { t in
                    let selected = (tab == t)
                    let hovered = (hoveredTab == t && !selected)
                    Button(action: { withAnimation(.easeOut(duration: 0.15)) { tab = t } }) {
                        ZStack {
                            Capsule()
                                .fill(selected ? Theme.ink : (hovered ? Color.black.opacity(0.07) : Color.white.opacity(0.001)))
                            Text(t.rawValue)
                                .font(.system(size: 11.5, weight: selected ? .medium : .regular))
                                .foregroundColor(selected ? .white : (hovered ? Theme.ink : Theme.inkMuted))
                                .allowsHitTesting(false)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileButtonStyle(scale: 0.97, pressedOpacity: 0.88))
                    .onHover { isIn in hoveredTab = isIn ? t : (hoveredTab == t ? nil : hoveredTab) }
                }
            }
            .padding(3)
            .background(Theme.surface)
            .clipShape(Capsule())

            // Tab Content (clipped strictly so nothing ever pushes the header upward!)
            Group {
                switch tab {
                case .contacts: contactsTab
                case .recents:  recentsTab
                case .keypad:   keypadTab
                case .settings: settingsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()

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
        }
        .padding(16)
        .frame(width: state.layout.panelWidth, height: state.layout.panelHeight)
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
        .onReceive(state.$isSyncingContacts) { syncing in
            if syncing {
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    syncSpinAngle = 360
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    syncSpinAngle = 0
                }
            }
        }
    }

    // MARK: Header

    private var headerPillIcon: String {
        if state.pendingPairRequest != nil { return "lock.shield.fill" }
        if state.btScoActive { return "waveform" }
        if state.btConnected { return "checkmark.circle.fill" }
        if state.btAwayPaused { return "arrow.clockwise" }
        if state.btEnabled { return "antenna.radiowaves.left.and.right" }
        return "power"
    }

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
                        .fill(state.btConnected ? Theme.ink : Theme.inkSubtle)
                        .frame(width: 6, height: 6)
                    Text(state.connectionSummary)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.inkMuted)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button(action: { state.btEnabled.toggle() }) {
                ZStack {
                    Capsule()
                        .fill(state.btEnabled ? Theme.ink : Theme.surface)
                        .overlay(Capsule().stroke(state.btEnabled ? Color.clear : Theme.border, lineWidth: 1))
                    HStack(spacing: 5) {
                        Image(systemName: headerPillIcon)
                            .font(.system(size: 10, weight: .semibold))
                        Text(state.pendingPairRequest != nil ? "Verify" :
                             state.btScoActive ? "In Call" :
                             state.btConnected ? "Connected" :
                             state.btAwayPaused ? "Reconnect" :
                             state.btEnabled ? (state.btDiscoverable ? "Pairing…" : "Connecting…") : "Connect")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(state.btEnabled ? .white : Theme.ink)
                    .padding(.horizontal, 11)
                    .allowsHitTesting(false)
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(height: 26)
                .contentShape(Capsule())
            }
            .buttonStyle(TactileButtonStyle())
            .help(state.btEnabled ? "Turn off Bluetooth Headset" : (state.btAwayPaused ? "Reconnect to paired phone" : "Turn on Bluetooth Headset"))
        }
    }

    // MARK: Phone Away Banner (Auto-Restored macOS Bluetooth)

    private var awayPausedBanner: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Phone is away. Bluetooth is back on.")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Button(action: { state.reconnectAfterAway() }) {
                ZStack {
                    Capsule().fill(Theme.ink)
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("Reconnect")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .allowsHitTesting(false)
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(height: 26)
                .contentShape(Capsule())
            }
            .buttonStyle(TactileButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.borderStrong, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: Update Available Banner (GitHub Releases — Notify + View Release / Copy brew)

    private func updateAvailableBanner(_ release: UpdateRelease) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Text("Update available · v\(release.version)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button(action: { state.skipAvailableUpdate() }) {
                    ZStack {
                        Capsule().fill(Color.white.opacity(0.001))
                        Text("Skip")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(Theme.inkMuted)
                            .padding(.horizontal, 6)
                            .allowsHitTesting(false)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(height: 22)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle(scale: 0.94))
                .help("Skip v\(release.version)")
            }

            if !release.summary.isEmpty {
                Text(release.summary)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.inkMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Button(action: {
                    state.copyBrewUpgradeCommand()
                    brewCopyPulse = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { brewCopyPulse = false }
                }) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.white)
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.borderStrong, lineWidth: 1))
                        HStack(spacing: 4) {
                            Image(systemName: brewCopyPulse ? "checkmark" : "terminal")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(brewCopyPulse ? "Copied" : "Copy brew")
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .foregroundColor(brewCopyPulse ? Theme.callGreen : Theme.ink)
                        .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(TactileButtonStyle())
                .help("Copy: \(UpdateChecker.brewUpgradeCommand)")

                Button(action: { state.openAvailableUpdateRelease() }) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.ink)
                        HStack(spacing: 4) {
                            Text("View Release")
                                .font(.system(size: 10.5, weight: .medium))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(TactileButtonStyle())
                .help("Open GitHub release page in your browser")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.borderStrong, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: Mutual 6-Digit Pairing Approval Card (Security)

    private func pairingApprovalCard(_ req: PairingRequest) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.ink)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PAIRING REQUEST")
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(0.6)
                        .foregroundColor(Theme.inkMuted)
                    Text(req.deviceName ?? req.addr)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                }
                Spacer()
                Text(req.formattedPasskey)
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.borderStrong, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            Text("Verify this 6-digit code matches your Android phone before accepting.")
                .font(.system(size: 10.5))
                .foregroundColor(Theme.inkMuted)

            HStack(spacing: 8) {
                Button(action: { state.rejectPendingPairing() }) {
                    ZStack {
                        Capsule()
                            .fill(Color.white)
                            .overlay(Capsule().stroke(Theme.borderStrong, lineWidth: 1))
                        Label("Reject", systemImage: "xmark")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(Theme.callRed)
                            .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle())

                Button(action: { state.acceptPendingPairing() }) {
                    ZStack {
                        Capsule().fill(Theme.ink)
                        Label("Accept & Pair", systemImage: "checkmark")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white)
                            .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle())
            }
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.ink.opacity(0.35), lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Active / Incoming Call Card (shown in panel ONLY after user closes floating HUD with X)

    private var activeCallCard: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.isRinging ? "INCOMING CALL" : "IN CALL • \(formatDuration(state.callElapsed))")
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(0.5)
                        .foregroundColor(Theme.inkMuted)
                    Text(state.callerLabel)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    if let sub = state.callerSubLabel {
                        Text(sub)
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.inkMuted)
                    }
                }
                Spacer()
                Button(action: { state.restoreCallOverlay() }) {
                    ZStack {
                        Circle()
                            .fill(Color.white)
                            .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .allowsHitTesting(false)
                    }
                    .frame(width: 24, height: 24)
                    .contentShape(Circle())
                }
                .buttonStyle(TactileButtonStyle(scale: 0.90))
                .help("Pop out floating call overlay")
            }

            HStack(spacing: 8) {
                if state.isRinging {
                    Button(action: { state.answerCall() }) {
                        ZStack {
                            Capsule().fill(Theme.callGreen)
                            Label("Answer", systemImage: "phone.fill")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(.white)
                                .allowsHitTesting(false)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileButtonStyle())
                }
                Button(action: { state.declineOrHangUp() }) {
                    ZStack {
                        Capsule().fill(Theme.callRed)
                        Label(state.isRinging ? "Decline" : "Hang Up", systemImage: "phone.down.fill")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white)
                            .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle())
            }
        }
        .padding(10)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Tab 1 — Contacts (Synced over Bluetooth PBAP)

    private var filteredContacts: [PhoneContact] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return state.contacts }
        return state.contacts.filter {
            $0.name.lowercased().contains(q) || $0.number.lowercased().contains(q) || $0.digits.contains(q)
        }
    }

    private func triggerRowCall(id: String, number: String, name: String) {
        dialingRowId = id
        state.dial(number, displayName: name)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            if dialingRowId == id { dialingRowId = nil }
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
                            ZStack {
                                Circle().fill(Color.white.opacity(0.001))
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(Theme.inkSubtle)
                                    .font(.system(size: 12))
                                    .allowsHitTesting(false)
                            }
                            .frame(width: 22, height: 22)
                            .contentShape(Circle())
                        }
                        .buttonStyle(TactileButtonStyle(scale: 0.90))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.surface)
                .clipShape(Capsule())

                let syncDisabled = state.isSyncingContacts || !state.btConnected
                Button(action: { state.syncPhoneDirectory() }) {
                    ZStack {
                        Circle().fill(Theme.surface)
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(syncDisabled ? Theme.inkSubtle : Theme.ink)
                            .rotationEffect(.degrees(syncSpinAngle))
                            .allowsHitTesting(false)
                    }
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
                }
                .buttonStyle(TactileButtonStyle(scale: 0.92, enabled: !syncDisabled))
                .disabled(syncDisabled)
                .help("Sync contacts over Bluetooth")
            }

            if state.isSyncingContacts && state.contacts.isEmpty {
                VStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Syncing contacts over Bluetooth…")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredContacts.isEmpty {
                VStack(spacing: 10) {
                    Text(state.contacts.isEmpty ? "No contacts synced yet" : "No matching contacts")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.inkMuted)
                    if state.contacts.isEmpty {
                        if state.btConnected {
                            Button(action: { state.syncPhoneDirectory() }) {
                                ZStack {
                                    Capsule().fill(Theme.ink)
                                    Label("Sync Over Bluetooth", systemImage: "arrow.clockwise")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .allowsHitTesting(false)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .frame(height: 32)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(TactileButtonStyle())
                        } else if !state.btEnabled {
                            Button(action: { state.btEnabled = true }) {
                                ZStack {
                                    Capsule().fill(Theme.ink)
                                    Label("Connect Bluetooth", systemImage: "power")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .allowsHitTesting(false)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .frame(height: 32)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(TactileButtonStyle())
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredContacts) { c in
                            let isDialingRow = (dialingRowId == c.id)
                            let isRowHovered = (hoveredRowId == c.id)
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
                                Button(action: { triggerRowCall(id: c.id, number: c.number, name: c.name) }) {
                                    ZStack {
                                        Circle()
                                            .fill(isDialingRow ? Theme.callGreen : (state.btConnected ? Theme.ink : Color.black.opacity(0.25)))
                                        Image(systemName: isDialingRow ? "phone.arrow.up.right.fill" : "phone.fill")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(.white)
                                            .allowsHitTesting(false)
                                    }
                                    .frame(width: 30, height: 30)
                                    .contentShape(Circle())
                                }
                                .buttonStyle(TactileButtonStyle(scale: 0.90, enabled: state.btConnected))
                                .disabled(!state.btConnected)
                                .help("Call \(c.name)")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(isRowHovered ? Theme.surfaceHover : Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .onHover { isIn in hoveredRowId = isIn ? c.id : (hoveredRowId == c.id ? nil : hoveredRowId) }
                        }
                    }
                }
            }
        }
    }

    // MARK: Tab 2 — Recents (Synced over Bluetooth PBAP)

    private var recentsTab: some View {
        VStack(spacing: 8) {
            HStack {
                Text("RECENT CALLS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)
                Spacer()
                let syncDisabled = state.isSyncingContacts || !state.btConnected
                Button(action: { state.syncPhoneDirectory() }) {
                    ZStack {
                        Capsule().fill(Theme.surface)
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10))
                                .rotationEffect(.degrees(syncSpinAngle))
                            Text(state.isSyncingContacts ? "Syncing…" : "Sync")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundColor(syncDisabled ? Theme.inkSubtle : Theme.ink)
                        .padding(.horizontal, 11)
                        .allowsHitTesting(false)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(height: 24)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle(enabled: !syncDisabled))
                .disabled(syncDisabled)
            }

            if state.recents.isEmpty {
                VStack(spacing: 6) {
                    Text("No recent calls synced")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.inkMuted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(state.recents) { r in
                            let displayName = r.name ?? state.resolveContact(for: r.number)?.name ?? r.number
                            let isDialingRow = (dialingRowId == r.id)
                            let isRowHovered = (hoveredRowId == r.id)
                            HStack(spacing: 10) {
                                Image(systemName: recentIcon(r.type))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(r.type == 3 ? Theme.callRed : Theme.inkMuted)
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
                                Button(action: { triggerRowCall(id: r.id, number: r.number, name: displayName) }) {
                                    ZStack {
                                        Circle()
                                            .fill(isDialingRow ? Theme.callGreen : (state.btConnected ? Theme.ink : Color.black.opacity(0.25)))
                                        Image(systemName: isDialingRow ? "phone.arrow.up.right.fill" : "phone.fill")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(.white)
                                            .allowsHitTesting(false)
                                    }
                                    .frame(width: 30, height: 30)
                                    .contentShape(Circle())
                                }
                                .buttonStyle(TactileButtonStyle(scale: 0.90, enabled: state.btConnected))
                                .disabled(!state.btConnected)
                                .help("Call \(displayName)")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(isRowHovered ? Theme.surfaceHover : Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .onHover { isIn in hoveredRowId = isIn ? r.id : (hoveredRowId == r.id ? nil : hoveredRowId) }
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
        default: return "arrow.down.left"
        }
    }

    // MARK: Tab 3 — Keypad (Full-Tile Buttons + Paste Support + Adaptive Height)

    private let keypadRows: [[(String, String)]] = [
        [("1", ""), ("2", "ABC"), ("3", "DEF")],
        [("4", "GHI"), ("5", "JKL"), ("6", "MNO")],
        [("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")],
        [("*", ""), ("0", "+"), ("#", "")]
    ]

    private var keypadTab: some View {
        let compact = state.shouldShowInPanelCallCard || state.pendingPairRequest != nil || state.availableUpdate != nil
        let tallPanel = state.layout.panelHeight >= 520
        let smallPanel = state.layout.panelHeight <= 455
        let keyHeight: CGFloat = compact
            ? (smallPanel ? 30 : 34)
            : (tallPanel ? 48 : (smallPanel ? 38 : 44))

        return VStack(spacing: compact ? 6 : 10) {
            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    // Paste button (works alongside native Cmd+V)
                    Button(action: pasteFromClipboard) {
                        ZStack {
                            Circle().fill(Color.white)
                                .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                            Image(systemName: pastePulse ? "checkmark" : "doc.on.clipboard")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(pastePulse ? Theme.callGreen : Theme.inkMuted)
                                .allowsHitTesting(false)
                        }
                        .frame(width: 26, height: 26)
                        .contentShape(Circle())
                    }
                    .buttonStyle(TactileButtonStyle(scale: 0.90))
                    .help("Paste phone number from clipboard (⌘V)")

                    TextField(state.isInCall ? "Send keypad tone" : "Enter or paste number", text: $dialText)
                        .textFieldStyle(.plain)
                        .font(.system(size: compact ? 18 : 21, weight: .light))
                        .tracking(-0.4)
                        .foregroundColor(Theme.ink)
                        .multilineTextAlignment(.center)
                        .onSubmit { triggerDial() }

                    if !dialText.isEmpty {
                        Button(action: { dialText.removeLast() }) {
                            ZStack {
                                Circle().fill(Color.white)
                                    .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                                Image(systemName: "delete.left")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Theme.inkMuted)
                                    .allowsHitTesting(false)
                            }
                            .frame(width: 26, height: 26)
                            .contentShape(Circle())
                        }
                        .buttonStyle(TactileButtonStyle(scale: 0.90))
                        .help("Backspace")
                    } else {
                        Color.clear.frame(width: 26, height: 26)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, compact ? 5 : 8)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if let match = state.resolveContact(for: dialText) {
                    Text(match.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Theme.ink)
                }
            }

            VStack(spacing: compact ? 5 : 7) {
                ForEach(0..<keypadRows.count, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(keypadRows[row], id: \.0) { key in
                            KeypadTileButton(digit: key.0, letters: key.1, height: keyHeight) {
                                dialText.append(key.0)
                                if state.isInCall { state.sendDTMF(key.0) }
                            }
                        }
                    }
                }
            }

            let hasNumber = !sanitizeDialString(dialText).isEmpty
            let callDisabled = !hasNumber || !state.btConnected
            VStack(spacing: 4) {
                Button(action: triggerDial) {
                    ZStack {
                        Capsule().fill(callDisabled ? Color.black.opacity(0.25) : Theme.ink)
                        HStack(spacing: 7) {
                            Image(systemName: "phone.fill").font(.system(size: 12))
                            Text("Call").font(.system(size: 13, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .allowsHitTesting(false)
                    }
                    .frame(width: 164, height: compact ? 32 : 38)
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileButtonStyle(enabled: !callDisabled))
                .disabled(callDisabled)
                .help(!state.btConnected ? "Click Connect above to enable Bluetooth Headset first" : "Call")

                if !state.btConnected && !compact {
                    Text("Click Connect above to place calls")
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.inkSubtle)
                }
            }
            .padding(.top, compact ? 0 : 4)

            Spacer(minLength: 0)
        }
    }

    private func pasteFromClipboard() {
        guard let raw = NSPasteboard.general.string(forType: .string) else {
            state.showToast("Clipboard is empty")
            return
        }
        let cleaned = sanitizeDialString(raw)
        guard !cleaned.isEmpty else {
            state.showToast("No phone number found in clipboard")
            return
        }
        dialText = cleaned
        pastePulse = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { pastePulse = false }
    }

    private func triggerDial() {
        let n = sanitizeDialString(dialText)
        guard !n.isEmpty else { return }
        guard state.btConnected else {
            state.showToast("Click Connect first to place calls")
            return
        }
        state.dial(n)
        dialText = ""
    }

    // MARK: Tab 4 — Settings (Bluetooth, Security, Ringtone, Siri, App Tools)

    private var settingsTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("BLUETOOTH HEADSET")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bluetooth Headset Mode")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text((state.btEnabled || state.btAwayPaused) ? state.btStatus : "Off — click to use Mac mic, speaker & contacts")
                                .font(.system(size: 10.5))
                                .foregroundColor((state.btConnected || state.btAwayPaused) ? Theme.ink : Theme.inkMuted)
                                .lineLimit(2)
                        }
                        Spacer()
                        MinimalToggle(isOn: $state.btEnabled)
                    }

                    if state.btAwayPaused && !state.btEnabled {
                        Button(action: { state.reconnectAfterAway() }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.ink)
                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 10, weight: .semibold))
                                    Text("Reconnect")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(.white)
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle())
                    }

                    Divider().opacity(0.45)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Restore BT When Away")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text("Reconnects every 2s→5s→15s→30s until timeout")
                                .font(.system(size: 9.5))
                                .foregroundColor(Theme.inkSubtle)
                        }
                        Spacer(minLength: 6)
                        Picker("", selection: $state.awayTimeout) {
                            ForEach(AwayTimeoutOption.allCases) { opt in
                                Text(opt.label).tag(opt)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 96)
                        .controlSize(.small)
                    }

                    if let addr = state.pairedPhoneAddr, !addr.isEmpty {
                        Divider().opacity(0.45)
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 5) {
                                    Text(state.pairedPhoneName ?? "Paired Phone")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(Theme.ink)
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 9))
                                        .foregroundColor(Theme.inkSubtle)
                                }
                                Text(addr)
                                    .font(.system(size: 10.5))
                                    .foregroundColor(Theme.inkMuted)
                            }
                            Spacer()
                            Text(state.btConnected ? "Connected" : "Trusted")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(state.btConnected ? .white : Theme.inkMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(state.btConnected ? Theme.ink : Color.white)
                                .overlay(Capsule().stroke(state.btConnected ? Color.clear : Theme.border, lineWidth: 1))
                                .clipShape(Capsule())

                            if state.btEnabled {
                                Button(action: { state.forgetPairedPhone() }) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.white)
                                            .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                                        Image(systemName: "trash")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(Theme.callRed)
                                            .allowsHitTesting(false)
                                    }
                                    .frame(width: 24, height: 24)
                                    .contentShape(Circle())
                                }
                                .buttonStyle(TactileButtonStyle(scale: 0.90))
                                .help("Forget paired phone")
                            }
                        }
                    }

                    if state.btEnabled {
                        Divider().opacity(0.45)
                        HStack(spacing: 8) {
                            Button(action: {
                                state.bt.startPairing()
                                state.showToast("Pairing window open (90s) — verify 6-digit code on Mac & phone")
                                pairPulse = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { pairPulse = false }
                            }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white)
                                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.borderStrong, lineWidth: 1))
                                    HStack(spacing: 5) {
                                        Image(systemName: pairPulse ? "checkmark" : "antenna.radiowaves.left.and.right")
                                            .font(.system(size: 10, weight: .semibold))
                                        Text(pairPulse ? "Discoverable" : "Pair New")
                                            .font(.system(size: 11, weight: .medium))
                                    }
                                    .foregroundColor(Theme.ink)
                                    .allowsHitTesting(false)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(TactileButtonStyle())

                            if state.btConnected {
                                Button(action: { state.syncPhoneDirectory() }) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.ink)
                                        HStack(spacing: 5) {
                                            Image(systemName: "arrow.clockwise")
                                                .font(.system(size: 10, weight: .semibold))
                                                .rotationEffect(.degrees(syncSpinAngle))
                                            Text(state.isSyncingContacts ? "Syncing…" : "Sync Contacts")
                                                .font(.system(size: 11, weight: .medium))
                                        }
                                        .foregroundColor(.white)
                                        .allowsHitTesting(false)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 30)
                                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(TactileButtonStyle(enabled: !state.isSyncingContacts))
                                .disabled(state.isSyncingContacts)
                            }
                        }
                    }

                    Divider().opacity(0.45)
                    Text("Protected by 6-digit mutual Bluetooth pairing confirmation. Stays hidden once paired; pauses macOS Bluetooth while on and restores it on off or quit.")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("RINGTONE")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                HStack {
                    Text("Incoming Call Tone")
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
                        ZStack {
                            Circle().fill(Theme.ink)
                            Image(systemName: state.isPreviewingRingtone ? "stop.fill" : "play.fill")
                                .font(.system(size: 9.5))
                                .foregroundColor(.white)
                                .allowsHitTesting(false)
                        }
                        .frame(width: 26, height: 26)
                        .contentShape(Circle())
                    }
                    .buttonStyle(TactileButtonStyle(scale: 0.90))
                    .help(state.isPreviewingRingtone ? "Stop preview" : "Preview ringtone")
                }
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("SIRI VOICE DIALING")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Say \"Hey Siri, Call on Phone\"")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text("Phonetically matches your Bluetooth contacts and dials over HFP.")
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 6)
                        Text(state.siriShortcutInstalled ? "Installed" : "Not Set Up")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(state.siriShortcutInstalled ? .white : Theme.inkMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(state.siriShortcutInstalled ? Theme.ink : Color.white)
                            .overlay(Capsule().stroke(state.siriShortcutInstalled ? Color.clear : Theme.border, lineWidth: 1))
                            .clipShape(Capsule())
                    }

                    HStack(spacing: 8) {
                        Button(action: { state.setupSiriShortcut() }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(state.siriShortcutInstalled ? Color.white : Theme.ink)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(state.siriShortcutInstalled ? Theme.borderStrong : Color.clear, lineWidth: 1))
                                HStack(spacing: 5) {
                                    Image(systemName: state.isSettingUpSiri ? "arrow.clockwise" : (state.siriShortcutInstalled ? "arrow.down.circle" : "mic.badge.plus"))
                                        .font(.system(size: 10, weight: .semibold))
                                    Text(state.isSettingUpSiri ? "Opening…" : (state.siriShortcutInstalled ? "Reinstall" : "Setup Siri Shortcut"))
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(state.siriShortcutInstalled ? Theme.ink : .white)
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle(enabled: !state.isSettingUpSiri))
                        .disabled(state.isSettingUpSiri)

                        if state.siriShortcutInstalled {
                            Button(action: { state.launchSiri() }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.ink)
                                    HStack(spacing: 5) {
                                        Image(systemName: "waveform")
                                            .font(.system(size: 10, weight: .semibold))
                                        Text("Ask Siri")
                                            .font(.system(size: 11, weight: .medium))
                                    }
                                    .foregroundColor(.white)
                                    .allowsHitTesting(false)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(TactileButtonStyle())
                            .help("Opens Siri — say \"Call on Phone\"")
                        }
                    }

                    Text("Enable once in Shortcuts → Settings → Advanced → Allow Running Scripts.")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.inkSubtle)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onAppear { state.checkSiriShortcutStatus() }

                Text("UPDATES")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Check Automatically")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.ink)
                            Text("Checks GitHub Releases daily · v\(state.currentAppVersion)")
                                .font(.system(size: 10))
                                .foregroundColor(Theme.inkMuted)
                        }
                        Spacer(minLength: 6)
                        MinimalToggle(isOn: $state.autoCheckUpdates)
                    }

                    Divider().opacity(0.45)

                    HStack(spacing: 8) {
                        Text(updateStatusLine)
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.inkMuted)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        let isChecking = (state.updateStatus == .checking)
                        Button(action: { state.checkForUpdatesManually() }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.white)
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.borderStrong, lineWidth: 1))
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text(isChecking ? "Checking…" : "Check Now")
                                        .font(.system(size: 10.5, weight: .medium))
                                }
                                .foregroundColor(isChecking ? Theme.inkSubtle : Theme.ink)
                                .padding(.horizontal, 10)
                                .allowsHitTesting(false)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(height: 28)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle(enabled: !isChecking))
                        .disabled(isChecking)
                    }

                    if state.isHomebrewInstall {
                        Text("Homebrew install detected — run brew upgrade --cask igotlinux/tap/phoneheadset when notified.")
                            .font(.system(size: 9.5))
                            .foregroundColor(Theme.inkSubtle)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("APP & TOOLS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundColor(Theme.inkSubtle)

                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Button(action: { state.previewIncomingCall() }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.white)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
                                HStack(spacing: 5) {
                                    Image(systemName: "bell.badge")
                                        .font(.system(size: 10.5, weight: .medium))
                                    Text("Test Call Popup")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(Theme.ink)
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle())

                        Button(action: onShowLog) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.white)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
                                HStack(spacing: 5) {
                                    Image(systemName: "doc.text")
                                        .font(.system(size: 10.5, weight: .medium))
                                    Text("View Log")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(Theme.ink)
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle())
                    }

                    HStack(spacing: 8) {
                        let hasSavedDirectory = !state.contacts.isEmpty || !state.recents.isEmpty
                        Button(action: {
                            state.clearSavedContacts()
                            clearCachePulse = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { clearCachePulse = false }
                        }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.white)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
                                HStack(spacing: 5) {
                                    Image(systemName: clearCachePulse ? "checkmark" : "trash")
                                        .font(.system(size: 10.5, weight: .medium))
                                    Text(clearCachePulse ? "Cleared" :
                                         hasSavedDirectory ? "Clear (\(state.contacts.count))" : "Empty")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(clearCachePulse ? Theme.callGreen : (hasSavedDirectory ? Theme.ink : Theme.inkSubtle))
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle(enabled: hasSavedDirectory))
                        .disabled(!hasSavedDirectory)
                        .help("Clear saved contacts and recent calls from Mac")

                        Button(action: onQuit) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.white)
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
                                HStack(spacing: 5) {
                                    Image(systemName: "power")
                                        .font(.system(size: 10.5, weight: .medium))
                                    Text("Quit App")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(Theme.callRed)
                                .allowsHitTesting(false)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(TactileButtonStyle())
                    }
                }
                .padding(10)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var updateStatusLine: String {
        switch state.updateStatus {
        case .checking:
            return "Checking GitHub Releases…"
        case .available(let rel):
            return "v\(rel.version) available on GitHub"
        case .upToDate:
            if let last = state.lastUpdateCheck {
                return "Up to date · Checked \(formatRelativeDate(last))"
            }
            return "Up to date (v\(state.currentAppVersion))"
        case .failed(let msg):
            return msg
        case .idle:
            if let last = state.lastUpdateCheck {
                return "Last checked \(formatRelativeDate(last))"
            }
            return state.autoCheckUpdates ? "Checks once every 24 hours" : "Automatic checks off"
        }
    }
}

// MARK: - Floating Top-Right Call HUD (Minimal B&W Card + Hover Dismiss to Panel)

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
                        Text(state.btScoActive ? "Mac mic & speaker active" : "Bluetooth call active")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.inkMuted)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    if state.isRinging {
                        Button(action: { state.declineOrHangUp() }) {
                            ZStack {
                                Circle().fill(Theme.callRed)
                                Image(systemName: "phone.down.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .allowsHitTesting(false)
                            }
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                        }
                        .buttonStyle(TactileButtonStyle(scale: 0.90))
                        .help("Decline")

                        Button(action: { state.answerCall() }) {
                            ZStack {
                                Circle().fill(Theme.callGreen)
                                Image(systemName: "phone.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .allowsHitTesting(false)
                            }
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                        }
                        .buttonStyle(TactileButtonStyle(scale: 0.90))
                        .help("Answer")
                    } else {
                        Button(action: { state.declineOrHangUp() }) {
                            ZStack {
                                Capsule().fill(Theme.callRed)
                                Label("End", systemImage: "phone.down.fill")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .allowsHitTesting(false)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(height: 30)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(width: state.layout.hudCardWidth, height: state.layout.hudCardHeight)
            .background(Theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.borderStrong, lineWidth: 1)
            )
            .padding(.top, 7)
            .padding(.leading, 7)

            Button(action: onDismiss) {
                ZStack {
                    Circle()
                        .fill(Theme.bg)
                        .overlay(Circle().stroke(Theme.borderStrong, lineWidth: 1))
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .allowsHitTesting(false)
                }
                .frame(width: 22, height: 22)
                .contentShape(Circle())
            }
            .buttonStyle(TactileButtonStyle(scale: 0.88))
            .opacity(isHovering ? 1 : 0)
            .scaleEffect(isHovering ? 1 : 0.85)
            .animation(.easeOut(duration: 0.14), value: isHovering)
            .help("Move call controls into menu panel")
        }
        .frame(width: state.layout.hudWindowWidth, height: state.layout.hudWindowHeight, alignment: .topLeading)
        .environment(\.colorScheme, .light)
        .onHover { isHovering = $0 }
    }
}

// MARK: - First-Mouse Hosting View (guarantees 1-click actions on non-activating panels)

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class FloatingCallHUD {
    private var panel: NSPanel?

    func update(state: AppState) {
        if state.shouldShowFloatingCallHUD {
            show(state: state)
        } else {
            hide()
        }
    }

    private func show(state: AppState) {
        let screen = NSScreen.main
        state.updateLayout(for: screen)
        let lay = state.layout
        if panel == nil {
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: lay.hudWindowWidth, height: lay.hudWindowHeight),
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
            p.isMovableByWindowBackground = false
            p.contentView = FirstMouseHostingView(rootView: FloatingCallBannerView(state: state, onDismiss: {
                state.dismissOverlayToPanel()
            }))
            panel = p
        }
        if let screen = screen, let p = panel {
            p.setContentSize(NSSize(width: lay.hudWindowWidth, height: lay.hudWindowHeight))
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
        let lay = AppState.shared.layout
        panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: lay.panelWidth, height: lay.panelHeight),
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
        panel.contentView = FirstMouseHostingView(rootView: rootView)
    }

    func toggle(relativeTo button: NSStatusBarButton) {
        if isShown { close() } else { show(relativeTo: button) }
    }

    func show(relativeTo button: NSStatusBarButton) {
        let screen = button.window?.screen ?? NSScreen.main
        AppState.shared.updateLayout(for: screen)
        let lay = AppState.shared.layout
        panel.setContentSize(NSSize(width: lay.panelWidth, height: lay.panelHeight))

        if let vf = screen?.visibleFrame {
            let panelW = lay.panelWidth
            let panelH = lay.panelHeight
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
