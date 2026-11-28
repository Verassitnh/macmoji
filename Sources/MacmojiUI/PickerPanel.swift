import AppKit
import Carbon.HIToolbox
import MacmojiCore
import SwiftUI

public enum PickerKey: Equatable {
    case escape
    case enter
    case move(GridDirection)
    case close

    public init?(event: NSEvent) {
        switch Int(event.keyCode) {
        case kVK_Escape: self = .escape
        case kVK_Return, kVK_ANSI_KeypadEnter: self = .enter
        case kVK_LeftArrow: self = .move(.left)
        case kVK_RightArrow, kVK_Tab: self = .move(.right)
        case kVK_UpArrow: self = .move(.up)
        case kVK_DownArrow: self = .move(.down)
        default:
            guard event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" else { return nil }
            self = .close
        }
    }
}

public enum PanelPlacement {
    public static let gap: CGFloat = 6
    public static let screenMargin: CGFloat = 8
    public static let leadingOffset: CGFloat = 16

    public static func origin(for size: NSSize, anchor: NSRect, in bounds: NSRect) -> NSPoint {
        var origin = NSPoint(x: anchor.minX - leadingOffset, y: anchor.minY - gap - size.height)
        if origin.y < bounds.minY + screenMargin { origin.y = anchor.maxY + gap }
        origin.x = min(max(origin.x, bounds.minX + screenMargin), bounds.maxX - size.width - screenMargin)
        origin.y = min(max(origin.y, bounds.minY + screenMargin), bounds.maxY - size.height - screenMargin)
        return origin
    }
}

public final class PickerPanel: NSObject, NSWindowDelegate {
    private final class Panel: NSPanel {
        var acceptsKeyFocus = false
        override var canBecomeKey: Bool { acceptsKeyFocus }
        override var canBecomeMain: Bool { false }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            EditingShortcut.perform(event, in: self) || super.performKeyEquivalent(with: event)
        }
    }

    private let panel: Panel
    private let model: PickerModel
    private var keyMonitor: Any?
    private var completion: ((Emoji) -> Void)?

    public var isVisible: Bool { panel.isVisible }

    public init(model: PickerModel, probe: RenderProbe? = nil) {
        self.model = model
        panel = Panel(
            contentRect: NSRect(x: 0, y: 0, width: PickerMetrics.width, height: PickerMetrics.height(browsing: model.isBrowsing)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()

        panel.acceptsKeyFocus = model.isBrowsing
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.delegate = self

        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: PickerMetrics.cornerRadius)

        let hosting = NSHostingView(rootView: PickerView(model: model, probe: probe))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: background.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: background.bottomAnchor)
        ])
        panel.contentView = background

        if model.isBrowsing {
            model.onClick = { [weak self] emoji in self?.finish(with: emoji) }
        }
    }

    public var contentView: NSView? { panel.contentView }

    public func show(below caretRect: NSRect?) {
        let size = NSSize(width: PickerMetrics.width, height: PickerMetrics.height(browsing: model.isBrowsing))
        let anchor = caretRect.flatMap { $0.height > 0 || $0.origin != .zero ? $0 : nil }
            ?? NSRect(origin: NSEvent.mouseLocation, size: NSSize(width: 1, height: 1))
        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY)) } ?? NSScreen.main
        let bounds = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)
        panel.setFrame(NSRect(origin: PanelPlacement.origin(for: size, anchor: anchor, in: bounds), size: size), display: true)
        panel.orderFrontRegardless()
    }

    public func showOffscreen() {
        let size = NSSize(width: PickerMetrics.width, height: PickerMetrics.height(browsing: model.isBrowsing))
        panel.setFrame(NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: size), display: true)
        panel.orderFrontRegardless()
    }

    public func begin(completion: @escaping (Emoji) -> Void) {
        self.completion = completion
        panel.contentView?.layoutSubtreeIfNeeded()
        model.setSearchText("")
    }

    public func present(below caretRect: NSRect?, completion: @escaping (Emoji) -> Void) {
        begin(completion: completion)
        show(below: caretRect)
        panel.makeKey()
        if let field = model.searchField { panel.makeFirstResponder(field) }
        installKeyMonitor()
    }

    public func hide() {
        completion = nil
        removeKeyMonitor()
        model.cancelSuggestions()
        panel.orderOut(nil)
    }

    public func windowDidResignKey(_ notification: Notification) {
        if model.isBrowsing { hide() }
    }

    @discardableResult
    public func handle(_ key: PickerKey) -> Bool {
        switch key {
        case .escape, .close:
            hide()
        case .enter:
            if let emoji = model.selectedItem { finish(with: emoji) }
        case .move(let direction):
            model.moveSelection(direction)
        }
        return true
    }

    private func finish(with emoji: Emoji) {
        let completion = self.completion
        hide()
        completion?(emoji)
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel, let key = PickerKey(event: event) else { return event }
            return self.handle(key) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

public enum SuggestionPanelPolicy {
    public static func isVisible(mode: CompositionMode, query: String, hasResults: Bool, isSuggesting: Bool, hasClient: Bool) -> Bool {
        hasClient && mode == .composing && !query.isEmpty && (hasResults || isSuggesting)
    }
}
