import AppKit
import Carbon.HIToolbox
import MacmojiCore
import MacmojiUI
import SwiftUI

struct LawViolation: Error, CustomStringConvertible {
    let law: String
    let detail: String
    var trace: [String] = []
    var description: String { "law “\(law)” broken: \(detail)\n  after: \(trace.joined(separator: " → "))" }
}

func law(_ name: String, _ holds: Bool, _ detail: @autoclosure () -> String) throws {
    if !holds { throw LawViolation(law: name, detail: detail()) }
}

final class FakeSuggestions: SuggestionProvider {
    final class Request: SuggestionRequest {
        let phrase: String
        let completion: ([String]) -> Void
        var isCancelled = false
        init(phrase: String, completion: @escaping ([String]) -> Void) {
            self.phrase = phrase
            self.completion = completion
        }
        func cancel() { isCancelled = true }
    }

    private static let palette = ["🥵", "🔥", "😍", "👂", "🦻", "🫀", "💘", "🧙", "⭐", "🌈", "🍕", "🚀", "🎸", "🐙", "🌵", "🧊", "🎯", "🪐", "🦄", "🍩", "🛸", "🧩", "🎈", "🐝", "🌻", "🦊", "🍉", "🎻", "🧲", "🪁", "🦖", "🍄", "🏝️", "🧁", "🪴", "🐢", "🎳", "🧸", "🪄", "🦩"]

    static func answer(for phrase: String) -> [String] {
        let hash = phrase.unicodeScalars.enumerated().reduce(7) { ($0 * 31 + Int($1.element.value) * ($1.offset + 1)) % 1_000_003 }
        return [palette[hash % palette.count], palette[(hash / palette.count) % palette.count], "❤️"]
    }

    private(set) var requests: [Request] = []
    let isAvailable = true

    func suggestions(for phrase: String, completion: @escaping ([String]) -> Void) -> SuggestionRequest? {
        let request = Request(phrase: phrase, completion: completion)
        requests.append(request)
        return request
    }

    func deliverNewest() {
        guard let request = requests.popLast() else { return }
        request.completion(Self.answer(for: request.phrase))
    }

    func deliverOldest() {
        guard !requests.isEmpty else { return }
        let request = requests.removeFirst()
        request.completion(Self.answer(for: request.phrase))
    }

    func reset() { requests.removeAll() }
}

final class IdleSuggestions: SuggestionProvider {
    let isAvailable = false
    func suggestions(for phrase: String, completion: @escaping ([String]) -> Void) -> SuggestionRequest? { nil }
}

enum Action: CustomStringConvertible, CaseIterable {
    case typeH, typeE, typeHea, typeX, backspace, clear, left, right, up, down, pageDown, pageUp, hover, unhover, deliverNewest, deliverStale

    var description: String {
        switch self {
        case .typeH: return "type h"
        case .typeE: return "type e"
        case .typeHea: return "type hea"
        case .typeX: return "type x"
        case .backspace: return "⌫"
        case .clear: return "⌘⌫"
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        case .pageDown: return "↓×6"
        case .pageUp: return "↑×6"
        case .hover: return "hover cell 3"
        case .unhover: return "mouse leaves"
        case .deliverNewest: return "suggestions arrive"
        case .deliverStale: return "stale suggestions arrive"
        }
    }
}

final class Bitmap {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let samplesPerPixel: Int
    let data: UnsafeMutablePointer<UInt8>
    let rep: NSBitmapImageRep

    init(_ rep: NSBitmapImageRep) {
        self.rep = rep
        width = rep.pixelsWide
        height = rep.pixelsHigh
        bytesPerRow = rep.bytesPerRow
        samplesPerPixel = rep.samplesPerPixel
        data = rep.bitmapData!
    }

