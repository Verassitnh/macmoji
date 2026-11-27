import AppKit
import SwiftUI

enum PickerMetrics {
    static let cellSize: CGFloat = 34
    static let cellSpacing: CGFloat = 2
    static let gridPadding: CGFloat = 8
    static let width = CGFloat(PickerModel.columns) * cellSize
        + CGFloat(PickerModel.columns - 1) * cellSpacing
        + gridPadding * 2
    static let height: CGFloat = 372
    static let cornerRadius: CGFloat = 14
}

struct PickerView: View {
    @ObservedObject var model: PickerModel

    private let topAnchor = -1

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            if model.results.emojis.isEmpty {
                emptyState
            } else {
                grid
            }
            Divider()
            footer
        }
        .frame(width: PickerMetrics.width, height: PickerMetrics.height)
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
            .onChange(of: model.scrollRequest) { _, request in
                if request.index < PickerModel.columns {
                    proxy.scrollTo(topAnchor, anchor: .top)
                } else {
                    proxy.scrollTo(request.index)
                }
            }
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
        let isSelected = index == model.selectedIndex
        let isHovered = index == model.hoveredIndex
        return Text(model.results.emojis[index].character)
            .font(.system(size: 24))
            .frame(width: PickerMetrics.cellSize, height: PickerMetrics.cellSize)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.3) : Color.primary.opacity(isHovered ? 0.08 : 0))
            )
            .contentShape(Rectangle())
            .onHover { inside in
                if inside {
                    model.hoveredIndex = index
                } else if model.hoveredIndex == index {
                    model.hoveredIndex = nil
                }
            }
            .onTapGesture { model.choose(at: index) }
            .id(index)
    }

    private var emptyState: some View {
        VStack(spacing: 4) {
            Text("No emoji found")
                .font(.system(size: 13, weight: .medium))
            Text("Try a different word, like “heart” or “party”.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        let shown = model.hoveredIndex.flatMap { model.results.emojis.indices.contains($0) ? model.results.emojis[$0] : nil }
            ?? model.selectedEmoji
        return HStack(spacing: 10) {
            if let shown {
                Text(shown.character).font(.system(size: 26))
                VStack(alignment: .leading, spacing: 1) {
                    Text(shown.name.prefix(1).uppercased() + shown.name.dropFirst())
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(shown.shortcode)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
        .frame(maxWidth: .infinity, alignment: .leading)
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
        model.searchField = field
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
            model.setQuery(field.stringValue)
        }
    }
}
