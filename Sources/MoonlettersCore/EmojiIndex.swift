import Foundation

public struct Emoji: Decodable {
    public let emoji: String
    public let name: String
    public let aliases: [String]
    public let tags: [String]

    private enum CodingKeys: String, CodingKey {
        case emoji, aliases, tags
        case name = "description"
    }
}

public struct Match: Equatable {
    public let emoji: String
    public let shortcode: String
}

public final class EmojiIndex {
    private let entries: [Emoji]
    // The words of each entry's name, split once up front since every search checks them
    private let nameWords: [[String]]
    private let names: [String: String]

    public init(entries: [Emoji]) {
        self.entries = entries
        nameWords = entries.map { $0.name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        names = Dictionary(entries.map { ($0.emoji, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    public convenience init(contentsOf url: URL) throws {
        let data = try Data(contentsOf: url)
        self.init(entries: try JSONDecoder().decode([Emoji].self, from: data))
    }

    // Every emoji in the data's order, which groups them by category
    public var all: [Match] {
        entries.map { Match(emoji: $0.emoji, shortcode: $0.aliases[0]) }
    }

    // The full name, like "grinning face with smiling eyes"
    public func name(of emoji: String) -> String {
        names[emoji] ?? ""
    }

    // Every word of the query must match. Alias prefix matches rank first, then alias substring matches,
    // then tag prefix matches, then prefixes of words in the full name.
    // Within a rank, shorter aliases win so 'smi' offers 'smile' before 'smile_cat'.
    public func search(_ query: String, limit: Int = 8) -> [Match] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }

        var scored: [(rank: Int, length: Int, order: Int, match: Match)] = []
        for (order, entry) in entries.enumerated() {
            var rank = 0
            var shortcode: String?
            var matchesEveryWord = true
            for word in words {
                guard let wordMatch = match(word, entryAt: order) else {
                    matchesEveryWord = false
                    break
                }
                rank = max(rank, wordMatch.rank)
                shortcode = shortcode ?? wordMatch.alias
            }
            guard matchesEveryWord, let alias = shortcode ?? entry.aliases.first else { continue }
            scored.append((rank, alias.count, order, Match(emoji: entry.emoji, shortcode: alias)))
        }
        scored.sort { ($0.rank, $0.length, $0.order) < ($1.rank, $1.length, $1.order) }
        return scored.prefix(limit).map(\.match)
    }

    // How well one query word matches an entry, and the alias it matched if it matched one
    private func match(_ word: String, entryAt position: Int) -> (rank: Int, alias: String?)? {
        let entry = entries[position]
        var best: (rank: Int, alias: String)?
        for alias in entry.aliases {
            let rank: Int
            if alias.hasPrefix(word) {
                rank = 0
            } else if alias.contains(word) {
                rank = 1
            } else {
                continue
            }
            if best == nil || (rank, alias.count) < (best!.rank, best!.alias.count) {
                best = (rank, alias)
            }
        }
        if let best { return best }
        if entry.tags.contains(where: { $0.hasPrefix(word) }) { return (2, nil) }
        if nameWords[position].contains(where: { $0.hasPrefix(word) }) { return (3, nil) }
        return nil
    }
}
