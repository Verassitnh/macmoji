import AppKit
import MacmojiCore
import SwiftUI

public enum PickerMetrics {
    public static let cellSize: CGFloat = 34
    public static let cellSpacing: CGFloat = 2
    public static let gridPadding: CGFloat = 8
    public static let width = CGFloat(PickerModel.columns) * cellSize
        + CGFloat(PickerModel.columns - 1) * cellSpacing
        + gridPadding * 2
    public static let browsingHeight: CGFloat = 372
    public static let suggestionsHeight: CGFloat = 236
    public static let footerHeight: CGFloat = 52
    public static let cornerRadius: CGFloat = 14

    public static func height(browsing: Bool) -> CGFloat {
        browsing ? browsingHeight : suggestionsHeight
    }
}

public final class RenderProbe {
    public struct Cell: Equatable {
        public let index: Int
        public let emoji: String
        public let isSelected: Bool
        public let isHovered: Bool
        public let frame: CGRect
    }

    public struct Footer: Equatable {
        public let emoji: Emoji?
        public let frame: CGRect
    }

    public private(set) var cells: [Int: Cell] = [:]
    public private(set) var viewport: CGRect = .zero
    public private(set) var footer: Footer?
    public private(set) var showsEmptyState = false

    public init() {}

    fileprivate func record(cells: [Int: Cell]) { self.cells = cells }
    fileprivate func record(viewport: CGRect) { self.viewport = viewport }
    fileprivate func record(footer: Footer?) { self.footer = footer }
    fileprivate func record(showsEmptyState: Bool) { self.showsEmptyState = showsEmptyState }
}

private struct CellReports: PreferenceKey {
    static let defaultValue: [Int: RenderProbe.Cell] = [:]
    static func reduce(value: inout [Int: RenderProbe.Cell], nextValue: () -> [Int: RenderProbe.Cell]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct ViewportReport: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

private struct FooterReport: PreferenceKey {
    static let defaultValue: RenderProbe.Footer? = nil
    static func reduce(value: inout RenderProbe.Footer?, nextValue: () -> RenderProbe.Footer?) {
        value = nextValue() ?? value
    }
}

private struct EmptyStateReport: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

public struct PickerView: View {
    @ObservedObject var model: PickerModel
    private let probe: RenderProbe?
    private let topAnchor = -1

    public init(model: PickerModel, probe: RenderProbe? = nil) {
        self.model = model
        self.probe = probe
    }

    public var body: some View {
        VStack(spacing: 0) {
            if model.isBrowsing {
                searchBar
                Divider()
            }
            if model.results.emojis.isEmpty {
                emptyState
            } else {
                grid
            }
            Divider()
            PickerFooter(emoji: model.shownEmoji)
                .report(FooterReport.self, when: probe != nil) { [shown = model.shownEmoji] frame in RenderProbe.Footer(emoji: shown, frame: frame) }
        }
        .frame(width: PickerMetrics.width, height: PickerMetrics.height(browsing: model.isBrowsing))
        .onPreferenceChange(CellReports.self) { [probe] in probe?.record(cells: $0) }
        .onPreferenceChange(ViewportReport.self) { [probe] in probe?.record(viewport: $0) }
        .onPreferenceChange(FooterReport.self) { [probe] in probe?.record(footer: $0) }
        .onPreferenceChange(EmptyStateReport.self) { [probe] in probe?.record(showsEmptyState: $0) }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
            SearchField(model: model)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    private var grid: some View {
        ScrollViewReader { proxy in
            ScrollView {
                Color.clear.frame(height: 0).id(topAnchor)
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(PickerMetrics.cellSize), spacing: PickerMetrics.cellSpacing), count: PickerModel.columns),
                    alignment: .leading,
                    spacing: PickerMetrics.cellSpacing
                ) {
                    ForEach(model.results.sections) { section in
                        Section {
                            ForEach(section.indices, id: \.self) { index in
                                cell(at: index)
                            }
                        } header: {
                            sectionHeader(section.title)
                        }
                    }
                }
                .padding(.horizontal, PickerMetrics.gridPadding)
                .padding(.bottom, PickerMetrics.gridPadding)
            }
            .report(ViewportReport.self, when: probe != nil) { $0 }
            .onChange(of: model.scrollRequest) { _, request in
                reveal(request, with: proxy)
            }
        }
        .id(model.resultsVersion)
    }

