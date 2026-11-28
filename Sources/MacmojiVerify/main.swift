import Foundation
import MacmojiCore

let dictionary = ["joy": "😂", "jo": "🕹️", "fire": "🔥", "+1": "👍"]

final class FakeResults: EmojiResultsSource {
    private var matches: [String] = []
    private var selected = 0

    var hasResults: Bool { !matches.isEmpty }
    var selectedEmoji: String? { matches.indices.contains(selected) ? matches[selected] : nil }

    func search(_ query: String) {
        matches = dictionary.keys.sorted().filter { query.isEmpty || $0.hasPrefix(query) }.compactMap { dictionary[$0] }
        selected = 0
    }

    func moveSelection(_ direction: GridDirection) {
        guard !matches.isEmpty else { return }
        selected = direction == .left || direction == .up ? max(0, selected - 1) : min(matches.count - 1, selected + 1)
    }

    func resolve(shortcode: String) -> String? { dictionary[shortcode] }
}

struct TextField {
    var beforeCaret: String
    var marked = ""
    let afterCaret: String

    var text: String { beforeCaret + marked + afterCaret }

    mutating func apply(_ action: ClientAction) {
        switch action {
        case .setMarkedText(let text): marked = text
        case .insertText(let text):
            beforeCaret += text
            marked = ""
        }
    }

    mutating func passThrough(_ input: KeyInput) {
        switch input {
        case .text(let text), .paste(let text): beforeCaret += text
        case .backspace: if !beforeCaret.isEmpty { beforeCaret.removeLast() }
        case .deleteWord:
            while beforeCaret.last?.isWhitespace == true { beforeCaret.removeLast() }
            while let last = beforeCaret.last, !last.isWhitespace { beforeCaret.removeLast() }
        case .deleteLine: beforeCaret = ""
        case .enter: beforeCaret += "\n"
        case .tab: beforeCaret += "\t"
        case .escape, .arrow, .other: break
        }
    }

    var context: TextContext {
        beforeCaret.last.map(TextContext.character) ?? .startOfText
    }
}

struct ReferenceEditor {
    var text: String
    var shortcodeStart: String.Index?

    mutating func type(_ input: KeyInput) {
        switch input {
        case .text(let typed):
            let character = typed.first!
            if let start = shortcodeStart {
                let name = String(text[text.index(after: start)...])
                if ShortcodeSyntax.isNameCharacter(character) {
                    text.append(character)
                } else if character == ":" {
                    if name.isEmpty {
                        text.append(":")
                        shortcodeStart = text.index(before: text.endIndex)
                    } else if let emoji = dictionary[name] {
                        text = String(text[..<start]) + emoji
                        shortcodeStart = nil
                    } else {
                        text.append(":")
                        shortcodeStart = nil
                    }
                } else {
                    text.append(character)
                    shortcodeStart = nil
                }
            } else {
                if character == ":", ShortcodeSyntax.canStartShortcode(after: text.last) {
                    text.append(":")
                    shortcodeStart = text.index(before: text.endIndex)
                } else {
                    text.append(character)
                }
            }
        case .backspace:
            guard !text.isEmpty else { return }
            if let start = shortcodeStart, text.index(before: text.endIndex) == start {
                shortcodeStart = nil
            }
            text.removeLast()
        default:
            fatalError("The reference editor only models typing and backspace.")
        }
    }
}

struct Failure: Error, CustomStringConvertible {
    let keys: [KeyInput]
    let reason: String
    var description: String { "\(reason)\n  keys: \(keys)" }
}

let prefix = "ab "
let suffix = " cd"
let typingKeys: [KeyInput] = [":", "j", "o", "y", "x", " "].map { KeyInput.text($0) } + [.backspace]
let controlKeys: [KeyInput] = [.text(":"), .text("j"), .text("o"), .backspace, .deleteWord, .deleteLine, .paste("x y"), .enter, .escape, .tab, .arrow(.down), .other]

func isRawShortcodeText(_ text: String) -> Bool {
    text.isEmpty || (text.first == ":" && text.dropFirst().allSatisfy { ShortcodeSyntax.isNameCharacter($0) || $0 == ":" })
}

