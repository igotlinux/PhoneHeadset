// main.swift — PhoneHeadset Pure-Bluetooth macOS Menu-Bar App Entry Point

import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState.shared
    let callHUD = FloatingCallHUD()
    var statusItem: NSStatusItem!
    var menuPanel: MenuPanelController!
    var logWindow: LogWindow?
    var transcriptsWindow: TranscriptsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditMenu()

        // Fixed square width prevents macOS from hiding the menu-bar icon behind the MacBook notch
        // when the system orange Microphone indicator appears during a call.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = statusItem.button {
            btn.image = makeStatusIcon(symbol: "phone")
            btn.imagePosition = .imageOnly
            btn.target = self
            btn.action = #selector(togglePanel(_:))
        }

        menuPanel = MenuPanelController(
            rootView: MenuPopoverView(
                state: state,
                onOpenTranscripts: { [weak self] in self?.showTranscripts() },
                onShowLog: { [weak self] in self?.showLog() },
                onQuit: { NSApp.terminate(nil) }
            )
        )

        state.onStatusBarUpdate = { [weak self] in self?.refreshStatusIcon() }
        state.onCallBannerUpdate = { [weak self] in
            guard let self = self else { return }
            self.callHUD.update(state: self.state)
        }
        state.onOpenPanel = { [weak self] in
            guard let self = self, let btn = self.statusItem.button else { return }
            self.menuPanel.show(relativeTo: btn)
        }
        AppLog.shared.onLine = { [weak self] line in self?.logWindow?.append(line) }

        state.start()
        refreshStatusIcon()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screenParametersChanged() {
        state.updateLayout(for: statusItem.button?.window?.screen ?? NSScreen.main)
        refreshStatusIcon()
        callHUD.update(state: state)
    }

    /// Enables native Cmd+V / Cmd+C / Cmd+X / Cmd+A inside TextFields for menu-bar-only LSUIElement apps.
    private func installEditMenu() {
        let mainMenu = NSMenu()
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        NSApp.mainMenu = mainMenu
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            state.handleURL(url)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.shutdown()
    }

    /// Safely resolves macOS 13+ SF Symbols with guaranteed fallback and optional palette colors (never nil).
    private func makeStatusIcon(symbol: String, fallback: String = "phone.fill", palette: [NSColor]? = nil) -> NSImage? {
        let base = NSImage(systemSymbolName: symbol, accessibilityDescription: "Phone Headset")
            ?? NSImage(systemSymbolName: fallback, accessibilityDescription: "Phone Headset")
        guard let img = base else { return nil }
        if let colors = palette, !colors.isEmpty {
            let cfg = NSImage.SymbolConfiguration(paletteColors: colors)
            if let tinted = img.withSymbolConfiguration(cfg) {
                tinted.isTemplate = false
                return tinted
            }
        }
        img.isTemplate = true
        return img
    }

    func refreshStatusIcon() {
        guard let btn = statusItem.button else { return }
        let screen = btn.window?.screen ?? NSScreen.main
        state.updateLayout(for: screen)
        let compactBar = state.layout.isCompactMenuBar

        if state.pendingPairRequest != nil {
            btn.image = makeStatusIcon(symbol: "lock.shield.fill")
            btn.title = compactBar ? "" : " Pair?"
            btn.imagePosition = compactBar ? .imageOnly : .imageLeading
            statusItem.length = compactBar ? NSStatusItem.squareLength : NSStatusItem.variableLength
            btn.toolTip = "Phone Headset — Confirm Bluetooth Pairing"
        } else if state.isRinging {
            btn.image = makeStatusIcon(symbol: "phone.arrow.down.left.fill", palette: [.systemGreen])
            btn.title = compactBar ? "" : " Ringing"
            btn.imagePosition = compactBar ? .imageOnly : .imageLeading
            statusItem.length = compactBar ? NSStatusItem.squareLength : NSStatusItem.variableLength
            btn.toolTip = "Phone Headset — Incoming Call (\(state.callerLabel))"
        } else if state.isInCall {
            btn.image = makeStatusIcon(symbol: "phone.circle.fill", palette: [.white, .systemGreen])
            btn.title = compactBar ? "" : " In Call"
            btn.imagePosition = compactBar ? .imageOnly : .imageLeading
            statusItem.length = compactBar ? NSStatusItem.squareLength : NSStatusItem.variableLength
            btn.toolTip = "Phone Headset — In Call (\(state.callerLabel))"
        } else if state.btConnected {
            btn.image = makeStatusIcon(symbol: "phone.fill")
            btn.title = ""
            btn.imagePosition = .imageOnly
            statusItem.length = NSStatusItem.squareLength
            btn.toolTip = "Phone Headset — Connected (\(state.displayPhoneName))"
        } else {
            btn.image = makeStatusIcon(symbol: "phone")
            btn.title = ""
            btn.imagePosition = .imageOnly
            statusItem.length = NSStatusItem.squareLength
            btn.toolTip = "Phone Headset — Bluetooth Off"
        }
    }

    @objc func togglePanel(_ sender: AnyObject?) {
        guard let btn = statusItem.button else { return }
        menuPanel.toggle(relativeTo: btn)
    }

    func showLog() {
        menuPanel.close()
        if logWindow == nil { logWindow = LogWindow() }
        NSApp.activate(ignoringOtherApps: true)
        logWindow?.window.makeKeyAndOrderFront(nil)
    }

    func showTranscripts() {
        menuPanel.close()
        if transcriptsWindow == nil {
            transcriptsWindow = TranscriptsWindowController(manager: state.transcription, appState: state)
        }
        transcriptsWindow?.show()
    }
}

// Fast headless CLI helper for Apple Shortcuts so REAL Siri speaks & disambiguates:
//   /Applications/PhoneHeadset.app/Contents/MacOS/PhoneHeadset --match "Drew"
if let idx = CommandLine.arguments.firstIndex(of: "--match") {
    let query = CommandLine.arguments.dropFirst(idx + 1).joined(separator: " ")
    if let cache = CachedDirectory.load() {
        switch SmartContactMatcher.resolve(query: query, contacts: cache.contacts, recents: cache.recents) {
        case .matched(let best, _):
            print(best.name)
        case .ambiguous(let list):
            for c in list.prefix(5) { print(c.name) }
        case .noMatch:
            break
        }
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
