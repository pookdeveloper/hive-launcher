import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = AppStore()
    private lazy var switcher = Switcher(store: store)
    private var hotKey: HotKey?
    private var subscriptions = Set<AnyCancellable>()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.3x3", accessibilityDescription: "HiveLauncher")
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item

        // Re-register whenever the shortcut changes; suspend it while a new one is being recorded.
        store.$shortcut.combineLatest(store.$isRecordingShortcut)
            .sink { [weak self] shortcut, recording in self?.registerHotKey(recording ? nil : shortcut) }
            .store(in: &subscriptions)

        if !store.hasVisibleApps { openSettings() }
    }

    private func registerHotKey(_ shortcut: Shortcut?) {
        hotKey = nil
        guard let shortcut else { return }
        let key = HotKey(keyCode: shortcut.keyCode, modifiers: shortcut.carbonModifiers) { [weak self] in
            self?.switcher.trigger()
        }
        hotKey = key
        store.shortcutUnavailable = !key.isRegistered
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let controller = NSHostingController(rootView: SettingsWindowContent(store: store))
            // Window can grow freely; it never gets narrower than the hive needs, and scrolls vertically.
            controller.sizingOptions = [.minSize]
            let window = NSWindow(contentViewController: controller)
            window.title = "HiveLauncher"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            // Open at the full settings height, but never taller than the screen (the title bar included).
            let ideal = NSHostingView(rootView: SettingsView(store: store)).fittingSize
            let screenHeight = (NSScreen.main?.visibleFrame.height ?? 800) - 40
            window.setContentSize(NSSize(width: ideal.width, height: min(ideal.height, screenHeight)))
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.center()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