    func difference(at origin: (x: Int, y: Int), against reference: Bitmap, inset: Int = 0, skippingTopRows skipped: Int = 0, skippingRightColumns skippedRight: Int = 0) -> Double {
        var differing = 0
        var count = 0
        for y in max(inset, skipped)..<(reference.height - inset) {
            let sy = origin.y + y
            guard sy >= 0, sy < height else { continue }
            for x in inset..<(reference.width - max(inset, skippedRight)) {
                let sx = origin.x + x
                guard sx >= 0, sx < width else { continue }
                let a = data + sy * bytesPerRow + sx * samplesPerPixel
                let b = reference.data + y * reference.bytesPerRow + x * reference.samplesPerPixel
                var largest = 0
                for channel in 0..<min(4, samplesPerPixel) {
                    largest = max(largest, abs(Int(a[channel]) - Int(b[channel])))
                }
                if largest > Self.visibleChannelDifference { differing += 1 }
                count += 1
            }
        }
        return count == 0 ? 1 : Double(differing) / Double(count)
    }

    static let visibleChannelDifference = 6

    func differingBounds(against other: Bitmap) -> CGRect {
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        for y in 0..<min(height, other.height) {
            for x in 0..<min(width, other.width) {
                let a = data + y * bytesPerRow + x * samplesPerPixel
                let b = other.data + y * other.bytesPerRow + x * other.samplesPerPixel
                var largest = 0
                for channel in 0..<min(4, samplesPerPixel) { largest = max(largest, abs(Int(a[channel]) - Int(b[channel]))) }
                if largest > Self.visibleChannelDifference {
                    minX = min(minX, x); minY = min(minY, y); maxX = max(maxX, x); maxY = max(maxY, y)
                }
            }
        }
        return maxX < 0 ? .zero : CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    func save(_ path: String) {
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}

func renderBitmap(_ view: NSView) -> Bitmap {
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: rep)
    return Bitmap(rep)
}

final class ReferenceRenderer {
    private var cells: [String: Bitmap] = [:]
    private var footers: [String: Bitmap] = [:]

    func cell(_ emoji: String, selected: Bool, hovered: Bool) -> Bitmap {
        let key = "\(emoji)|\(selected)|\(hovered)"
        if let cached = cells[key] { return cached }
        let size = NSSize(width: PickerMetrics.cellSize, height: PickerMetrics.cellSize)
        let bitmap = Self.renderView(EmojiCell(emoji: emoji, isSelected: selected, isHovered: hovered), size: size)
        cells[key] = bitmap
        return bitmap
    }

    func footer(_ emoji: Emoji?) -> Bitmap {
        let key = emoji?.character ?? ""
        if let cached = footers[key] { return cached }
        let bitmap = Self.renderView(PickerFooter(emoji: emoji), size: NSSize(width: PickerMetrics.width, height: PickerMetrics.footerHeight))
        footers[key] = bitmap
        return bitmap
    }

    private static func renderView<V: View>(_ view: V, size: NSSize) -> Bitmap {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -30_000, y: -30_000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = hosting
        window.orderFrontRegardless()
        return WindowKeeper.keep(window, renderBitmap(hosting))
    }
}

enum WindowKeeper {
    private static var windows: [NSWindow] = []
    static func keep(_ window: NSWindow, _ bitmap: Bitmap) -> Bitmap {
        windows.append(window)
        return bitmap
    }
}

func scrollView(in view: NSView) -> NSScrollView? {
    if let scroll = view as? NSScrollView { return scroll }
    return view.subviews.lazy.compactMap(scrollView(in:)).first
}

struct WeakView {
    weak var view: NSView?
}

final class FreshRenderer {
    private let window: NSWindow
    private let container: NSView

    init(size: NSSize, onMaterial: Bool) {
        if onMaterial {
            let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
            background.material = .popover
            background.blendingMode = .behindWindow
            background.state = .active
            container = background
        } else {
            container = NSView(frame: NSRect(origin: .zero, size: size))
        }
        window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -40_000, y: -40_000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = container
        window.orderFrontRegardless()
    }

    static var retired: [WeakView] = []

