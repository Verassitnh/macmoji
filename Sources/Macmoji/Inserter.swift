import AppKit
import Carbon.HIToolbox

enum Inserter {
    static let syntheticEventMarker: Int64 = 0x4D41_434D_4F4A_49
    private static let heldModifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskSecondaryFn]
    private static let queue = DispatchQueue(label: "macmoji.inserter")

    static func replace(deletingCharacters deleteCount: Int, with text: String) {
        queue.async {
            waitForModifiersToBeReleased()
            for _ in 0..<deleteCount {
                postKey(CGKeyCode(kVK_Delete))
            }
            type(text)
        }
    }

    private static func waitForModifiersToBeReleased(timeout: TimeInterval = 1.5) {
        let deadline = Date().addingTimeInterval(timeout)
        while !CGEventSource.flagsState(.combinedSessionState).intersection(heldModifiers).isEmpty, Date() < deadline {
            usleep(10_000)
        }
    }

    private static func postKey(_ keyCode: CGKeyCode, unicode: [UniChar]? = nil) {
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown) else { continue }
            event.flags = []
            event.setIntegerValueField(.eventSourceUserData, value: syntheticEventMarker)
            if let unicode {
                event.keyboardSetUnicodeString(stringLength: unicode.count, unicodeString: unicode)
            }
            event.post(tap: .cghidEventTap)
            usleep(3_000)
        }
    }

    private static func type(_ text: String) {
        var chunk: [UniChar] = []
        for character in text {
            let units = Array(String(character).utf16)
            if chunk.count + units.count > 20, !chunk.isEmpty {
                postKey(0, unicode: chunk)
                chunk.removeAll()
            }
            chunk.append(contentsOf: units)
        }
        if !chunk.isEmpty { postKey(0, unicode: chunk) }
    }
}
