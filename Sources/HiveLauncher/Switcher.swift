import AppKit
import Carbon.HIToolbox
import GridCore
import SwiftUI

final class SwitcherState: ObservableObject {
    @Published var cursor: Cursor = .home
}

/// Hive switcher driven while ⌥ is held: ⌥+arrows move, releasing ⌥ (or ⌥Return) opens the item
/// under the cursor, ⌥Esc cancels, ⌥⇥ again jumps back to the red home dot (or cycles to the next item), ⌥Space switches grid and
/// ⌥+a slot's jump key opens that slot at once. The mouse works too: hover moves, click opens.
///
/// Input never needs keyboard focus: the keys are global Carbon hotkeys registered only while the
/// switcher is open, and the ⌥ release is detected by polling the modifier state. So the panel never
/// steals focus, and focus-while-moving can activate other apps without losing the arrows.
final class Switcher {
    private let store: AppStore
    private let state = SwitcherState()
    private var panel: NSPanel?
    private var host: NSView?
    private var screen: NSScreen?
    private var navigationKeys: [HotKey] = []
    private var jumpKeys: [HotKey] = []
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

    /// Called by the global hotkey (⌥⇥). While open, pressing it again cycles to the next item
    /// (⌃⇥-style) or jumps back to the red dot, as chosen in settings.
    func trigger() {
        if isOpen {
            if store.cycleOnRepeat { cycleToNextItem() } else { state.cursor = store.layout.homeCursor; fitPanel() }
            return
        }
        // A grid bound to the display under the mouse takes over; otherwise the current grid stays.
        screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        store.selectGrid(store.config.gridIndex(forDisplay: screen?.localizedName))
        let home = store.layout.homeCursor // the red dot, or the default item under it
        state.cursor = store.startAtHome ? home : (store.lastOpened ?? home)
        previousApp = NSWorkspace.shared.frontmostApplication
        focusedWhileMoving = false
        open()
    }

    private func open() {
        let host = MouseHostingView(rootView: SwitcherView(
            store: store, state: state,
            onHover: { [weak self] place in self?.hover(place) },
            onClick: { [weak self] place in self?.click(place) }
        ))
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
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.host = host
        self.panel = panel
        fitPanel()
        if store.showPanel { panel.orderFrontRegardless() } // blind mode: never shown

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
            HotKey(keyCode: kVK_Space, modifiers: mods) { [weak self] in self?.nextGrid() },
        ]
        registerJumpKeys()

        let held = shortcut.modifierFlags
        releaseTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            if !NSEvent.modifierFlags.isSuperset(of: held) { self?.commit() }
        }
    }

    /// Sizes the panel to the hive (it changes with the grid and when a group row shows) and centres it
    /// on the screen the switcher opened on.
    private func fitPanel() {
        guard let panel, let host else { return }
        let size = host.fittingSize
        let frame = (screen ?? NSScreen.main)?.visibleFrame ?? .zero
        panel.setFrame(NSRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                              width: size.width, height: size.height), display: true)
    }

    /// ⌥+jump key: open that slot at once (a group is entered instead).
    private func registerJumpKeys() {
        let mods = store.shortcut.carbonModifiers
        jumpKeys = store.grid.jumpKeys.compactMap { slot, key in
            JumpKeys.keyCode(for: key).map { code in
                HotKey(keyCode: code, modifiers: mods) { [weak self] in self?.jump(to: slot) }
            }
        }
    }

    private func jump(to slot: Slot) {
        guard isOpen, store.layout.contains(slot) else { return }
        state.cursor = .slot(slot)
        if store.item(at: state.cursor)?.isGroup == true {
            state.cursor = .inGroup(slot, 0)
            fitPanel()
        } else {
            commit()
        }
    }

    /// ⌥Space: the next grid, starting on its red dot.
    private func nextGrid() {
        guard isOpen, store.config.grids.count > 1 else { return }
        store.selectGrid(store.config.nextGridIndex)
        state.cursor = store.layout.homeCursor
        registerJumpKeys()
        fitPanel()
    }

    private func hover(_ place: Cursor) {
        guard isOpen, state.cursor != place else { return }
        state.cursor = place
        fitPanel()
        focusUnderCursor()
        scheduleReturnHome()
    }

    private func click(_ place: Cursor) {
        guard isOpen else { return }
        state.cursor = place
        if store.item(at: place)?.isGroup == true, case let .slot(slot) = place {
            state.cursor = .inGroup(slot, 0)
            fitPanel()
        } else {
            commit()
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

    /// ⌥⇥ again in cycle mode: the next filled slot in reading order, wrapping around.
    private func cycleToNextItem() {
        let from = state.cursor
        state.cursor = store.grid.nextItem(after: from)
        fitPanel()
        if shouldPlaySounds {
            let feedback = MoveFeedback(from: from, to: state.cursor, home: store.layout.homeCursor) { [store] in
                store.item(at: $0) != nil
            }
            sounds.play(feedback, volume: store.soundVolume)
        }
        focusUnderCursor()
        scheduleReturnHome()
    }

    /// One step: moves the cursor, plays its sound and restarts the return-home countdown.
    @discardableResult
    private func move(_ direction: Direction) -> MoveFeedback {
        let from = state.cursor
        state.cursor = store.layout.move(from, direction, groupSizes: store.grid.groupSizes)
        let feedback = MoveFeedback(from: from, to: state.cursor, home: store.layout.homeCursor) { [store] in
            store.item(at: $0) != nil
        }
        fitPanel() // a group row appears or goes away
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
        guard isOpen, store.focusWhileMoving, let running = store.item(at: state.cursor)?.runningApp else { return }
        focusedWhileMoving = true
        running.activate()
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
            self.fitPanel()
        }
        returnHome = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delay), execute: work)
    }

    /// Opens the item under the cursor; on home, an empty slot or a group it behaves like cancel.
    /// An app that was already in front when the switcher opened shows its next window instead.
    private func commit() {
        guard isOpen else { return }
        guard let item = store.item(at: state.cursor), !item.isGroup else { cancel(); return }
        store.lastOpened = state.cursor
        let wasInFront = item.runningApp.map { $0.processIdentifier == previousApp?.processIdentifier } ?? false
        close()
        if wasInFront, let running = item.runningApp, WindowCycler.raiseNextWindow(of: running) { return }
        let moveMouse = store.moveMouseToApp
        item.open { running in
            guard moveMouse, let running else { return }
            MouseMover.moveToFrontWindow(of: running)
        }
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
        jumpKeys = []
        panel?.orderOut(nil)
        panel = nil
        host = nil
    }
}

/// Lets the first click land on a slot even though the panel never becomes key.
private final class MouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// AltTab-style HUD: dark translucent blur, rounded corners, hairline border.
private struct SwitcherView: View {
    @ObservedObject var store: AppStore
    @ObservedObject var state: SwitcherState
    let onHover: (Cursor) -> Void
    let onClick: (Cursor) -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(spacing: 14) {
            if store.config.grids.count > 1 {
                Text(store.grid.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            HiveGridView(store: store, cursor: state.cursor, onHover: onHover, onClick: onClick)
            GroupRow(store: store, cursor: state.cursor, onHover: onHover, onClick: onClick)
        }
            .padding(22)
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .environment(\.colorScheme, .dark)
            .padding(12) // room for the window shadow
    }
}