    func draw(_ model: PickerModel, probe: RenderProbe?, scrolledTo offset: NSPoint?) -> (view: NSView, bitmap: Bitmap) {
        container.subviews.forEach {
            Self.retired.append(WeakView(view: $0))
            $0.removeFromSuperview()
        }
        let hosting = NSHostingView(rootView: PickerView(model: model, probe: probe))
        hosting.frame = container.bounds
        container.addSubview(hosting)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.002))
        if let offset, let scroll = scrollView(in: hosting) {
            var attempts = 0
            repeat {
                scroll.contentView.scroll(to: offset)
                scroll.reflectScrolledClipView(scroll.contentView)
                hosting.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.002))
                attempts += 1
            } while abs(scroll.contentView.bounds.origin.y - offset.y) > 0.5 && attempts < 40
            reachedOffset = abs(scroll.contentView.bounds.origin.y - offset.y) <= 0.5
            actualOffset = scroll.contentView.bounds.origin.y
        } else {
            reachedOffset = true
        }
        for _ in 0..<2 { RunLoop.main.run(until: Date().addingTimeInterval(0.002)) }
        return (hosting, renderBitmap(hosting))
    }

    private(set) var reachedOffset = true
    private(set) var actualOffset: CGFloat = 0
}



final class PanelUnderTest {
    let model: PickerModel
    let suggestions = FakeSuggestions()
    let idleSuggestions = IdleSuggestions()
    let panel: PickerPanel
    let live: NSView
    let freshOnMaterial: FreshRenderer
    let freshPlain: FreshRenderer
    let references: ReferenceRenderer
    let store: EmojiStore
    let pixelTolerance = 0.01
    let panelTolerance = 0.002
    let cellInset = 3.0
    let searchBarHeight = 44.0
    let scrollerLaneWidth = 9.0
    var chosen: Emoji?
    private(set) var checkedCells = 0
    private(set) var checkedStates = 0
    private(set) var largestMatchingDifference = 0.0
    private(set) var largestPanelDifference = 0.0

    init(store: EmojiStore, browsing: Bool, references: ReferenceRenderer) {
        self.store = store
        self.references = references
        model = PickerModel(store: store, suggestionProvider: suggestions, isBrowsing: browsing, suggestionDelay: 0)
        panel = PickerPanel(model: model)
        panel.showOffscreen()
        live = panel.contentView!.subviews.first!
        freshOnMaterial = FreshRenderer(size: live.bounds.size, onMaterial: true)
        freshPlain = FreshRenderer(size: live.bounds.size, onMaterial: false)
        reset()
    }

    func reset() {
        suggestions.reset()
        chosen = nil
        model.hover(nil)
        panel.begin { [weak self] emoji in self?.chosen = emoji }
        if !model.isBrowsing { model.search("") }
        settle()
    }

    func perform(_ action: Action) {
        switch action {
        case .typeH: setQuery(model.query + "h")
        case .typeE: setQuery(model.query + "e")
        case .typeHea: setQuery(model.query + "hea")
        case .typeX: setQuery(model.query + "x")
        case .backspace: setQuery(String(model.query.dropLast()))
        case .clear: setQuery("")
        case .left: panel.handle(.move(.left))
        case .right: panel.handle(.move(.right))
        case .up: panel.handle(.move(.up))
        case .down: panel.handle(.move(.down))
        case .pageDown: for _ in 0..<6 { panel.handle(.move(.down)) }
        case .pageUp: for _ in 0..<6 { panel.handle(.move(.up)) }
        case .hover: model.hover(3)
        case .unhover: model.hover(nil)
        case .deliverNewest: suggestions.deliverNewest()
        case .deliverStale: suggestions.deliverOldest()
        }
        settle()
    }

    private func setQuery(_ query: String) {
        if model.isBrowsing {
            model.setSearchText(query)
        } else {
            model.search(query)
        }
    }

    static let settleTime = (ProcessInfo.processInfo.environment["MACMOJI_SETTLE_MS"].flatMap(Double.init) ?? 9) / 1000

    func settle() {
        let deadline = Date().addingTimeInterval(Self.settleTime)
        repeat { RunLoop.main.run(until: Date().addingTimeInterval(0.003)) } while Date() < deadline
    }

