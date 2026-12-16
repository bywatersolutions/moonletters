import AppKit
import MoonlettersCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private static let defaultTrigger = ":::"

    private var statusItem: NSStatusItem!
    private var keyTap: KeyTap!
    private var trigger = AppDelegate.defaultTrigger
    private let triggerLabel = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        trigger = UserDefaults.standard.string(forKey: "trigger").flatMap { $0.isEmpty ? nil : $0 } ?? Self.defaultTrigger
        let index = try! EmojiIndex(contentsOf: Bundle.main.url(forResource: "emoji", withExtension: "json")!)
        keyTap = KeyTap(trigger: trigger, index: index)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "face.smiling", accessibilityDescription: "Moonletters")
        let menu = NSMenu()
        triggerLabel.title = "Trigger: \(trigger)"
        menu.addItem(triggerLabel)
        let changeTrigger = NSMenuItem(title: "Change Trigger…", action: #selector(changeTrigger), keyEquivalent: "")
        changeTrigger.target = self
        menu.addItem(changeTrigger)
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

    @objc private func changeTrigger() {
        let field = NSTextField(string: trigger)
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        let alert = NSAlert()
        alert.messageText = "Change Trigger"
        alert.informativeText = "Type this, then a few letters, to open the emoji list. Punctuation you rarely type works best, like ::: or ;;"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Use Default")
        alert.window.initialFirstResponder = field

        NSApp.activate()
        let response = alert.runModal()
        // Hand the keyboard back to the app that was in use
        NSApp.hide(nil)

        var newTrigger: String
        switch response {
        case .alertFirstButtonReturn:
            newTrigger = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        case .alertThirdButtonReturn:
            newTrigger = Self.defaultTrigger
        default:
            return
        }
        if newTrigger.isEmpty { newTrigger = Self.defaultTrigger }

        // Store nothing for the default, the same as "defaults delete"
        if newTrigger == Self.defaultTrigger {
            UserDefaults.standard.removeObject(forKey: "trigger")
        } else {
            UserDefaults.standard.set(newTrigger, forKey: "trigger")
        }
        trigger = newTrigger
        triggerLabel.title = "Trigger: \(trigger)"
        keyTap.setTrigger(trigger)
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
