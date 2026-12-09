import AppKit
import Carbon.HIToolbox
import GridCore
import SwiftUI

final class SwitcherState: ObservableObject {
    @Published var cursor: Cursor = .home
}

/// Hive switcher driven while ⌥ is held: ⌥+arrows move, releasing ⌥ (or ⌥Return) opens the app
/// under the cursor, ⌥Esc cancels, ⌥⇥ again jumps back to the red home dot.
///
/// Input never needs keyboard focus: the keys are global Carbon hotkeys registered only while the
/// switcher is open, and the ⌥ release is detected by polling the modifier state. So the panel never
/// steals focus, and focus-while-moving can activate other apps without losing the arrows.
final class Switcher {
    private let store: AppStore
    private let state = SwitcherState()
    private var panel: NSPanel?
    private var navigationKeys: [HotKey] = []
    private var releaseTimer: Timer?
    /// App that was in front when the switcher opened, restored on cancel in focus-while-moving mode.
    private var previousApp: NSRunningApplication?
    private var focusedWhileMoving = false
    /// Pending "snap back to the red dot" after the user stops moving.
    private var returnHome: DispatchWorkItem?
    /// Repeats the held arrow at the macOS key-repeat rate until it is released or hits a wall.
    private var repeatTimer: Timer?
    private var didRepeat = false
    private let sounds = SoundPlayer()

    init(store: AppStore) {
        self.store = store
    }

    private var isOpen: Bool { panel != nil }

    /// Called by the global hotkey (⌥⇥).
    func trigger() {
        let home = store.layout.homeCursor // the red dot, or the default app under it
        if isOpen { state.cursor = home; return }
        state.cursor = store.startAtHome ? home : (store.lastOpened ?? home)
        previousApp = NSWorkspace.shared.frontmostApplication
        focusedWhileMoving = false
        open()
    }

    private func open() {
        let host = NSHostingView(rootView: SwitcherView(store: store, state: state))
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: host.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .popUpMenu
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.center()
        if store.showPanel { panel.orderFrontRegardless() } // blind mode: never shown
        self.panel = panel

        // Navigation uses the same modifiers as the shortcut; releasing them opens the selection.
        let shortcut = store.shortcut
        let mods = shortcut.carbonModifiers
        let arrows: [(Int, Direction)] = [
            (kVK_LeftArrow, .left), (kVK_RightArrow, .right), (kVK_UpArrow, .up), (kVK_DownArrow, .down),
        ]
        navigationKeys = arrows.map { key, direction in
            HotKey(keyCode: key, modifiers: mods, onRelease: { [weak self] in self?.stopRepeat() }) { [weak self] in
                self?.startRepeat(direction)
            }
        } + [
            HotKey(keyCode: kVK_Return, modifiers: mods) { [weak self] in self?.commit() },
            HotKey(keyCode: kVK_Escape, modifiers: mods) { [weak self] in self?.cancel() },
        ]

        let held = shortcut.modifierFlags
        releaseTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            if !NSEvent.modifierFlags.isSuperset(of: held) { self?.commit() }
        }
    }

    /// Arrow pressed: move once now, then keep moving at the macOS key-repeat rate.
    private func startRepeat(_ direction: Direction) {
        stopRepeat()
        didRepeat = false
        guard move(direction) != .wall else { return }
        focusUnderCursor()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: NSEvent.keyRepeatDelay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: NSEvent.keyRepeatInterval, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.didRepeat = true
                if self.move(direction) == .wall { self.stopRepeat() }
            }
        }
    }

    /// Arrow released (or a wall reached). Focus was held back while repeating; apply it now.
    private func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        if didRepeat {
            didRepeat = false
            focusUnderCursor()
        }
    }

    /// One step: moves the cursor, plays its sound and restarts the return-home countdown.
    @discardableResult
    private func move(_ direction: Direction) -> MoveFeedback {
        let from = state.cursor
        state.cursor = store.layout.move(from, direction)
        let feedback = MoveFeedback(from: from, to: state.cursor, home: store.layout.homeCursor) { [store] in
            store.app(at: $0) != nil
        }
        if shouldPlaySounds { sounds.play(feedback, volume: store.soundVolume) }
        scheduleReturnHome()
        return feedback
    }

    private var shouldPlaySounds: Bool {
        switch store.soundMode {
        case .off: return false
        case .blindOnly: return !store.showPanel
        case .always: return true
        }
    }

    /// Focus-while-moving: bring the running app under the cursor to the front.
    private func focusUnderCursor() {
        guard isOpen, store.focusWhileMoving, let app = store.app(at: state.cursor), app.isRunning else { return }
        focusedWhileMoving = true
        activate(app, moveMouse: false)
    }

    /// Restarts the idle timer; when it fires with the switcher still open, the cursor goes home.
    private func scheduleReturnHome() {
        returnHome?.cancel()
        returnHome = nil
        let delay = store.returnHomeDelayMs
        guard delay > 0 else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isOpen else { return }
            self.state.cursor = self.store.layout.homeCursor
        }
        returnHome = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delay), execute: work)
    }

    /// Opens the app under the cursor; on home or an empty slot it behaves like cancel.
    private func commit() {
        guard isOpen else { return }
        guard let app = store.app(at: state.cursor) else { cancel(); return }
        store.lastOpened = state.cursor
        close()
        activate(app, moveMouse: store.moveMouseToApp)
    }

    private func cancel() {
        guard isOpen else { return }
        close()
        if focusedWhileMoving, let previousApp { previousApp.activate() }
    }

    private func close() {
        releaseTimer?.invalidate()
        releaseTimer = nil
        returnHome?.cancel()
        returnHome = nil
        repeatTimer?.invalidate()
        repeatTimer = nil
        didRepeat = false
        navigationKeys = [] // unregisters ⌥+arrows so they work normally in other apps again
        panel?.orderOut(nil)
        panel = nil
    }

    /// Launches the app if needed, otherwise brings it to the front.
    private func activate(_ app: LaunchableApp, moveMouse: Bool) {
        NSWorkspace.shared.openApplication(at: app.url, configuration: .init()) { running, error in
            if let error { NSLog("HiveLauncher: failed to open \(app.url.path): \(error)") }
            guard moveMouse, let running else { return }
            DispatchQueue.main.async { MouseMover.moveToFrontWindow(of: running) }
        }
    }
}

/// AltTab-style HUD: dark translucent blur, rounded corners, hairline border.
private struct SwitcherView: View {
    @ObservedObject var store: AppStore
    @ObservedObject var state: SwitcherState

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        HiveGridView(store: store, cursor: state.cursor)
            .padding(22)
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .environment(\.colorScheme, .dark)
            .padding(12) // room for the window shadow
    }
}
