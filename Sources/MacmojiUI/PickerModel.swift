import AppKit
import Combine
import MacmojiCore

public protocol SuggestionRequest: AnyObject {
    func cancel()
}

public protocol SuggestionProvider: AnyObject {
    var isAvailable: Bool { get }
    func suggestions(for phrase: String, completion: @escaping ([String]) -> Void) -> SuggestionRequest?
}

public final class PickerModel: ObservableObject, EmojiResultsSource {
    public static let columns = 9

    @Published public private(set) var results = EmojiResults.empty
    @Published public private(set) var resultsVersion = 0
    @Published public private(set) var query = ""
    @Published public private(set) var isSuggesting = false
    @Published public private(set) var selectedIndex = 0
    @Published public private(set) var hoveredIndex: Int?
    @Published private(set) var scrollRequest = ScrollRequest(index: 0, serial: 0)

    struct ScrollRequest: Equatable {
        let index: Int
        let serial: Int
    }

    public let isBrowsing: Bool
    public var onClick: (Emoji) -> Void = { _ in }
    weak var searchField: NSTextField?

    public let store: EmojiStore
    private let suggestionProvider: SuggestionProvider
    private let suggestionDelay: TimeInterval
    private let minSuggestionQueryLength = 3
    private var rows: [[Int]] = []
    private var pendingSuggestion: DispatchWorkItem?
    private var suggestionRequest: SuggestionRequest?

    public init(store: EmojiStore, suggestionProvider: SuggestionProvider, isBrowsing: Bool, suggestionDelay: TimeInterval = 0.4) {
        self.store = store
        self.suggestionProvider = suggestionProvider
        self.isBrowsing = isBrowsing
        self.suggestionDelay = suggestionDelay
    }

    public func snapshot(suggestionProvider: SuggestionProvider) -> PickerModel {
        let copy = PickerModel(store: store, suggestionProvider: suggestionProvider, isBrowsing: isBrowsing, suggestionDelay: suggestionDelay)
        copy.query = query
        copy.apply(results)
        copy.resultsVersion = resultsVersion
        copy.isSuggesting = isSuggesting
        copy.selectedIndex = selectedIndex
        copy.hoveredIndex = hoveredIndex
        return copy
    }

    public var hasResults: Bool { !results.emojis.isEmpty }

    public var selectedEmoji: String? { selectedItem?.character }

    public var selectedItem: Emoji? {
        results.emojis.indices.contains(selectedIndex) ? results.emojis[selectedIndex] : nil
    }

    public var shownEmoji: Emoji? {
        let index = hoveredIndex ?? selectedIndex
        return results.emojis.indices.contains(index) ? results.emojis[index] : nil
    }

    public var searchText: String? { searchField?.stringValue }

    public func search(_ newQuery: String) {
        query = newQuery
        hoveredIndex = nil
        apply(store.results(for: newQuery))
        select(0)
        requestSuggestions(for: newQuery)
    }

    public func setSearchText(_ text: String) {
        searchField?.stringValue = text
        search(text)
    }

    public func hover(_ index: Int?) {
        hoveredIndex = index.flatMap { results.emojis.indices.contains($0) ? $0 : nil }
    }

    public func moveSelection(_ direction: GridDirection) {
        guard !results.emojis.isEmpty else { return }
        switch direction {
        case .left:
            select(max(0, selectedIndex - 1))
        case .right:
            select(min(results.emojis.count - 1, selectedIndex + 1))
        case .up, .down:
            guard let rowIndex = rows.firstIndex(where: { $0.contains(selectedIndex) }) else { return }
            let column = rows[rowIndex].firstIndex(of: selectedIndex) ?? 0
            let targetRow = rowIndex + (direction == .up ? -1 : 1)
            guard rows.indices.contains(targetRow) else { return }
            select(rows[targetRow][min(column, rows[targetRow].count - 1)])
        }
    }

    public func resolve(shortcode: String) -> String? {
        store.exactMatch(for: shortcode)?.character
    }

    public func recordUse(of character: String) {
        if let emoji = store.emoji(forCharacter: character) { store.recordUse(of: emoji) }
    }

    public func click(at index: Int) {
        guard results.emojis.indices.contains(index) else { return }
        onClick(results.emojis[index])
    }

    public func cancelSuggestions() {
        pendingSuggestion?.cancel()
        pendingSuggestion = nil
        suggestionRequest?.cancel()
        suggestionRequest = nil
        isSuggesting = false
    }

    private func requestSuggestions(for query: String) {
        cancelSuggestions()
        let phrase = query.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
        guard phrase.count >= minSuggestionQueryLength, suggestionProvider.isAvailable else { return }

        isSuggesting = true
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.suggestionRequest = self.suggestionProvider.suggestions(for: phrase) { [weak self] characters in
                guard let self, self.query == query else { return }
                self.isSuggesting = false
                self.appendSuggestions(characters)
            }
        }
        pendingSuggestion = work
        DispatchQueue.main.asyncAfter(deadline: .now() + suggestionDelay, execute: work)
    }

    private func appendSuggestions(_ characters: [String]) {
        let shown = Set(results.emojis.map(\.character))
        var seen = Set<String>()
        let extra = characters.compactMap(store.emoji(forCharacter:)).filter { emoji in
            !shown.contains(emoji.character) && seen.insert(emoji.character).inserted
        }
        guard !extra.isEmpty else { return }

        let wasEmpty = results.emojis.isEmpty
        let start = results.emojis.count
        apply(EmojiResults(
            emojis: results.emojis + extra,
            sections: results.sections + [EmojiSection(title: Self.suggestedSectionTitle, indices: start..<(start + extra.count))]
        ), replacingExisting: wasEmpty)
        if wasEmpty { select(0) }
    }

    public static let suggestedSectionTitle = "Suggested"

    private func apply(_ newResults: EmojiResults, replacingExisting: Bool = true) {
        results = newResults
        if replacingExisting { resultsVersion += 1 }
        if let hoveredIndex, !newResults.emojis.indices.contains(hoveredIndex) { self.hoveredIndex = nil }
        rows = newResults.sections.flatMap { section in
            stride(from: section.indices.lowerBound, to: section.indices.upperBound, by: Self.columns).map { start in
                Array(start..<min(start + Self.columns, section.indices.upperBound))
            }
        }
    }

    private func select(_ index: Int) {
        selectedIndex = index
        scrollRequest = ScrollRequest(index: index, serial: scrollRequest.serial + 1)
    }
}
