import Carbon.HIToolbox
import InputMethodKit
import MacmojiCore
import MacmojiUI

@objc(MacmojiInputController)
final class InputController: IMKInputController {
    private var session: Session { Session.shared }
    private let noReplacement = NSRange(location: NSNotFound, length: 0)

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue)
    }

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        session.activate(self)
        applyKeyboardLayout()
    }

    override func deactivateServer(_ sender: Any!) {
        session.deactivate(self)
        super.deactivateServer(sender)
    }

    override func commitComposition(_ sender: Any!) {
        apply(KeyResult(actions: session.engine.endSession()))
        session.refreshPanel()
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, event.type == .keyDown else { return false }
        let input = Self.keyInput(for: event)
        let context = input == .text(String(ShortcodeSyntax.marker)) ? textContext() : .unknown
        let result = session.engine.handle(input, context: context)
        apply(result)
        session.refreshPanel()
        return !result.passesThrough
    }

    override func menu() -> NSMenu! {
        session.menu(target: self)
    }

    @objc func openPicker(_ sender: Any?) {
        session.openPicker()
    }

    @objc func toggleShortcodes(_ sender: Any?) {
        Settings.shared.convertsShortcodes.toggle()
    }

    @objc func chooseKeyboardLayout(_ sender: Any?) {
        guard let item = Self.menuItem(from: sender), let id = item.representedObject as? String else { return }
        Settings.shared.keyboardLayoutID = id
        applyKeyboardLayout()
    }

    @objc func showSettings(_ sender: Any?) {
        session.showSettings()
    }

    func apply(_ result: KeyResult) {
        guard let client = client() else { return }
        for action in result.actions {
            switch action {
            case .setMarkedText(let text):
                client.setMarkedText(text, selectionRange: NSRange(location: (text as NSString).length, length: 0), replacementRange: noReplacement)
            case .insertText(let text):
                client.insertText(text, replacementRange: noReplacement)
            }
        }
        if let emoji = result.chosenEmoji { session.suggestions.recordUse(of: emoji) }
    }

    func caretRect() -> NSRect? {
        guard let client = client() else { return nil }
        var rect = NSRect.zero
        client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        return rect
    }

    func applyKeyboardLayout() {
        if let layout = Settings.shared.effectiveKeyboardLayoutID {
            client()?.overrideKeyboard(withKeyboardNamed: layout)
        }
    }

    private func textContext() -> TextContext {
        guard let client = client() else { return .unknown }
        let selection = client.selectedRange()
        guard selection.location != NSNotFound else { return .unknown }
        guard selection.location > 0 else { return .startOfText }
        let before = client.attributedSubstring(from: NSRange(location: selection.location - 1, length: 1))?.string
        return before?.last.map(TextContext.character) ?? .unknown
    }

    private static func keyInput(for event: NSEvent) -> KeyInput {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if Int(event.keyCode) == kVK_Delete {
            if modifiers.contains(.command) { return .deleteLine }
            if modifiers.contains(.option) || modifiers.contains(.control) { return .deleteWord }
        }
        if modifiers.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "v" {
            return .paste(NSPasteboard.general.string(forType: .string) ?? "")
        }
        if !modifiers.isDisjoint(with: [.command, .control]) { return .other }

        switch Int(event.keyCode) {
        case kVK_Delete: return .backspace
        case kVK_Return, kVK_ANSI_KeypadEnter: return modifiers.contains(.shift) ? .other : .enter
        case kVK_Tab: return modifiers.contains(.shift) ? .arrow(.left) : .tab
        case kVK_Escape: return .escape
        case kVK_LeftArrow: return modifiers.contains(.shift) ? .other : .arrow(.left)
        case kVK_RightArrow: return modifiers.contains(.shift) ? .other : .arrow(.right)
        case kVK_UpArrow: return modifiers.contains(.shift) ? .other : .arrow(.up)
        case kVK_DownArrow: return modifiers.contains(.shift) ? .other : .arrow(.down)
        default: break
        }

        guard let characters = event.characters, !characters.isEmpty,
              !characters.unicodeScalars.contains(where: { (0xF700...0xF8FF).contains($0.value) || $0.properties.generalCategory == .control })
        else { return .other }
        return .text(characters)
    }

    private static func menuItem(from sender: Any?) -> NSMenuItem? {
        if let item = sender as? NSMenuItem { return item }
        return (sender as? [String: Any])?[kIMKCommandMenuItemName] as? NSMenuItem
    }
}
