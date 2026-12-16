import Foundation

public struct Emoji: Decodable {
    public let emoji: String
    public let aliases: [String]
    public let tags: [String]
}

public struct Match: Equatable {
    public let emoji: String
    public let shortcode: String
}

public final class EmojiIndex {
    private let entries: [Emoji]

    public init(entries: [Emoji]) {
        self.entries = entries
    }

    public convenience init(contentsOf url: URL) throws {
        let data = try Data(contentsOf: url)
        self.init(entries: try JSONDecoder().decode([Emoji].self, from: data))
    }

    // Alias prefix matches rank first, then alias substring matches, then tag prefix matches.
    // Within a rank, shorter aliases win so 'smi' offers 'smile' before 'smile_cat'.
    public func search(_ query: String, limit: Int = 8) -> [Match] {
        let query = query.lowercased()
        guard !query.isEmpty else { return [] }

        var scored: [(rank: Int, length: Int, order: Int, match: Match)] = []
        for (order, entry) in entries.enumerated() {
            var best: (rank: Int, alias: String)?
            for alias in entry.aliases {
                let rank: Int
                if alias.hasPrefix(query) {
                    rank = 0
                } else if alias.contains(query) {
                    rank = 1
                } else {
                    continue
                }
                if best == nil || (rank, alias.count) < (best!.rank, best!.alias.count) {
                    best = (rank, alias)
                }
            }
            if best == nil, entry.tags.contains(where: { $0.hasPrefix(query) }), let alias = entry.aliases.first {
                best = (2, alias)
            }
            if let best {
                scored.append((best.rank, best.alias.count, order, Match(emoji: entry.emoji, shortcode: best.alias)))
            }
        }
        scored.sort { ($0.rank, $0.length, $0.order) < ($1.rank, $1.length, $1.order) }
        return scored.prefix(limit).map(\.match)
    }
}
