import AppKit
import MoonlettersCore

// A window for finding emoji by any word of their name, for when the shortcode doesn't come to mind.
@MainActor
final class SearchWindow: NSPanel, NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let index: EmojiIndex
    private let onPick: (String) -> Void
    private let searchField = NSSearchField()
    private let tableView = NSTableView()
    private var matches: [Match] = []

    init(index: EmojiIndex, onPick: @escaping (String) -> Void) {
        self.index = index
        self.onPick = onPick
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 440),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: true
        )
        title = "Search Emoji"
        level = .floating
        hidesOnDeactivate = true
        isReleasedWhenClosed = false
        delegate = self

        searchField.placeholderString = "Search by name or keyword"
        searchField.delegate = self

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("emoji"))
        column.width = 380
        tableView.addTableColumn(column)
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.headerView = nil
        tableView.rowHeight = 36
        tableView.style = .plain
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(pickClickedRow)
        // Keep typing in the search field even after a click in the list
        tableView.refusesFirstResponder = true

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true

        let content = NSView()
        for view in [searchField, scrollView] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: content.topAnchor, constant: 10),
            searchField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 10),
            searchField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -10),
            scrollView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        contentView = content
    }

    func show() {
        searchField.stringValue = ""
        refresh()
        if !isVisible { center() }
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        makeFirstResponder(searchField)
    }

    // An empty search lists everything, for browsing
    private func refresh() {
        let query = searchField.stringValue
        matches = query.allSatisfy(\.isWhitespace) ? index.all : index.search(query, limit: .max)
        tableView.reloadData()
        if !matches.isEmpty { select(row: 0) }
    }

    private func select(row: Int) {
        tableView.selectRowIndexes([row], byExtendingSelection: false)
        tableView.scrollRowToVisible(row)
    }

    private func pick(row: Int) {
        guard matches.indices.contains(row) else { return }
        let emoji = matches[row].emoji
        orderOut(nil)
        // Hand the keyboard back to the app that was in use, so the emoji goes there
        NSApp.hide(nil)
        onPick(emoji)
    }

    @objc private func pickClickedRow() {
        pick(row: tableView.clickedRow)
    }

    func controlTextDidChange(_ obj: Notification) {
        refresh()
    }

    // Arrows, Return and Esc act on the list while the search field has the keyboard
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.moveUp(_:)):
            if !matches.isEmpty { select(row: max(tableView.selectedRow - 1, 0)) }
        case #selector(NSResponder.moveDown(_:)):
            if !matches.isEmpty { select(row: min(tableView.selectedRow + 1, matches.count - 1)) }
        case #selector(NSResponder.insertNewline(_:)):
            pick(row: tableView.selectedRow)
        case #selector(NSResponder.cancelOperation(_:)):
            close()
        default:
            return false
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.hide(nil)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        matches.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: ResultCell.identifier, owner: nil) as? ResultCell ?? ResultCell()
        cell.show(matches[row], name: index.name(of: matches[row].emoji))
        return cell
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        EmphasizedRowView()
    }
}

// The search field keeps the keyboard, so draw the selected row as if the list had it
private final class EmphasizedRowView: NSTableRowView {
    override var isEmphasized: Bool {
        get { true }
        set {}
    }
}

private final class ResultCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("ResultCell")

    private let emojiLabel = NSTextField(labelWithString: "")
    private let nameLabel = NSTextField(labelWithString: "")
    private let shortcodeLabel = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        emojiLabel.font = .systemFont(ofSize: 22)
        nameLabel.font = .systemFont(ofSize: 13)
        nameLabel.lineBreakMode = .byTruncatingTail
        shortcodeLabel.font = .systemFont(ofSize: 11)
        shortcodeLabel.lineBreakMode = .byTruncatingTail

        let text = NSStackView(views: [nameLabel, shortcodeLabel])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        let row = NSStackView(views: [emojiLabel, text])
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        updateColors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ match: Match, name: String) {
        emojiLabel.stringValue = match.emoji
        nameLabel.stringValue = name
        shortcodeLabel.stringValue = ":\(match.shortcode):"
    }

    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { updateColors() }
    }

    // Light text on the selected row's accent color, normal colors elsewhere
    private func updateColors() {
        let selected = backgroundStyle == .emphasized
        nameLabel.textColor = selected ? .alternateSelectedControlTextColor : .labelColor
        shortcodeLabel.textColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
    }
}