    func checkLaws() throws {
        checkedStates += 1
        let results = model.results.emojis
        let liveBitmap = renderBitmap(live)
        let liveOffset = scrollView(in: live)?.contentView.bounds.origin
        if ProcessInfo.processInfo.environment["MACMOJI_DEBUG"] != nil {
            print("alive retired fresh panels: \(FreshRenderer.retired.filter { $0.view != nil }.count) of \(FreshRenderer.retired.count)")
            print("state: selected \(model.selectedIndex) of \(model.results.emojis.count), query \(model.query.debugDescription), live offset \(liveOffset?.y ?? -1), scroll views \(live.subviews.count)")
        }
        let (_, freshLook) = freshOnMaterial.draw(model.snapshot(suggestionProvider: idleSuggestions), probe: nil, scrolledTo: liveOffset)
        let probe = RenderProbe()
        let (freshView, freshBitmap) = freshPlain.draw(model.snapshot(suggestionProvider: idleSuggestions), probe: probe, scrolledTo: liveOffset)
        for renderer in [freshOnMaterial, freshPlain] where !renderer.reachedOffset {
            throw LawViolation(law: "harness: a fresh panel reaches the live panel's scroll position",
                               detail: "live is scrolled to \(liveOffset?.y ?? 0), fresh stopped at \(renderer.actualOffset)")
        }
        let scale = Double(freshBitmap.width) / Double(freshView.bounds.width)

        let searchBarRows = model.isBrowsing ? Int((searchBarHeight * scale).rounded()) : 0
        let scrollerLane = Int((scrollerLaneWidth * scale).rounded())
        let panelDifference = liveBitmap.difference(at: (0, 0), against: freshLook, skippingTopRows: searchBarRows, skippingRightColumns: scrollerLane)
        largestPanelDifference = max(largestPanelDifference, panelDifference)
        if panelDifference > panelTolerance, let directory = ProcessInfo.processInfo.environment["MACMOJI_PANEL_DUMP"] {
            liveBitmap.save(directory + "/live.png")
            freshLook.save(directory + "/fresh.png")
        }
        try law("the panel looks exactly like one freshly drawn for the same state", panelDifference <= panelTolerance,
                "\(String(format: "%.1f", panelDifference * 100))% of pixels differ, within \(liveBitmap.differingBounds(against: freshLook)) at \(Int(scale))x")

        if model.isBrowsing {
            try law("the search field shows the query", model.searchText == model.query,
                    "field \(model.searchText.debugDescription), query \(model.query.debugDescription)")
        }
        try law("the selection stays inside the results", results.isEmpty || results.indices.contains(model.selectedIndex),
                "selected \(model.selectedIndex) of \(results.count)")
        try law("the hover stays inside the results", model.hoveredIndex.map { results.indices.contains($0) } ?? true,
                "hovered \(String(describing: model.hoveredIndex)) of \(results.count)")

        let local = store.results(for: model.query).emojis.map(\.character)
        try law("local results come first, unchanged", Array(results.prefix(local.count).map(\.character)) == local,
                "results start \(results.prefix(5).map(\.character).joined()), expected \(local.prefix(5).joined())")
        let suggested = results.dropFirst(local.count).map(\.character)
        let phrase = model.query.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
        let allowed = Set(FakeSuggestions.answer(for: phrase).compactMap { store.emoji(forCharacter: $0)?.character })
        try law("suggestions only belong to the current query", suggested.allSatisfy(allowed.contains),
                "query \(model.query.debugDescription) shows suggestions \(suggested.joined()), its own are \(allowed.sorted().joined())")
        try law("no emoji is listed twice in search results", model.query.isEmpty || Set(results.map(\.character)).count == results.count,
                "duplicates in \(results.map(\.character).joined())")

        try law("the empty state shows exactly when there are no results", probe.showsEmptyState == results.isEmpty,
                "empty state \(probe.showsEmptyState), \(results.count) results")
        for cell in probe.cells.values {
            try law("every drawn cell belongs to the results", results.indices.contains(cell.index),
                    "cell \(cell.index) drawn with \(results.count) results")
            try law("every drawn cell shows the model's emoji", cell.emoji == results[cell.index].character,
                    "cell \(cell.index) shows \(cell.emoji), model has \(results[cell.index].character)")
            try law("only the selected cell is highlighted", cell.isSelected == (cell.index == model.selectedIndex),
                    "cell \(cell.index) highlighted \(cell.isSelected), selected is \(model.selectedIndex)")
            try law("only the hovered cell shows hover", cell.isHovered == (cell.index == model.hoveredIndex),
                    "cell \(cell.index) hovered \(cell.isHovered), hovered is \(String(describing: model.hoveredIndex))")
        }

        let viewport = probe.viewport
        let visible = probe.cells.values.filter { viewport.insetBy(dx: -0.5, dy: -0.5).contains($0.frame) }.map(\.index).sorted()
        if let first = visible.first, let last = visible.last {
            try law("visible cells have no gaps", visible == Array(first...last), "visible cells \(visible)")
        }
        if !results.isEmpty {
            try law("the selected cell is always scrolled into view", visible.contains(model.selectedIndex),
                    "selected \(model.selectedIndex), visible \(visible.first ?? -1)…\(visible.last ?? -1)")
        }

        for index in visible {
            let cell = probe.cells[index]!
            let reference = references.cell(results[index].character, selected: index == model.selectedIndex, hovered: index == model.hoveredIndex)
            let origin = (x: Int((cell.frame.minX * scale).rounded()), y: Int((cell.frame.minY * scale).rounded()))
            let difference = freshBitmap.difference(at: origin, against: reference, inset: Int((cellInset * scale).rounded()))
            try law("the pixels of every visible cell match the emoji the model says is there", difference <= pixelTolerance,
                    "cell \(index) should draw \(results[index].character)\(index == model.selectedIndex ? " highlighted" : ""); \(String(format: "%.1f", difference * 100))% of pixels differ")
            checkedCells += 1
            largestMatchingDifference = max(largestMatchingDifference, difference)
        }

        try law("the footer describes the hovered or selected emoji", probe.footer?.emoji == model.shownEmoji,
                "footer \(probe.footer?.emoji?.character ?? "none"), expected \(model.shownEmoji?.character ?? "none")")
        if let footer = probe.footer {
            let origin = (x: Int((footer.frame.minX * scale).rounded()), y: Int((footer.frame.minY * scale).rounded()))
            let difference = freshBitmap.difference(at: origin, against: references.footer(model.shownEmoji))
            try law("the footer's pixels match the emoji it describes", difference <= pixelTolerance,
                    "footer should show \(model.shownEmoji?.character ?? "nothing"); \(String(format: "%.1f", difference * 100))% of pixels differ")
        }
    }