@discardableResult
func run(_ keys: [KeyInput], contextKnown: Bool, compareWithReference: Bool) throws -> String {
    let engine = CompositionEngine(results: FakeResults())
    var field = TextField(beforeCaret: prefix, afterCaret: suffix)
    var reference = ReferenceEditor(text: prefix)
    let emoji = Set(dictionary.values)

    func check(_ result: KeyResult, after step: Int) throws {
        for case .insertText(let text) in result.actions where !emoji.contains(text) && !isRawShortcodeText(text) {
            throw Failure(keys: Array(keys[...step]), reason: "inserted unexpected text \(text.debugDescription)")
        }
        if result.passesThrough, !field.marked.isEmpty || !engine.markedText.isEmpty {
            throw Failure(keys: Array(keys[...step]), reason: "passed a key through while composing")
        }
        if field.marked != engine.markedText {
            throw Failure(keys: Array(keys[...step]), reason: "field marked text \(field.marked.debugDescription) differs from engine \(engine.markedText.debugDescription)")
        }
        if field.afterCaret != suffix {
            throw Failure(keys: Array(keys[...step]), reason: "changed text after the caret")
        }
    }

    for (step, key) in keys.enumerated() {
        let result = engine.handle(key, context: contextKnown ? field.context : .unknown)
        result.actions.forEach { field.apply($0) }
        try check(result, after: step)
        if result.passesThrough { field.passThrough(key) }
        if compareWithReference { reference.type(key) }
    }

    engine.endSession().forEach { field.apply($0) }
    guard field.marked.isEmpty else { throw Failure(keys: keys, reason: "marked text left after ending the session") }
    if compareWithReference, field.beforeCaret != reference.text {
        throw Failure(keys: keys, reason: "got \(field.beforeCaret.debugDescription), reference editor has \(reference.text.debugDescription)")
    }
    return field.beforeCaret
}

func forEachSequence<Key>(of alphabet: [Key], upTo maxLength: Int, _ body: ([Key]) throws -> Void) rethrows -> Int {
    var count = 0
    var sequence: [Key] = []
    func extend() throws {
        try body(sequence)
        count += 1
        guard sequence.count < maxLength else { return }
        for key in alphabet {
            sequence.append(key)
            try extend()
            sequence.removeLast()
        }
    }
    try extend()
    return count
}

func label(_ key: KeyInput) -> String {
    switch key {
    case .text(let text): return text
    case .backspace: return "<"
    default: return "?"
    }
}

func bendTrace(from path: String) throws -> String {
    guard path.hasSuffix(".bend") else { return try String(contentsOfFile: path, encoding: .utf8) }
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["bend", path]
    process.standardOutput = output
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw Failure(keys: [], reason: "bend \(path) exited with status \(process.terminationStatus)")
    }
    return String(decoding: data, as: UTF8.self)
}

enum TraceKey {
    case press(KeyInput)
    case toggleConversion
}

let traceKeys: [TraceKey] = typingKeys.map(TraceKey.press) + [.toggleConversion]

func traceLabel(_ key: TraceKey) -> String {
    switch key {
    case .press(let input): return label(input)
    case .toggleConversion: return "!"
    }
}

func traceText(_ keys: [TraceKey]) -> String {
    let engine = CompositionEngine(results: FakeResults())
    var field = TextField(beforeCaret: prefix, afterCaret: suffix)
    for key in keys {
        switch key {
        case .toggleConversion:
            engine.convertsShortcodes.toggle()
        case .press(let input):
            let result = engine.handle(input, context: field.context)
            result.actions.forEach { field.apply($0) }
            if result.passesThrough { field.passThrough(input) }
        }
    }
    engine.endSession().forEach { field.apply($0) }
    return field.beforeCaret
}

func compareWithBendModel(_ trace: String) throws -> Int {
    let lines = trace.split(separator: "\n").map(String.init)
    var index = 0
    _ = try forEachSequence(of: traceKeys, upTo: 6) { keys in
        let swiftLine = keys.map(traceLabel).joined() + "\t" + traceText(keys)
        guard index < lines.count else {
            throw Failure(keys: [], reason: "the Bend trace ended after \(lines.count) lines, at \(swiftLine.debugDescription)")
        }
        guard lines[index] == swiftLine else {
            throw Failure(keys: [], reason: "Swift engine gives \(swiftLine.debugDescription), Bend model gives \(lines[index].debugDescription)")
        }
        index += 1
    }
    guard index == lines.count else {
        throw Failure(keys: [], reason: "the Bend trace has \(lines.count) lines, Swift produced \(index)")
    }
    return index
}

let bendTracePath = CommandLine.arguments.firstIndex(of: "--bend-trace").flatMap { index in
    CommandLine.arguments.indices.contains(index + 1) ? CommandLine.arguments[index + 1] : nil
}

do {
    let typed = try forEachSequence(of: typingKeys, upTo: 7) { try run($0, contextKnown: true, compareWithReference: true) }
    let controlled = try forEachSequence(of: controlKeys, upTo: 6) { try run($0, contextKnown: true, compareWithReference: false) }
    let blind = try forEachSequence(of: controlKeys, upTo: 6) { try run($0, contextKnown: false, compareWithReference: false) }
    print("✓ \(typed) typing sequences match the reference editor")
    print("✓ \(controlled + blind) sequences with Return, Esc, Tab, arrows and delete shortcuts never touch text outside the shortcode")
    if let bendTracePath {
        let compared = try compareWithBendModel(try bendTrace(from: bendTracePath))
        print("✓ \(compared) sequences of typing and conversion toggles give the same text in the Swift engine and the Bend model")
    }
} catch {
    print("✗ \(error)")
    exit(1)
}
