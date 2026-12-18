import AppKit

@main
enum NetworkModesApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = NetworkModesDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class NetworkModesDelegate: NSObject, NSApplicationDelegate {
    private let store = ProfileStore()
    private var menu: StatusMenuController?

    func applicationDidFinishLaunching(_: Notification) {
        menu = StatusMenuController(store: store)
        if !UserDefaults.standard.bool(forKey: "hasShownSettings") {
            UserDefaults.standard.set(true, forKey: "hasShownSettings")
            SettingsWindow.show(store: store)
        }
    }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        SettingsWindow.show(store: store)
        return true
    }
}
