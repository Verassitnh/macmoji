import AppKit
import MacmojiUI
import SwiftUI

final class SettingsWindowController {
    private let window: NSWindow

    init() {
        window = EditingWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Macmoji Settings"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(settings: .shared, form: JevKeyForm()))
        window.center()
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

final class JevKeyForm: ObservableObject {
    @Published var draft = ""
}

private struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var form: JevKeyForm

    private let layouts = KeyboardLayouts.enabled()
    private let keyboardSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!

    var body: some View {
        Form {
            Section {
                Toggle("Convert :shortcodes: as you type", isOn: $settings.convertsShortcodes)
                Toggle("Open the picker with ⌃⌘Space", isOn: $settings.pickerHotKeyEnabled)
                Picker("Keyboard layout", selection: layoutSelection) {
                    ForEach(layouts) { layout in
                        Text(layout.name).tag(Optional(layout.id))
                    }
                }
            }

            Section {
                if settings.hasJevKey {
                    LabeledContent("Jev API key") {
                        HStack {
                            Text("Saved in Keychain").foregroundStyle(.secondary)
                            Button("Remove") { settings.setJevKey(nil) }
                        }
                    }
                } else {
                    LabeledContent("Jev API key") {
                        HStack {
                            SecureField("Paste your key", text: $form.draft)
                                .textFieldStyle(.roundedBorder)
                            Button("Paste") {
                                form.draft = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? form.draft
                            }
                            Button("Save") {
                                settings.setJevKey(form.draft)
                                form.draft = ""
                            }
                            .disabled(form.draft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
            } header: {
                Text("Natural-language search")
            } footer: {
                Text("With a key, searches like :long_day or :tired_of_meetings also get emoji suggested by Jev.")
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text("Macmoji's menu bar icon is the macOS input menu.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Show or Hide…") { NSWorkspace.shared.open(keyboardSettingsURL) }
                }
            } footer: {
                Text("In Keyboard settings, open Input Sources › Edit… and turn “Show Input menu in menu bar” on or off.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 420)
    }

    private var layoutSelection: Binding<String?> {
        Binding(
            get: { settings.effectiveKeyboardLayoutID },
            set: { settings.keyboardLayoutID = $0 }
        )
    }
}