    private func reveal(_ request: PickerModel.ScrollRequest, with proxy: ScrollViewProxy) {
        if request.index < PickerModel.columns {
            proxy.scrollTo(topAnchor, anchor: .top)
        } else {
            proxy.scrollTo(request.index)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .padding(.top, 10)
            .padding(.bottom, 2)
    }

    private func cell(at index: Int) -> some View {
        let emoji = model.results.emojis[index].character
        let isSelected = index == model.selectedIndex
        let isHovered = index == model.hoveredIndex
        return EmojiCell(
            emoji: emoji,
            isSelected: isSelected,
            isHovered: isHovered,
            onHover: { inside in
                if inside {
                    model.hover(index)
                } else if model.hoveredIndex == index {
                    model.hover(nil)
                }
            },
            onTap: { model.click(at: index) }
        )
        .report(CellReports.self, when: probe != nil) { frame in
            [index: RenderProbe.Cell(index: index, emoji: emoji, isSelected: isSelected, isHovered: isHovered, frame: frame)]
        }
        .id(index)
    }

    private var emptyState: some View {
        VStack(spacing: 4) {
            if model.isSuggesting {
                ProgressView().controlSize(.small)
            } else {
                Text("No emoji found")
                    .font(.system(size: 13, weight: .medium))
                Text("Try a different word, like “heart” or “party”.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preference(key: EmptyStateReport.self, value: true)
    }
}

public struct EmojiCell: View, Equatable {
    public let emoji: String
    public let isSelected: Bool
    public let isHovered: Bool
    let onHover: (Bool) -> Void
    let onTap: () -> Void

    public init(emoji: String, isSelected: Bool, isHovered: Bool, onHover: @escaping (Bool) -> Void = { _ in }, onTap: @escaping () -> Void = {}) {
        self.emoji = emoji
        self.isSelected = isSelected
        self.isHovered = isHovered
        self.onHover = onHover
        self.onTap = onTap
    }

    public static func == (lhs: EmojiCell, rhs: EmojiCell) -> Bool {
        lhs.emoji == rhs.emoji && lhs.isSelected == rhs.isSelected && lhs.isHovered == rhs.isHovered
    }

    public var body: some View {
        Text(emoji)
            .font(.system(size: 24))
            .frame(width: PickerMetrics.cellSize, height: PickerMetrics.cellSize)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.3) : Color.primary.opacity(isHovered ? 0.08 : 0))
            )
            .contentShape(Rectangle())
            .onHover(perform: onHover)
            .onTapGesture(perform: onTap)
    }
}

public struct PickerFooter: View {
    public let emoji: Emoji?

    public init(emoji: Emoji?) {
        self.emoji = emoji
    }

    public var body: some View {
        HStack(spacing: 10) {
            if let emoji {
                Text(emoji.character).font(.system(size: 26))
                VStack(alignment: .leading, spacing: 1) {
                    Text(emoji.name.prefix(1).uppercased() + emoji.name.dropFirst())
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(emoji.shortcode)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text("↩")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .frame(width: PickerMetrics.width, height: PickerMetrics.footerHeight, alignment: .leading)
    }
}

private extension View {
    @ViewBuilder
    func report<Key: PreferenceKey>(_ key: Key.Type, when enabled: Bool, value: @escaping (CGRect) -> Key.Value) -> some View {
        if enabled {
            background(GeometryReader { proxy in
                Color.clear.preference(key: key, value: value(proxy.frame(in: .global)))
            })
        } else {
            self
        }
    }
}

private struct SearchField: NSViewRepresentable {
    let model: PickerModel

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.stringValue = model.query
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 16)
        field.placeholderString = "Search emoji"
        field.cell?.usesSingleLineMode = true
        field.cell?.lineBreakMode = .byTruncatingTail
        field.delegate = context.coordinator
        if model.searchField == nil { model.searchField = field }
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        private let model: PickerModel

        init(model: PickerModel) {
            self.model = model
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            model.search(field.stringValue)
        }
    }
}
