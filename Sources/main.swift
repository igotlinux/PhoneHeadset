// main.swift — PhoneHeadset macOS menu-bar app entry point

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
        if state.isRinging {
            btn.image = NSImage(systemSymbolName: "phone.badge.waveform.fill", accessibilityDescription: "Incoming Call")
            btn.title = " Ringing"
        } else if state.isInCall {
            btn.image = NSImage(systemSymbolName: "phone.connection.fill", accessibilityDescription: "In Call")
            btn.title = " In Call"
        } else if state.activeStream == .media {
            btn.image = NSImage(systemSymbolName: "headphones", accessibilityDescription: "Streaming Media")
            btn.title = " ♪"
        } else if state.isAnyConnected {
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

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
