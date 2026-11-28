import Carbon
import Foundation

enum InputSourceRegistration {
    private static let registrationTimeout: TimeInterval = 3
    static var sourceID: String { Bundle.main.bundleIdentifier ?? "com.macmoji.inputmethod.Macmoji" }

    static func install() -> Bool {
        if Settings.shared.keyboardLayoutID == nil, let current = KeyboardLayouts.currentASCIICapable() {
            Settings.shared.keyboardLayoutID = current.id
        }
        guard TISRegisterInputSource(Bundle.main.bundleURL as CFURL) == noErr else { return false }
        let deadline = Date().addingTimeInterval(registrationTimeout)
        var sources = macmojiSources()
        while sources.isEmpty, Date() < deadline {
            usleep(100_000)
            sources = macmojiSources()
        }
        sources.forEach { TISEnableInputSource($0) }
        return !sources.isEmpty && selectMacmoji()
    }

    static func uninstall() {
        macmojiSources().forEach { TISDisableInputSource($0) }
    }

    @discardableResult
    static func selectMacmoji() -> Bool {
        guard let source = macmojiSources().first else { return false }
        return TISSelectInputSource(source) == noErr
    }

    private static func macmojiSources() -> [TISInputSource] {
        let filter = [kTISPropertyInputSourceID as String: sourceID] as CFDictionary
        return TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] ?? []
    }
}