    func checkReturnInsertsHighlighted() throws {
        let expected = model.selectedItem
        chosen = nil
        panel.handle(.enter)
        try law("Return inserts the highlighted emoji", chosen == expected,
                "highlighted \(expected?.character ?? "none"), inserted \(chosen?.character ?? "none")")
        panel.showOffscreen()
    }
}

func sequences(of alphabet: [Action], upTo length: Int) -> [[Action]] {
    var all: [[Action]] = [[]]
    var frontier: [[Action]] = [[]]
    for _ in 0..<length {
        frontier = frontier.flatMap { prefix in alphabet.map { prefix + [$0] } }
        all += frontier
    }
    return all
}

func run(_ sequence: [Action], on panel: PanelUnderTest) throws {
    panel.reset()
    do {
        try panel.checkLaws()
        for action in sequence {
            panel.perform(action)
            try panel.checkLaws()
        }
        try panel.checkReturnInsertsHighlighted()
    } catch var violation as LawViolation {
        violation.trace = sequence.map(\.description)
        throw violation
    }
}

func checkPlacement() throws -> Int {
    var cases = 0
    let screens = [NSRect(x: 0, y: 0, width: 1440, height: 875), NSRect(x: -1920, y: 0, width: 1920, height: 1055), NSRect(x: 0, y: 0, width: 800, height: 560)]
    for bounds in screens {
        for height in [PickerMetrics.browsingHeight, PickerMetrics.suggestionsHeight] {
            let size = NSSize(width: PickerMetrics.width, height: height)
            for x in stride(from: bounds.minX, through: bounds.maxX, by: 23) {
                for y in stride(from: bounds.minY, through: bounds.maxY, by: 17) {
                    let caret = NSRect(x: x, y: y, width: 1, height: 18)
                    let frame = NSRect(origin: PanelPlacement.origin(for: size, anchor: caret, in: bounds), size: size)
                    cases += 1
                    let inner = bounds.insetBy(dx: PanelPlacement.screenMargin - 0.01, dy: PanelPlacement.screenMargin - 0.01)
                    try law("the panel always fits on screen", inner.contains(frame), "caret \(caret), screen \(bounds), panel \(frame)")
                    let roomBelow = caret.minY - PanelPlacement.gap - size.height >= bounds.minY + PanelPlacement.screenMargin
                    let roomAbove = caret.maxY + PanelPlacement.gap + size.height <= bounds.maxY - PanelPlacement.screenMargin
                    if roomBelow || roomAbove {
                        try law("the panel never covers the line being typed", !frame.intersects(caret.insetBy(dx: 0, dy: 1)),
                                "caret \(caret), screen \(bounds), panel \(frame)")
                    }
                    if roomBelow {
                        try law("the panel opens below the caret when there is room", frame.maxY <= caret.minY, "caret \(caret), panel \(frame)")
                    }
                }
            }
        }
    }
    return cases
}

