import AppKit

public enum EditingShortcut: Equatable {
    case cut, copy, paste, selectAll, undo, redo

    public init?(event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard event.type == .keyDown, modifiers.contains(.command), modifiers.isDisjoint(with: [.control, .option]) else { return nil }
        switch (event.charactersIgnoringModifiers?.lowercased(), modifiers.contains(.shift)) {
        case ("x", false): self = .cut
        case ("c", false): self = .copy
        case ("v", false): self = .paste
        case ("a", false): self = .selectAll
        case ("z", false): self = .undo
        case ("z", true): self = .redo
        default: return nil
        }
    }

    public var action: Selector {
        switch self {
        case .cut: return #selector(NSText.cut(_:))
        case .copy: return #selector(NSText.copy(_:))
        case .paste: return #selector(NSText.paste(_:))
        case .selectAll: return #selector(NSText.selectAll(_:))
        case .undo: return Selector(("undo:"))
        case .redo: return Selector(("redo:"))
        }
    }

    public static func perform(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard let shortcut = EditingShortcut(event: event) else { return false }
        return window.isKeyWindow && NSApp.sendAction(shortcut.action, to: nil, from: window)
    }
}

open class EditingWindow: NSWindow {
    override open func performKeyEquivalent(with event: NSEvent) -> Bool {
        EditingShortcut.perform(event, in: self) || super.performKeyEquivalent(with: event)
    }
}
