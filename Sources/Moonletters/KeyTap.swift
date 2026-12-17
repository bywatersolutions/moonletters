import AppKit
import Carbon.HIToolbox
import MoonlettersCore

// Watches every key press system-wide, drives the popup, and types the chosen emoji.
@MainActor
final class KeyTap {
    private var tracker: TriggerTracker
    private let index: EmojiIndex
    private let popup = PopupPanel()
    private var matches: [Match] = []
    private var selected = 0
    private var hasMovedSelection = false
    private var tap: CFMachPort?

    // Marks the events we post so the tap lets them through untouched
    private static let syntheticMarker: Int64 = 0x4D4F_4F4E

    init(trigger: String, index: EmojiIndex) {
        tracker = TriggerTracker(trigger: trigger)
        self.index = index
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                self?.cancel()
                Self.exposeTextFields(of: app)
            }
        }
    }

    // Bundle id prefixes of Firefox and Chrome
    private static let enhancedInterfaceApps = ["org.mozilla.", "com.google.Chrome"]

    // Firefox and Chrome only show other apps their text fields, and where the caret is, after an assistive app asks
    // for their enhanced interface the way VoiceOver does. That takes a moment, so ask as soon as one comes to the front.
    private static func exposeTextFields(of app: NSRunningApplication?) {
        guard let app, let bundleID = app.bundleIdentifier, enhancedInterfaceApps.contains(where: bundleID.hasPrefix)
        else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.25)
        AXUIElementSetAttributeValue(element, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    func setTrigger(_ trigger: String) {
        cancel()
        tracker = TriggerTracker(trigger: trigger)
    }

    func start() {
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
            | CGEventMask(1 << CGEventType.leftMouseDown.rawValue)
            | CGEventMask(1 << CGEventType.rightMouseDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            let keyTap = Unmanaged<KeyTap>.fromOpaque(userInfo!).takeUnretainedValue()
            let swallow = MainActor.assumeIsolated { keyTap.handle(type: type, event: event) }
            return swallow ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            NSLog("Moonletters: could not create the event tap")
            return
        }
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        Self.exposeTextFields(of: NSWorkspace.shared.frontmostApplication)
    }

    // Returns true to swallow the event so the app underneath never sees it
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .leftMouseDown, .rightMouseDown:
            cancel()
            return false
        case .keyDown:
            break
        default:
            return false
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticMarker { return false }
        // Typing in our own windows, like the trigger dialog, is never a trigger
        if NSApp.isActive { return false }

        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        if popup.isVisible {
            switch keyCode {
            case kVK_UpArrow:
                moveSelection(by: -1)
                return true
            case kVK_DownArrow:
                moveSelection(by: 1)
                return true
            case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab:
                // With nothing typed after the trigger, these keep their usual meaning unless an emoji was chosen
                // with the arrows, so a line that ends in the trigger, like a ":::" Markdown fence, still works
                if tracker.query == "" && !hasMovedSelection {
                    cancel()
                    return false
                }
                insertSelection()
                return true
            case kVK_Escape:
                cancel()
                return true
            default:
                break
            }
        }

        if event.flags.contains(.maskCommand) || event.flags.contains(.maskControl) {
            cancel()
            return false
        }
        if keyCode == kVK_Delete {
            apply(tracker.backspace())
            return false
        }

        var length = 0
        var buffer = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(maxStringLength: buffer.count, actualStringLength: &length, unicodeString: &buffer)
        let text = String(utf16CodeUnits: buffer, count: length)

        // Arrows, function keys and other non-text keys move the caret or act on their own, so stop tracking
        let isTextKey = !text.isEmpty && !text.unicodeScalars.contains {
            $0.value < 0x20 || $0.value == 0x7F || (0xF700...0xF8FF).contains($0.value)
        }
        guard isTextKey else {
            cancel()
            return false
        }
        for character in text { apply(tracker.type(character)) }
        return false
    }

    private func apply(_ event: TrackerEvent) {
        switch event {
        case .none:
            return
        case .cancelled:
            hidePopup()
        case .activated:
            showMatches(for: "")
        case .queryChanged(let query):
            showMatches(for: query)
        }
    }

    private func showMatches(for query: String) {
        // Right after the trigger, before any letters, offer the first few emoji to choose from with the arrows
        matches = query.isEmpty ? Array(index.all.prefix(8)) : index.search(query)
        selected = 0
        hasMovedSelection = false
        guard !matches.isEmpty else {
            hidePopup()
            return
        }
        popup.update(matches: matches, selected: selected)
        if !popup.isVisible {
            // Finding the caret asks the focused app over Accessibility, which can be slow, so keep it out of the tap callback
            DispatchQueue.main.async { [self] in
                guard tracker.isActive, !matches.isEmpty else { return }
                popup.present(near: caretRect() ?? NSRect(origin: NSEvent.mouseLocation, size: .zero))
            }
        }
    }

    private func cancel() {
        apply(tracker.reset())
    }

    private func hidePopup() {
        matches = []
        popup.orderOut(nil)
    }

    private func moveSelection(by offset: Int) {
        selected = (selected + offset + matches.count) % matches.count
        hasMovedSelection = true
        popup.update(matches: matches, selected: selected)
    }

    private func insertSelection() {
        let emoji = matches[selected].emoji
        let deleteCount = tracker.typedLength
        cancel()
        // Post after the tap callback returns so the swallowed Return is fully done first
        DispatchQueue.main.async {
            for _ in 0..<deleteCount { Self.post(keyCode: CGKeyCode(kVK_Delete)) }
            Self.post(keyCode: CGKeyCode(kVK_ANSI_A), text: emoji)
        }
    }

    // Types text into the frontmost app
    func type(_ text: String) {
        Self.post(keyCode: CGKeyCode(kVK_ANSI_A), text: text)
    }

    private static func post(keyCode: CGKeyCode, text: String? = nil) {
        for keyDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: keyDown)!
            event.flags = []
            if let text {
                let utf16 = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
            }
            event.setIntegerValueField(.eventSourceUserData, value: syntheticMarker)
            event.post(tap: .cgSessionEventTap)
        }
    }

    // The caret's screen rectangle in Cocoa coordinates, when the focused app reports it over Accessibility
    private func caretRect() -> NSRect? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.25)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused) == .success
        else { return nil }
        let element = focused as! AXUIElement
        var range: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success
        else { return nil }
        var bounds: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, kAXBoundsForRangeParameterizedAttribute as CFString, range!, &bounds
        ) == .success else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(bounds as! AXValue, .cgRect, &rect), rect.height > 0 else { return nil }

        // Accessibility measures down from the top of the main screen, Cocoa up from the bottom
        let screenHeight = NSScreen.screens[0].frame.height
        return NSRect(x: rect.minX, y: screenHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
