import AppKit
import InputMethodKit

switch CommandLine.arguments.dropFirst().first {
case "--install":
    exit(InputSourceRegistration.install() ? 0 : 1)
case "--uninstall":
    InputSourceRegistration.uninstall()
    exit(0)
default:
    break
}

let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String ?? "com.macmoji.inputmethod.Macmoji_Connection"
let server = IMKServer(name: connectionName, bundleIdentifier: Bundle.main.bundleIdentifier)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
_ = Session.shared
withExtendedLifetime(server) { app.run() }