func checkKeys() throws -> Int {
    func event(_ keyCode: Int, _ characters: String, _ modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
                         characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(keyCode))!
    }
    let expected: [(NSEvent, PickerKey?)] = [
        (event(kVK_Escape, "\u{1b}"), .escape),
        (event(kVK_Return, "\r"), .enter),
        (event(kVK_ANSI_KeypadEnter, "\u{3}"), .enter),
        (event(kVK_LeftArrow, "\u{F702}"), .move(.left)),
        (event(kVK_RightArrow, "\u{F703}"), .move(.right)),
        (event(kVK_Tab, "\t"), .move(.right)),
        (event(kVK_UpArrow, "\u{F700}"), .move(.up)),
        (event(kVK_DownArrow, "\u{F701}"), .move(.down)),
        (event(kVK_ANSI_W, "w", .command), .close),
        (event(kVK_ANSI_W, "w"), nil),
        (event(kVK_Delete, "\u{7f}"), nil),
        (event(kVK_Delete, "\u{7f}", .command), nil),
        (event(kVK_ANSI_A, "a", .command), nil),
        (event(kVK_Space, " "), nil)
    ] + (0..<26).map { offset in (event(kVK_ANSI_A, String(UnicodeScalar(97 + offset)!)), nil) }
    for (keyEvent, key) in expected {
        try law("only navigation keys leave the search field", PickerKey(event: keyEvent) == key,
                "key code \(keyEvent.keyCode) mapped to \(String(describing: PickerKey(event: keyEvent)))")
    }
    let editing: [(NSEvent, EditingShortcut?)] = [
        (event(kVK_ANSI_V, "v", .command), .paste),
        (event(kVK_ANSI_C, "c", .command), .copy),
        (event(kVK_ANSI_X, "x", .command), .cut),
        (event(kVK_ANSI_A, "a", .command), .selectAll),
        (event(kVK_ANSI_Z, "z", .command), .undo),
        (event(kVK_ANSI_Z, "z", [.command, .shift]), .redo),
        (event(kVK_ANSI_V, "v"), nil),
        (event(kVK_ANSI_V, "v", [.command, .option]), nil),
        (event(kVK_ANSI_W, "w", .command), nil)
    ]
    for (keyEvent, shortcut) in editing {
        try law("⌘X, ⌘C, ⌘V, ⌘A and ⌘Z edit text fields without an Edit menu", EditingShortcut(event: keyEvent) == shortcut,
                "\(keyEvent.charactersIgnoringModifiers ?? "?") with \(keyEvent.modifierFlags) mapped to \(String(describing: EditingShortcut(event: keyEvent)))")
    }
    return expected.count + editing.count
}

func checkPixelLawDiscriminates(_ references: ReferenceRenderer, tolerance: Double) throws -> Double {
    let samples = ["😀", "😃", "❤️", "🧡", "👍", "👎", "🇺🇸", "🇬🇧", "🐱", "🐶", "🌑", "🌚"]
    var smallest = Double.infinity
    var closest = ""
    func compare(_ label: String, _ x: Bitmap, _ y: Bitmap) {
        let difference = x.difference(at: (0, 0), against: y, inset: 6)
        if difference < smallest { smallest = difference; closest = label }
    }
    for a in samples {
        for b in samples where a != b {
            compare("\(a) vs \(b)", references.cell(a, selected: false, hovered: false), references.cell(b, selected: false, hovered: false))
        }
        compare("\(a) highlighted vs plain", references.cell(a, selected: true, hovered: false), references.cell(a, selected: false, hovered: false))
        compare("\(a) hovered vs plain", references.cell(a, selected: false, hovered: true), references.cell(a, selected: false, hovered: false))
        compare("\(a) highlighted vs hovered", references.cell(a, selected: true, hovered: false), references.cell(a, selected: false, hovered: true))
    }
    try law("the pixel check can tell different cells apart", smallest > tolerance * 2,
            "smallest difference between distinct cells is \(String(format: "%.3f", smallest)) (\(closest))")
    return smallest
}

