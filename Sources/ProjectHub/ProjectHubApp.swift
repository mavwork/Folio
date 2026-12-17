import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.servicesProvider = self
        NSUpdateDynamicServices()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows {
                window.makeKeyAndOrderFront(self)
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            AppState.shared.handleIncomingURLs(urls)
        }
    }

    /// Native macOS Finder Service handler ("Добавить в ProjectHub" right at the bottom of Finder's right-click menu).
    @objc func addFolderToProjectHub(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        var urls: [URL] = []

        if let fileURLs = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            urls.append(contentsOf: fileURLs)
        } else if let paths = pboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            urls.append(contentsOf: paths.map { URL(fileURLWithPath: $0) })
        } else if let str = pboard.string(forType: .string) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                urls.append(URL(fileURLWithPath: trimmed))
            }
        }

        guard !urls.isEmpty else { return }
        Task { @MainActor in
            AppState.shared.handleIncomingURLs(urls)
        }
    }
}

struct ProjectHubApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let appState = AppState.shared

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup("Folio") {
            ContentView(state: appState)
                .frame(minWidth: 1000, minHeight: 640)
                .onOpenURL { url in
                    appState.handleIncomingURLs([url])
                }
        }
        .defaultSize(width: 1260, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Command Palette...") {
                    appState.commandQuery = ""
                    appState.isCommandPaletteOpen.toggle()
                }
                .keyboardShortcut("k", modifiers: [.command])

                Button("Switch Language (EN / RU)") {
                    appState.toggleLanguage()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Divider()

                Button("Add Project Folder...") {
                    appState.pickAndAddFolder()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Rescan Projects") {
                    appState.rescan()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Scan Whole Mac") {
                    appState.scanWholeMac()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Divider()

                Button("Copy Path") {
                    appState.copySelectedPaths(relative: false)
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("Copy Project Tree") {
                    appState.copyCurrentProjectTree()
                }
                .keyboardShortcut("t", modifiers: [.command])
            }
        }
    }
}
