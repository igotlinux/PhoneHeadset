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

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            btn.image = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: "Phone Headset")
            btn.target = self
            btn.action = #selector(togglePanel(_:))
        }

        menuPanel = MenuPanelController(
            rootView: MenuPopoverView(
                state: state,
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

    func refreshStatusIcon() {
        guard let btn = statusItem.button else { return }
        if state.pendingPairRequest != nil {
            btn.image = NSImage(systemSymbolName: "lock.shield.fill", accessibilityDescription: "Pairing Request")
            btn.title = " Pair?"
        } else if state.isRinging {
            btn.image = NSImage(systemSymbolName: "phone.badge.waveform.fill", accessibilityDescription: "Incoming Call")
            btn.title = " Ringing"
        } else if state.isInCall {
            btn.image = NSImage(systemSymbolName: "phone.connection.fill", accessibilityDescription: "In Call")
            btn.title = " In Call"
        } else if state.btConnected {
            btn.image = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: "Connected")
            btn.title = " ✓"
        } else {
            btn.image = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: "Phone Headset")
            btn.title = ""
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