func checkSuggestionPolicy() throws -> Int {
    var cases = 0
    for mode in [CompositionMode.idle, .composing] {
        for query in ["", "jo"] {
            for hasResults in [false, true] {
                for isSuggesting in [false, true] {
                    for hasClient in [false, true] {
                        cases += 1
                        let visible = SuggestionPanelPolicy.isVisible(mode: mode, query: query, hasResults: hasResults, isSuggesting: isSuggesting, hasClient: hasClient)
                        let expected = mode == .composing && !query.isEmpty && (hasResults || isSuggesting) && hasClient
                        try law("the suggestion panel shows only while composing with something to show", visible == expected,
                                "mode \(mode), query \(query), results \(hasResults), suggesting \(isSuggesting), client \(hasClient)")
                    }
                }
            }
        }
    }
    return cases
}

struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct Job {
    let browsing: Bool
    let actions: [Action]
}

func plannedJobs(quick: Bool) -> [Job] {
    let core: [Action] = [.typeHea, .typeH, .typeX, .backspace, .pageDown, .down, .up, .hover, .deliverNewest, .deliverStale]
    var browsing = sequences(of: Action.allCases, upTo: 2)
    if !quick { browsing += sequences(of: core, upTo: 3).filter { $0.count == 3 } }
    let typing = sequences(of: [.typeH, .typeHea, .typeX, .backspace, .pageDown, .right, .hover, .deliverStale], upTo: quick ? 2 : 3)
    var generator = SeededGenerator(state: 2026)
    let walks = (0..<(quick ? 10 : 80)).map { _ in (0..<16).map { _ in Action.allCases.randomElement(using: &generator)! } }
    return browsing.map { Job(browsing: true, actions: $0) } + typing.map { Job(browsing: false, actions: $0) } + walks.map { Job(browsing: true, actions: $0) }
}

