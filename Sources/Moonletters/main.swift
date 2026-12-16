import AppKit
import MoonlettersCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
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
        menu.addItem(NSMenuItem(title: "Quit Moonletters", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu

        startWhenTrusted()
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
