import AppKit
import MoonlettersCore

// A borderless list of matches by the caret. It never takes focus, so typing stays in the app underneath.
final class PopupPanel: NSPanel {
    private let rowHeight: CGFloat = 28
    private let width: CGFloat = 280
    private let padding: CGFloat = 5
    private let background = NSVisualEffectView()
    private var placedAbove = false

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        background.material = .popover
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 8
        background.layer?.masksToBounds = true
        contentView = background
    }

    func update(matches: [Match], selected: Int) {
        let height = CGFloat(matches.count) * rowHeight + padding * 2
        background.subviews.forEach { $0.removeFromSuperview() }
        for (row, match) in matches.enumerated() {
            let rowFrame = NSRect(
                x: padding, y: height - padding - CGFloat(row + 1) * rowHeight,
                width: width - padding * 2, height: rowHeight
            )
            background.addSubview(RowView(frame: rowFrame, match: match, selected: row == selected))
        }

        // Keep the edge nearest the caret still as the list grows and shrinks
        var newFrame = frame
        if !placedAbove { newFrame.origin.y = frame.maxY - height }
        newFrame.size = NSSize(width: width, height: height)
        setFrame(newFrame, display: true)
    }

    // Shows the list under the caret, or above it when there is no room below
    func present(near caret: NSRect) {
        let screen = NSScreen.screens.first { $0.frame.contains(caret.origin) } ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        var origin = NSPoint(x: caret.minX, y: caret.minY - frame.height - 4)
        placedAbove = origin.y < visible.minY
        if placedAbove { origin.y = caret.maxY + 4 }
        origin.x = min(max(origin.x, visible.minX), visible.maxX - width)
        setFrameOrigin(origin)
        orderFrontRegardless()
    }
}

private final class RowView: NSView {
    init(frame: NSRect, match: Match, selected: Bool) {
        super.init(frame: frame)
        wantsLayer = true
        if selected {
            layer?.backgroundColor = NSColor.selectedContentBackgroundColor.cgColor
            layer?.cornerRadius = 5
        }

        let text = NSMutableAttributedString(string: match.emoji + "  ", attributes: [.font: NSFont.systemFont(ofSize: 17)])
        text.append(NSAttributedString(
            string: ":\(match.shortcode):",
            attributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: selected ? NSColor.white : NSColor.labelColor]
        ))
        let label = NSTextField(labelWithAttributedString: text)
        label.lineBreakMode = .byTruncatingTail
        let labelHeight = label.fittingSize.height
        label.frame = NSRect(x: 8, y: (frame.height - labelHeight) / 2, width: frame.width - 16, height: labelHeight)
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("not used")
    }
}
