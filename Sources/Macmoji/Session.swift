import AppKit
import Carbon.HIToolbox
import Combine
import MacmojiCore
import MacmojiUI

final class Session {
    static let shared = Session()

    let suggestions: PickerModel
    let engine: CompositionEngine

    private let suggestionPanel: PickerPanel
    private let picker: PickerPanel
    private weak var activeController: InputController?
    private var hotKey: HotKey?
    private var settingsWindow: SettingsWindowController?
    private var pickerRequestedAt: Date?
    private var subscriptions: Set<AnyCancellable> = []
    private let pickerRequestLifetime: TimeInterval = 1.5

    private init() {
        let store = EmojiStore()
        let naturalLanguage = JevSearch(store: store)
        suggestions = PickerModel(store: store, suggestionProvider: naturalLanguage, isBrowsing: false)
        engine = CompositionEngine(results: suggestions)
        suggestionPanel = PickerPanel(model: suggestions)
        picker = PickerPanel(model: PickerModel(store: store, suggestionProvider: naturalLanguage, isBrowsing: true))

        suggestions.onClick = { [weak self] emoji in self?.choose(emoji.character) }
        Settings.shared.$convertsShortcodes
            .sink { [weak self] in self?.engine.convertsShortcodes = $0 }
            .store(in: &subscriptions)
        Settings.shared.$pickerHotKeyEnabled
            .sink { [weak self] in self?.updateHotKey(enabled: $0) }
            .store(in: &subscriptions)
        Settings.shared.$keyboardLayoutID
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.activeController?.applyKeyboardLayout() }
            .store(in: &subscriptions)
        suggestions.$results
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshPanel() }
            .store(in: &subscriptions)
    }

    func activate(_ controller: InputController) {
        if let previous = activeController, previous !== controller, engine.mode != .idle {
            previous.apply(KeyResult(actions: engine.endSession()))
        }
        activeController = controller
        if let requestedAt = pickerRequestedAt, Date().timeIntervalSince(requestedAt) < pickerRequestLifetime {
            pickerRequestedAt = nil
            openPicker()
        }
        refreshPanel()
    }

    func deactivate(_ controller: InputController) {
        guard activeController === controller else { return }
        controller.apply(KeyResult(actions: engine.endSession()))
        activeController = nil
        refreshPanel()
    }

    func openPicker() {
        guard let controller = activeController else {
            pickerRequestedAt = Date()
            InputSourceRegistration.selectMacmoji()
            return
        }
        controller.apply(KeyResult(actions: engine.endSession()))
        refreshPanel()
        picker.present(below: controller.caretRect()) { emoji in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                controller.apply(KeyResult(actions: [.insertText(emoji.character)], chosenEmoji: emoji.character))
            }
        }
    }

    func choose(_ emoji: String) {
        activeController?.apply(engine.choose(emoji))
        refreshPanel()
    }

    func refreshPanel() {
        let isVisible = SuggestionPanelPolicy.isVisible(
            mode: engine.mode,
            query: engine.query,
            hasResults: suggestions.hasResults,
            isSuggesting: suggestions.isSuggesting,
            hasClient: activeController != nil
        )
        if isVisible {
            suggestionPanel.show(below: activeController?.caretRect())
        } else if suggestionPanel.isVisible {
            suggestionPanel.hide()
        }
    }

    func showSettings() {
        let controller = settingsWindow ?? SettingsWindowController()
        settingsWindow = controller
        controller.present()
    }

    func menu(target: InputController) -> NSMenu {
        let menu = NSMenu()

        let picker = NSMenuItem(title: "Emoji Picker", action: #selector(InputController.openPicker(_:)), keyEquivalent: " ")
        picker.keyEquivalentModifierMask = [.control, .command]
        picker.target = target
        menu.addItem(picker)

        let shortcodes = NSMenuItem(title: "Convert :shortcodes: as You Type", action: #selector(InputController.toggleShortcodes(_:)), keyEquivalent: "")
        shortcodes.state = Settings.shared.convertsShortcodes ? .on : .off
        shortcodes.target = target
        menu.addItem(shortcodes)

        let layouts = NSMenu()
        let currentLayout = Settings.shared.effectiveKeyboardLayoutID
        for layout in KeyboardLayouts.enabled() {
            let item = NSMenuItem(title: layout.name, action: #selector(InputController.chooseKeyboardLayout(_:)), keyEquivalent: "")
            item.representedObject = layout.id
            item.state = layout.id == currentLayout ? .on : .off
            item.target = target
            layouts.addItem(item)
        }
        let layoutItem = NSMenuItem(title: "Keyboard Layout", action: nil, keyEquivalent: "")
        layoutItem.submenu = layouts
        menu.addItem(layoutItem)

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Macmoji Settings…", action: #selector(InputController.showSettings(_:)), keyEquivalent: "")
        settings.target = target
        menu.addItem(settings)
        return menu
    }

    private func updateHotKey(enabled: Bool) {
        hotKey = enabled
            ? HotKey(keyCode: kVK_Space, modifiers: controlKey | cmdKey) { [weak self] in self?.togglePicker() }
            : nil
    }

    private func togglePicker() {
        if picker.isVisible {
            picker.hide()
        } else {
            openPicker()
        }
    }
}
