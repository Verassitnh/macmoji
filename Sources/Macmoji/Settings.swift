import Combine
import Foundation

final class Settings: ObservableObject {
    static let shared = Settings()

    private enum Key {
        static let convertsShortcodes = "ConvertShortcodes"
        static let pickerHotKeyEnabled = "PickerHotKeyEnabled"
        static let keyboardLayoutID = "KeyboardLayoutID"
        static let jevAccount = "jev-api-key"
    }

    private let defaults = UserDefaults.standard

    @Published var convertsShortcodes: Bool {
        didSet { defaults.set(convertsShortcodes, forKey: Key.convertsShortcodes) }
    }

    @Published var pickerHotKeyEnabled: Bool {
        didSet { defaults.set(pickerHotKeyEnabled, forKey: Key.pickerHotKeyEnabled) }
    }

    @Published var keyboardLayoutID: String? {
        didSet { defaults.set(keyboardLayoutID, forKey: Key.keyboardLayoutID) }
    }

    @Published private(set) var hasJevKey: Bool
    private(set) var jevKey: String?

    private init() {
        defaults.register(defaults: [Key.convertsShortcodes: true, Key.pickerHotKeyEnabled: true])
        convertsShortcodes = defaults.bool(forKey: Key.convertsShortcodes)
        pickerHotKeyEnabled = defaults.bool(forKey: Key.pickerHotKeyEnabled)
        keyboardLayoutID = defaults.string(forKey: Key.keyboardLayoutID)
        jevKey = Keychain.read(Key.jevAccount)
        hasJevKey = jevKey != nil
    }

    var effectiveKeyboardLayoutID: String? {
        keyboardLayoutID ?? KeyboardLayouts.currentASCIICapable()?.id
    }

    func setJevKey(_ key: String?) {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            Keychain.delete(Key.jevAccount)
        } else {
            Keychain.save(trimmed, for: Key.jevAccount)
        }
        jevKey = trimmed.isEmpty ? nil : trimmed
        hasJevKey = jevKey != nil
    }
}
