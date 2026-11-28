import Carbon
import Foundation

struct KeyboardLayout: Hashable, Identifiable {
    let id: String
    let name: String
}

enum KeyboardLayouts {
    static func enabled() -> [KeyboardLayout] {
        let filter = [
            kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String,
            kTISPropertyInputSourceIsASCIICapable as String: true
        ] as CFDictionary
        let sources = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] ?? []
        return sources.compactMap(layout(from:)).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func currentASCIICapable() -> KeyboardLayout? {
        TISCopyCurrentASCIICapableKeyboardLayoutInputSource().flatMap { layout(from: $0.takeRetainedValue()) }
    }

    private static func layout(from source: TISInputSource) -> KeyboardLayout? {
        guard let id = string(source, kTISPropertyInputSourceID), let name = string(source, kTISPropertyLocalizedName) else { return nil }
        return KeyboardLayout(id: id, name: name)
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        TISGetInputSourceProperty(source, key).map { Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String }
    }
}
