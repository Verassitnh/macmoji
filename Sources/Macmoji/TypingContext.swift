import AppKit
import ApplicationServices

struct TypedShortcode: Equatable {
    let name: String
    let isClosed: Bool
    let characterCount: Int
}

enum ShortcodeParser {
    private static let maxNameLength = 40

    static func trailingShortcode(in text: String) -> TypedShortcode? {
        let characters = Array(text.suffix(maxNameLength + 3))
        guard let last = characters.last else { return nil }

        if last == ":", let closed = shortcode(in: characters.dropLast(), allowSpaces: true) {
            return TypedShortcode(name: closed.name, isClosed: true, characterCount: closed.length + 1)
        }
        if let open = shortcode(in: characters[...], allowSpaces: false) {
            return TypedShortcode(name: open.name, isClosed: false, characterCount: open.length)
        }
        return nil
    }

    private static func shortcode(in characters: ArraySlice<Character>, allowSpaces: Bool) -> (name: String, length: Int)? {
        var nameStart = characters.endIndex
        while nameStart > characters.startIndex, isNameCharacter(characters[nameStart - 1], allowSpaces: allowSpaces) {
            nameStart -= 1
        }
        let colonIndex = nameStart - 1
        guard colonIndex >= characters.startIndex, characters[colonIndex] == ":" else { return nil }

        let name = String(characters[nameStart...])
        guard !name.isEmpty, name.first != " ", name.last != " " else { return nil }

        if colonIndex > characters.startIndex {
            let before = characters[colonIndex - 1]
            guard before.isWhitespace || "([{\"'“‘".contains(before) else { return nil }
        }
        return (name, characters.endIndex - colonIndex)
    }

    private static func isNameCharacter(_ character: Character, allowSpaces: Bool) -> Bool {
        if character == " " { return allowSpaces }
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber || "_+-'".contains(character)
    }
}

struct TypingContext {
    let shortcode: TypedShortcode?
    let caretRect: CGRect?

    static func capture(typedBuffer: String) -> TypingContext {
        let element = FocusedElement.current()
        let textBeforeCaret = element.flatMap { FocusedElement.textBeforeCaret(in: $0, maxLength: 64) }
        let source = (textBeforeCaret?.isEmpty == false) ? textBeforeCaret! : typedBuffer
        return TypingContext(
            shortcode: ShortcodeParser.trailingShortcode(in: source),
            caretRect: element.flatMap(FocusedElement.caretRect(in:))
        )
    }
}

enum FocusedElement {
    static func current() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.3)
        exposeElectronAccessibility()
        return copyAttribute(systemWide, kAXFocusedUIElementAttribute).flatMap { value in
            CFGetTypeID(value) == AXUIElementGetTypeID() ? (value as! AXUIElement) : nil
        }
    }

    static func textBeforeCaret(in element: AXUIElement, maxLength: Int) -> String? {
        guard let selection = selectedRange(of: element), selection.length == 0 else { return nil }
        let start = max(0, selection.location - maxLength)
        var range = CFRange(location: start, length: selection.location - start)
        guard range.length > 0 else { return "" }

        if let rangeValue = AXValueCreate(.cfRange, &range),
           let text = copyParameterizedAttribute(element, kAXStringForRangeParameterizedAttribute, rangeValue) as? String {
            return text
        }
        guard let fullText = copyAttribute(element, kAXValueAttribute) as? String else { return nil }
        let nsText = fullText as NSString
        guard range.location + range.length <= nsText.length else { return nil }
        return nsText.substring(with: NSRange(location: range.location, length: range.length))
    }

    static func caretRect(in element: AXUIElement) -> CGRect? {
        guard let selection = selectedRange(of: element) else { return nil }
        let candidates = [
            CFRange(location: selection.location, length: 0),
            CFRange(location: max(0, selection.location - 1), length: 1)
        ]
        for var candidate in candidates {
            guard let rangeValue = AXValueCreate(.cfRange, &candidate),
                  let boundsValue = copyParameterizedAttribute(element, kAXBoundsForRangeParameterizedAttribute, rangeValue),
                  CFGetTypeID(boundsValue) == AXValueGetTypeID() else { continue }
            var rect = CGRect.zero
            guard AXValueGetValue(boundsValue as! AXValue, .cgRect, &rect) else { continue }
            if rect.height > 0, rect.origin != .zero {
                return candidate.length == 1 ? CGRect(x: rect.maxX, y: rect.minY, width: 1, height: rect.height) : rect
            }
        }
        return nil
    }

    private static func selectedRange(of element: AXUIElement) -> CFRange? {
        guard let value = copyAttribute(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        return AXValueGetValue(value as! AXValue, .cfRange, &range) ? range : nil
    }

    private static func exposeElectronAccessibility() {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.1)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    private static func copyAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private static func copyParameterizedAttribute(_ element: AXUIElement, _ attribute: String, _ parameter: CFTypeRef) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value) == .success ? value : nil
    }
}
