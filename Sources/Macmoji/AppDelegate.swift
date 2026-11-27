import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    static let globeKeyDefaultsKey = "GlobeKeyOpensPicker"

    private let store = EmojiStore()
    private let monitor = HotkeyMonitor()
    private lazy var picker = PickerController(store: store)
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.opensOnGlobeKey = UserDefaults.standard.bool(forKey: Self.globeKeyDefaultsKey)
        monitor.onTrigger = { [weak self] in self?.handleShortcut() }
        monitor.isPaused = { [weak self] in self?.picker.isVisible ?? false }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.monitor.resetBuffer() }

        startWhenTrusted()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        handleShortcut()
        return false
    }

    private func startWhenTrusted() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(options), monitor.start() { return }

        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard let self, AXIsProcessTrusted(), self.monitor.start() else { return }
            timer.invalidate()
            self.permissionTimer = nil
        }
    }

    private func handleShortcut() {
        if picker.isVisible {
            picker.dismiss()
            return
        }

        let context = TypingContext.capture(typedBuffer: monitor.typedBuffer)
        let shortcode = context.shortcode

        if let shortcode, shortcode.isClosed, let emoji = store.exactMatch(for: shortcode.name) {
            insert(emoji, replacing: shortcode)
            return
        }

        picker.show(query: shortcode?.name ?? "", near: context.caretRect) { [weak self] emoji in
            self?.insert(emoji, replacing: shortcode)
        }
    }

    private func insert(_ emoji: Emoji, replacing shortcode: TypedShortcode?) {
        store.recordUse(of: emoji)
        monitor.resetBuffer()
        Inserter.replace(deletingCharacters: shortcode?.characterCount ?? 0, with: emoji.character)
    }
}
