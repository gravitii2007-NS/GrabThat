import AppKit
import SwiftUI

@main
struct GrabThatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var manager: DownloadManager

    init() {
        AppSettings.registerDefaults()
        _manager = StateObject(wrappedValue: DownloadManager())
    }

    var body: some Scene {
        WindowGroup("GrabThat") {
            ContentView()
                .environmentObject(manager)
                .frame(minWidth: 680, minHeight: 440)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Settings {
            SettingsView()
                .environmentObject(manager)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched with `swift run`, harmless inside the .app.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
