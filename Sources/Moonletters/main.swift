import AppKit
import MoonlettersCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private var statusItem: NSStatusItem!
    private var keyTap: KeyTap!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let trigger = UserDefaults.standard.string(forKey: "trigger").flatMap { $0.isEmpty ? nil : $0 } ?? ":::"
        let index = try! EmojiIndex(contentsOf: Bundle.main.url(forResource: "emoji", withExtension: "json")!)
        keyTap = KeyTap(trigger: trigger, index: index)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "face.smiling", accessibilityDescription: "Moonletters")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Trigger: \(trigger)", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        let launchAtLogin = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchAtLogin.target = self
        menu.addItem(launchAtLogin)
        menu.addItem(NSMenuItem(title: "Quit Moonletters", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu

        startWhenTrusted()
    }

    // Read the state each time the menu opens, since it can also be changed in System Settings > General > Login Items
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(toggleLaunchAtLogin) {
            menuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        }
        return true
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else if service.status != .requiresApproval {
                try service.register()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
        // Turned off in System Settings, so it can only be turned back on there
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    // The event tap needs Accessibility permission, so prompt once and start as soon as it is granted
    private func startWhenTrusted() {
        if AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) {
            keyTap.start()
            return
        }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            MainActor.assumeIsolated { self.keyTap.start() }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
