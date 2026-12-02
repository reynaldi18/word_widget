import SwiftUI

@main
struct WordWidgetApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = WordStore.shared

    var body: some Scene {
        MenuBarExtra(isInserted: Binding(
            get: { store.showMenuBarIcon },
            set: { store.showMenuBarIcon = $0 })
        ) {
            MenuBarView().environment(store)
        } label: {
            MenuBarLabel().environment(store)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarLabel: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        if store.showWordInMenuBar, let word = store.current?.entry.word {
            Text(word)
        } else {
            Image(systemName: "character.book.closed.fill")
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// True when the user opened the app themselves (not at login, not via a wordwidget:// link).
    private var openedByUser = true

    func applicationWillFinishLaunching(_ notification: Notification) {
        if let event = NSAppleEventManager.shared().currentAppleEvent {
            let atLogin = event.eventID == AEEventID(kAEOpenApplication)
                && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
            let byURL = event.eventClass == AEEventClass(kInternetEventClass)
            openedByUser = !atLogin && !byURL
        }
        registerURLHandler()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerURLHandler()
        WordStore.shared.start()
        WidgetWindowController.shared.sync()
        EditMenu.installIfNeeded()
        // With the menu bar icon hidden there is nothing to click, so show Settings instead.
        if !WordStore.shared.showMenuBarIcon && openedByUser {
            SettingsWindowController.shared.show()
        }
    }

    // MARK: wordwidget:// links from the native widget

    private func registerURLHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleGetURL(_:withReply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let string = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let components = URLComponents(string: string),
              components.scheme == "wordwidget" else { return }
        switch components.host {
        case "speak":
            let word = components.queryItems?.first(where: { $0.name == "w" })?.value
                ?? WordStore.shared.current?.entry.word
            if let word { Speaker.shared.speak(word) }
        case "settings":
            SettingsWindowController.shared.show()
        default:
            break
        }
    }

    /// Opening the app again (e.g. from Launchpad) shows the settings window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return false
    }
}
