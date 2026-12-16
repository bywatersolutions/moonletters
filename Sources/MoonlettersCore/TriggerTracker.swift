public enum TrackerEvent: Equatable {
    case none
    case activated
    case queryChanged(String)
    case cancelled
}

// Watches typed characters for the trigger string, then collects the query typed after it.
public struct TriggerTracker {
    public let trigger: String
    public private(set) var query: String?

    // The last few characters typed while idle, enough to spot the trigger
    private var recent = ""

    public init(trigger: String) {
        precondition(!trigger.isEmpty, "trigger must not be empty")
        self.trigger = trigger
    }

    public var isActive: Bool { query != nil }

    // The number of characters to delete to remove the trigger and query from the text
    public var typedLength: Int { trigger.count + (query?.count ?? 0) }

    public mutating func type(_ character: Character) -> TrackerEvent {
        if let query {
            if character.isLetter || character.isNumber || "_+-".contains(character) {
                self.query = query + String(character)
                return .queryChanged(self.query!)
            }
            self.query = nil
            recent = String(character)
            return .cancelled
        }

        recent.append(character)
        recent = String(recent.suffix(trigger.count))
        if recent == trigger {
            recent = ""
            query = ""
            return .activated
        }
        return .none
    }

    public mutating func backspace() -> TrackerEvent {
        guard let query else {
            if !recent.isEmpty { recent.removeLast() }
            return .none
        }
        if query.isEmpty {
            self.query = nil
            return .cancelled
        }
        self.query = String(query.dropLast())
        return .queryChanged(self.query!)
    }

    // For anything that moves the caret or leaves the text field: clicks, shortcuts, arrows, app switches
    @discardableResult
    public mutating func reset() -> TrackerEvent {
        recent = ""
        guard isActive else { return .none }
        query = nil
        return .cancelled
    }
}