func option(_ name: String) -> String? {
    guard let index = CommandLine.arguments.firstIndex(of: name), index + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[index + 1]
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let dataPath = option("--data") ?? "Resources/emoji.json"
let quick = CommandLine.arguments.contains("--quick")
let store = EmojiStore(url: URL(fileURLWithPath: dataPath))
let started = Date()

func runBatch(_ batch: Int, of batches: Int) {
    let references = ReferenceRenderer()
    let picker = PanelUnderTest(store: store, browsing: true, references: references)
    let suggestionsPanel = PanelUnderTest(store: store, browsing: false, references: references)
    do {
        let smallestDistinct = try checkPixelLawDiscriminates(references, tolerance: picker.pixelTolerance)
        let onlySuggestions = ProcessInfo.processInfo.environment["MACMOJI_ONLY_SUGGESTIONS"] != nil
        for (index, job) in plannedJobs(quick: quick).enumerated() where index % batches == batch && (!onlySuggestions || !job.browsing) {
            if ProcessInfo.processInfo.environment["MACMOJI_DEBUG"] != nil { print("job \(index): \(job.browsing ? "picker" : "suggestions") \(job.actions.map(\.description).joined(separator: ","))") }
            try run(job.actions, on: job.browsing ? picker : suggestionsPanel)
        }
        let panels = [picker, suggestionsPanel]
        print("RESULT", panels.map(\.checkedStates).reduce(0, +), picker.checkedCells, suggestionsPanel.checkedCells,
              panels.map(\.largestPanelDifference).max()!, panels.map(\.largestMatchingDifference).max()!, smallestDistinct)
        exit(0)
    } catch {
        print("✗ \(error)")
        exit(1)
    }
}

if let batch = option("--batch").flatMap(Int.init), let batches = option("--batches").flatMap(Int.init) {
    runBatch(batch, of: batches)
}

if let only = option("--only") {
    let jobs = only.split(separator: ";", omittingEmptySubsequences: false).map { job in
        job == "-" || job.isEmpty ? [] : job.split(separator: ",").map { name in Action.allCases.first { $0.description == String(name) }! }
    }
    let references = ReferenceRenderer()
    let other = CommandLine.arguments.contains("--with-other-panel")
        ? PanelUnderTest(store: store, browsing: CommandLine.arguments.contains("--suggestions"), references: references)
        : nil
    let panel = PanelUnderTest(store: store, browsing: !CommandLine.arguments.contains("--suggestions"), references: references)
    withExtendedLifetime(other) {}
    if CommandLine.arguments.contains("--with-references") { _ = try? checkPixelLawDiscriminates(references, tolerance: panel.pixelTolerance) }
    do {
        for actions in jobs { try run(actions, on: panel) }
        print("✓ \(jobs.map { $0.map(\.description).joined(separator: " → ") }.joined(separator: "; "))")
        exit(0)
    } catch {
        print("✗ \(error)")
        exit(1)
    }
}

do {
    try law("the emoji data loads", store.results(for: "").emojis.count > 1000, "only \(store.results(for: "").emojis.count) emoji loaded from \(dataPath)")
    let placements = try checkPlacement()
    let keys = try checkKeys()
    let policies = try checkSuggestionPolicy()

    let jobs = plannedJobs(quick: quick)
    let batches = max(1, (jobs.count + 119) / 120)
    let parallel = option("--processes").flatMap(Int.init) ?? 2
    var totals = (states: 0, pickerCells: 0, suggestionCells: 0, panel: 0.0, cell: 0.0, distinct: 1.0)
    var failure: String?
    let lock = NSLock()
    let queue = DispatchQueue(label: "batches", attributes: .concurrent)
    let slots = DispatchSemaphore(value: parallel)
    let group = DispatchGroup()
    for batch in 0..<batches {
        slots.wait()
        group.enter()
        queue.async {
            defer { slots.signal(); group.leave() }
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["--data", dataPath, "--batch", "\(batch)", "--batches", "\(batches)"] + (quick ? ["--quick"] : [])
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            try? process.run()
            let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            lock.lock()
            defer { lock.unlock() }
            if let line = text.split(separator: "\n").first(where: { $0.hasPrefix("RESULT") }) {
                let fields = line.split(separator: " ").dropFirst().map(String.init)
                totals.states += Int(fields[0])!
                totals.pickerCells += Int(fields[1])!
                totals.suggestionCells += Int(fields[2])!
                totals.panel = max(totals.panel, Double(fields[3])!)
                totals.cell = max(totals.cell, Double(fields[4])!)
                totals.distinct = min(totals.distinct, Double(fields[5])!)
            } else if failure == nil {
                failure = text.split(separator: "\n").filter { $0.hasPrefix("✗") || $0.hasPrefix("  after") }.joined(separator: "\n")
                if failure?.isEmpty != false { failure = "✗ batch \(batch) crashed (exit \(process.terminationStatus))" }
            }
        }
    }
    group.wait()
    if let failure {
        print(failure)
        exit(1)
    }

    try law("the checks exercised real cells", totals.pickerCells > 1000 && totals.suggestionCells > 100,
            "only \(totals.pickerCells) and \(totals.suggestionCells) cells were checked")
    print("✓ \(placements) caret positions: the panel always fits on screen and never covers the line being typed")
    print("✓ \(keys) keys: only navigation keys leave the search field")
    print("✓ \(policies) states: the suggestion panel shows only while composing with something to show")
    print("✓ \(jobs.count) action sequences, \(totals.states) panel states: each looks exactly like a freshly drawn panel, and \(totals.pickerCells + totals.suggestionCells) cells match the model pixel for pixel")
    print("  margins: live vs fresh panels differ by at most \(String(format: "%.2f", totals.panel * 100))% of pixels (limit 0.2%); matching cells by \(String(format: "%.2f", totals.cell * 100))%, distinct cells by at least \(String(format: "%.1f", totals.distinct * 100))% (limit 1.0%)")
    print("  finished in \(Int(Date().timeIntervalSince(started)))s using \(parallel) processes")
} catch {
    print("✗ \(error)")
    exit(1)
}
