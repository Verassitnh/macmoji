import AppKit
import CoreText

public struct Emoji: Decodable, Hashable {
    public let character: String
    public let name: String
    public let category: String
    public let aliases: [String]
    public let tags: [String]

    public var shortcode: String { aliases.first.map { ":\($0):" } ?? "" }

    enum CodingKeys: String, CodingKey {
        case character = "e", name = "n", category = "c", aliases = "a", tags = "t"
    }
}

public struct EmojiSection: Identifiable {
    public let title: String
    public let indices: Range<Int>
    public var id: String { title }

    public init(title: String, indices: Range<Int>) {
        self.title = title
        self.indices = indices
    }
}

public struct EmojiResults {
    public let emojis: [Emoji]
    public let sections: [EmojiSection]

    public init(emojis: [Emoji], sections: [EmojiSection]) {
        self.emojis = emojis
        self.sections = sections
    }

    public static let empty = EmojiResults(emojis: [], sections: [])
}

public final class EmojiStore {
    private struct SearchEntry {
        let emoji: Emoji
        let order: Int
        let name: String
        let aliases: [String]
        let primaryWords: [String]
        let tags: [String]
    }

    private let entries: [SearchEntry]
    private let byShortcode: [String: Emoji]
    private let byCharacter: [String: Emoji]
    public static let recentSectionTitle = "Frequently Used"
    private let recentsKey = "RecentEmojis"
    private let maxRecents = 18

    public convenience init(bundle: Bundle = .main) {
        self.init(url: bundle.url(forResource: "emoji", withExtension: "json"))
    }

    public init(url: URL?) {
        let data = url.flatMap { try? Data(contentsOf: $0) }
        let decoded = data.flatMap { try? JSONDecoder().decode([Emoji].self, from: $0) } ?? []
        let supported = decoded.filter(Self.isRenderable)

        entries = supported.enumerated().map { order, emoji in
            let name = Self.normalize(emoji.name)
            let aliases = emoji.aliases.map(Self.normalize)
            let primaryWords = ([name] + aliases).flatMap { $0.split(separator: "_").map(String.init) }
            return SearchEntry(
                emoji: emoji,
                order: order,
                name: name,
                aliases: aliases,
                primaryWords: primaryWords,
                tags: emoji.tags.map(Self.normalize)
            )
        }

        var lookup: [String: Emoji] = [:]
        for entry in entries {
            for alias in entry.aliases where lookup[alias] == nil { lookup[alias] = entry.emoji }
        }
        for entry in entries where lookup[entry.name] == nil { lookup[entry.name] = entry.emoji }
        byShortcode = lookup
        byCharacter = Dictionary(entries.map { (Self.withoutVariationSelectors($0.emoji.character), $0.emoji) }, uniquingKeysWith: { first, _ in first })
    }

    public func emoji(forCharacter character: String) -> Emoji? {
        byCharacter[Self.withoutVariationSelectors(character)]
    }

    private static func withoutVariationSelectors(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { $0.value != 0xFE0F && $0.value != 0xFE0E }))
    }

    public static func normalize(_ text: String) -> String {
        let lowered = text.lowercased().replacingOccurrences(of: "’", with: "'")
        let sign = lowered.first.flatMap { "+-".contains($0) ? String($0) : nil } ?? ""
        let words = lowered.dropFirst(sign.count)
            .split(whereSeparator: { $0 == " " || $0 == "_" || $0 == "-" || $0 == ":" })
        return sign + words.joined(separator: "_")
    }

    public func exactMatch(for shortcode: String) -> Emoji? {
        byShortcode[Self.normalize(shortcode)]
    }

    public func results(for query: String) -> EmojiResults {
        let normalizedQuery = Self.normalize(query)
        return normalizedQuery.isEmpty ? browseResults() : searchResults(for: normalizedQuery)
    }

    public func recordUse(of emoji: Emoji) {
        var recents = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
        recents.removeAll { $0 == emoji.character }
        recents.insert(emoji.character, at: 0)
        UserDefaults.standard.set(Array(recents.prefix(maxRecents)), forKey: recentsKey)
    }

    private func browseResults() -> EmojiResults {
        var emojis: [Emoji] = []
        var sections: [EmojiSection] = []

        func appendSection(_ title: String, _ members: [Emoji]) {
            guard !members.isEmpty else { return }
            sections.append(EmojiSection(title: title, indices: emojis.count..<(emojis.count + members.count)))
            emojis.append(contentsOf: members)
        }

        let byCharacter = Dictionary(entries.map { ($0.emoji.character, $0.emoji) }, uniquingKeysWith: { first, _ in first })
        let recents = (UserDefaults.standard.stringArray(forKey: recentsKey) ?? []).compactMap { byCharacter[$0] }
        appendSection(Self.recentSectionTitle, recents)

        var categoryOrder: [String] = []
        var byCategory: [String: [Emoji]] = [:]
        for entry in entries {
            if byCategory[entry.emoji.category] == nil { categoryOrder.append(entry.emoji.category) }
            byCategory[entry.emoji.category, default: []].append(entry.emoji)
        }
        for category in categoryOrder { appendSection(category, byCategory[category] ?? []) }

        return EmojiResults(emojis: emojis, sections: sections)
    }

    private func searchResults(for query: String) -> EmojiResults {
        let words = query.split(separator: "_").map(String.init)
        let ranked = entries
            .compactMap { entry in score(entry, query: query, words: words).map { (entry, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.order < $1.0.order }
            .map(\.0.emoji)
        let sections = ranked.isEmpty ? [] : [EmojiSection(title: "Results", indices: 0..<ranked.count)]
        return EmojiResults(emojis: ranked, sections: sections)
    }

    private func score(_ entry: SearchEntry, query: String, words: [String]) -> Int? {
        if entry.aliases.contains(query) { return 1000 }
        if entry.name == query { return 950 }
        if entry.aliases.contains(where: { $0.hasPrefix(query) }) { return 800 }
        if entry.name.hasPrefix(query) { return 750 }

        var total = 0
        for word in words {
            if entry.primaryWords.contains(word) {
                total += 60
            } else if entry.primaryWords.contains(where: { $0.hasPrefix(word) }) {
                total += 40
            } else if entry.tags.contains(where: { $0.hasPrefix(word) }) {
                total += 20
            } else if entry.name.contains(word) || entry.aliases.contains(where: { $0.contains(word) }) {
                total += 5
            } else {
                return nil
            }
        }
        return total
    }

    private static let emojiFont = CTFontCreateWithName("AppleColorEmoji" as CFString, 24, nil)

    private static func isRenderable(_ emoji: Emoji) -> Bool {
        let attributed = NSAttributedString(string: emoji.character, attributes: [.font: emojiFont])
        let line = CTLineCreateWithAttributedString(attributed)
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        var visibleGlyphs = 0
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            var advances = [CGSize](repeating: .zero, count: count)
            CTRunGetAdvances(run, CFRange(location: 0, length: count), &advances)
            for (glyph, advance) in zip(glyphs, advances) {
                if glyph == 0 { return false }
                if advance.width > 0 { visibleGlyphs += 1 }
            }
        }
        return visibleGlyphs == 1
    }
}
