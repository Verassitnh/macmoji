import Foundation

public enum GridDirection: Equatable {
    case left, right, up, down
}

public enum KeyInput: Equatable {
    case text(String)
    case paste(String)
    case backspace
    case deleteWord
    case deleteLine
    case enter
    case tab
    case escape
    case arrow(GridDirection)
    case other
}

public enum TextContext: Equatable {
    case character(Character)
    case startOfText
    case unknown
}

public enum ClientAction: Equatable {
    case setMarkedText(String)
    case insertText(String)
}

public struct KeyResult: Equatable {
    public var actions: [ClientAction]
    public var passesThrough: Bool
    public var chosenEmoji: String?

    public init(actions: [ClientAction] = [], passesThrough: Bool = false, chosenEmoji: String? = nil) {
        self.actions = actions
        self.passesThrough = passesThrough
        self.chosenEmoji = chosenEmoji
    }

    static let consumed = KeyResult()
    static let passThrough = KeyResult(passesThrough: true)
}

public enum CompositionMode: Equatable {
    case idle
    case composing
}

public protocol EmojiResultsSource: AnyObject {
    var hasResults: Bool { get }
    var selectedEmoji: String? { get }
    func search(_ query: String)
    func moveSelection(_ direction: GridDirection)
    func resolve(shortcode: String) -> String?
}

public enum ShortcodeSyntax {
    public static let marker: Character = ":"
    private static let openingPunctuation: Set<Character> = ["(", "[", "{", "\"", "'", "“", "‘", ":"]

    public static func isNameCharacter(_ character: Character) -> Bool {
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber || "_+-'".contains(character)
    }

    public static func canStartShortcode(after character: Character?) -> Bool {
        guard let character else { return true }
        return character.isWhitespace || openingPunctuation.contains(character) || isEmoji(character)
    }

    private static func isEmoji(_ character: Character) -> Bool {
        character.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }
    }
}

public final class CompositionEngine {
    public private(set) var mode: CompositionMode = .idle
    public private(set) var query = ""
    public var convertsShortcodes = true

    private var lastCharacter: Character?
    private let results: EmojiResultsSource

    public init(results: EmojiResultsSource) {
        self.results = results
    }

    public var markedText: String {
        mode == .composing ? String(ShortcodeSyntax.marker) + query : ""
    }

    public func handle(_ input: KeyInput, context: TextContext) -> KeyResult {
        switch mode {
        case .idle: return handleIdle(input, context: context)
        case .composing: return handleComposing(input, context: context)
        }
    }

    public func choose(_ emoji: String) -> KeyResult {
        guard mode != .idle else { return .consumed }
        close(lastCharacter: emoji.last)
        return KeyResult(actions: [.insertText(emoji)], chosenEmoji: emoji)
    }

    public func endSession() -> [ClientAction] {
        defer { close(lastCharacter: query.last ?? (mode == .composing ? ShortcodeSyntax.marker : lastCharacter)) }
        return mode == .composing ? [.insertText(markedText)] : []
    }

    private func handleIdle(_ input: KeyInput, context: TextContext) -> KeyResult {
        switch input {
        case .text(let text):
            if convertsShortcodes, text == String(ShortcodeSyntax.marker), ShortcodeSyntax.canStartShortcode(after: characterBeforeCaret(context)) {
                mode = .composing
                query = ""
                results.search("")
                return KeyResult(actions: [.setMarkedText(markedText)])
            }
            lastCharacter = text.last ?? lastCharacter
        case .enter:
            lastCharacter = "\n"
        case .tab:
            lastCharacter = "\t"
        case .paste, .backspace, .deleteWord, .deleteLine, .escape, .arrow, .other:
            lastCharacter = nil
        }
        return .passThrough
    }

    private func handleComposing(_ input: KeyInput, context: TextContext) -> KeyResult {
        switch input {
        case .text(let text):
            guard text.count == 1, let character = text.first else { return commitRawAndPass(input, context: context) }
            if ShortcodeSyntax.isNameCharacter(character) {
                query.append(character)
                results.search(query)
                return KeyResult(actions: [.setMarkedText(markedText)])
            }
            if character == ShortcodeSyntax.marker {
                return closeShortcode(context: context)
            }
            return commitRawAndPass(input, context: context)
        case .backspace:
            guard !query.isEmpty else {
                close(lastCharacter: nil)
                return KeyResult(actions: [.insertText("")])
            }
            query.removeLast()
            results.search(query)
            return KeyResult(actions: [.setMarkedText(markedText)])
        case .deleteWord, .deleteLine:
            close(lastCharacter: nil)
            return KeyResult(actions: [.insertText("")])
        case .paste:
            return commitRawAndPass(input, context: context)
        case .enter:
            if let emoji = results.selectedEmoji, !query.isEmpty {
                return choose(emoji)
            }
            return commitRawAndPass(input, context: context)
        case .tab, .arrow:
            guard results.hasResults, !query.isEmpty else { return commitRawAndPass(input, context: context) }
            results.moveSelection(input.direction)
            return .consumed
        case .escape:
            return KeyResult(actions: endSession())
        case .other:
            return commitRawAndPass(input, context: context)
        }
    }

    private func closeShortcode(context: TextContext) -> KeyResult {
        if query.isEmpty {
            close(lastCharacter: ShortcodeSyntax.marker)
            let reopened = handleIdle(.text(String(ShortcodeSyntax.marker)), context: .character(ShortcodeSyntax.marker))
            return KeyResult(actions: [.insertText(String(ShortcodeSyntax.marker))] + reopened.actions, passesThrough: reopened.passesThrough)
        }
        if let emoji = results.resolve(shortcode: query) {
            return choose(emoji)
        }
        let raw = markedText + String(ShortcodeSyntax.marker)
        close(lastCharacter: ShortcodeSyntax.marker)
        return KeyResult(actions: [.insertText(raw)])
    }

    private func commitRawAndPass(_ input: KeyInput, context: TextContext) -> KeyResult {
        let commit = endSession()
        let passed = handleIdle(input, context: .unknown)
        return KeyResult(actions: commit + passed.actions, passesThrough: passed.passesThrough)
    }

    private func close(lastCharacter newLastCharacter: Character?) {
        mode = .idle
        query = ""
        lastCharacter = newLastCharacter
    }

    private func characterBeforeCaret(_ context: TextContext) -> Character? {
        switch context {
        case .character(let character): return character
        case .startOfText: return nil
        case .unknown: return lastCharacter
        }
    }
}

private extension KeyInput {
    var direction: GridDirection {
        if case .arrow(let direction) = self { return direction }
        return .right
    }
}
