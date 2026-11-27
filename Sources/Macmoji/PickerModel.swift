import AppKit
import Combine

enum GridDirection {
    case left, right, up, down
}

final class PickerModel: ObservableObject {
    static let columns = 9

    @Published private(set) var results = EmojiResults.empty
    @Published private(set) var query = ""
    @Published var selectedIndex = 0
    @Published var hoveredIndex: Int?
    @Published private(set) var scrollRequest = ScrollRequest(index: 0, serial: 0)

    struct ScrollRequest: Equatable {
        let index: Int
        let serial: Int
    }

    var onChoose: (Emoji) -> Void = { _ in }
    weak var searchField: NSTextField?

    private let store: EmojiStore
    private var rows: [[Int]] = []

    init(store: EmojiStore) {
        self.store = store
    }

    var selectedEmoji: Emoji? {
        results.emojis.indices.contains(selectedIndex) ? results.emojis[selectedIndex] : nil
    }

    func setQuery(_ newQuery: String, updatingField: Bool = false) {
        if updatingField { searchField?.stringValue = newQuery }
        query = newQuery
        results = store.results(for: newQuery)
        hoveredIndex = nil
        rows = results.sections.flatMap { section in
            stride(from: section.indices.lowerBound, to: section.indices.upperBound, by: Self.columns).map { start in
                Array(start..<min(start + Self.columns, section.indices.upperBound))
            }
        }
        select(0)
    }

    func move(_ direction: GridDirection) {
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

    func chooseSelected() {
        if let selectedEmoji { onChoose(selectedEmoji) }
    }

    func choose(at index: Int) {
        guard results.emojis.indices.contains(index) else { return }
        onChoose(results.emojis[index])
    }

    private func select(_ index: Int) {
        selectedIndex = index
        scrollRequest = ScrollRequest(index: index, serial: scrollRequest.serial + 1)
    }
}
