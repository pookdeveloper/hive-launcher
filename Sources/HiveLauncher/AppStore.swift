import AppKit
import GridCore

struct LaunchableApp: Hashable {
    let url: URL
    var name: String { FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "") }
    var icon: NSImage { NSWorkspace.shared.icon(forFile: url.path) }
    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleURL?.standardizedFileURL == url.standardizedFileURL }
    }
}

/// Hive configuration persisted in UserDefaults.
/// Slots outside the current layout are kept, so shrinking and growing the hive loses nothing.
final class AppStore: ObservableObject {
    private enum Key {
        static let rows = "hiveRows"
        static let columns = "hiveColumns"
        static let columnsPerSide = "hiveColumnsPerSide" // before odd widths: half the columns
        static let disabledSlots = "hiveDisabledSlots"
        static let homeX = "hiveHomeX" // -1 or missing: centre
        static let homeY = "hiveHomeY"
        static let slots = "hiveSlots"
        static let startAtHome = "startAtHome"
        static let lastOpenedSlot = "lastOpenedSlot"
        static let showPanel = "showPanel"
        static let moveMouseToApp = "moveMouseToApp"
        static let focusWhileMoving = "focusWhileMoving"
        static let returnHomeDelayMs = "returnHomeDelayMs"
        static let soundMode = "soundMode"
        static let soundVolume = "soundVolume"
        static let hotKeyCode = "hotKeyCode"
        static let hotKeyModifiers = "hotKeyModifiers"
        static let hotKeyLabel = "hotKeyLabel"
    }

    private let defaults: UserDefaults

    @Published var layout: HiveLayout { didSet { save() } }
    /// Apps by slot ("r,c").
    @Published private(set) var slots: [Cursor: LaunchableApp] { didSet { save() } }
    /// true: every shortcut starts on the red dot. false: starts on the last opened app.
    @Published var startAtHome: Bool { didSet { save() } }
    /// false: blind mode, the user navigates the hive from memory with no panel on screen.
    @Published var showPanel: Bool { didSet { save() } }
    /// Warp the mouse pointer to the centre of the opened app's front window.
    @Published var moveMouseToApp: Bool { didSet { save() } }
    /// Bring each running app to the front as the cursor passes over it.
    @Published var focusWhileMoving: Bool { didSet { save() } }
    /// Idle time after a move before the cursor snaps back to the red dot. 0 disables it.
    @Published var returnHomeDelayMs: Int { didSet { save() } }
    /// When move sounds play (default: only in blind mode).
    @Published var soundMode: SoundMode { didSet { save() } }
    /// Move sound volume, 0...1, relative to the system volume.
    @Published var soundVolume: Double { didSet { save() } }
    /// Global shortcut that opens the hive; its modifiers are held while navigating.
    @Published var shortcut: Shortcut { didSet { save() } }
    /// Runtime only: the global shortcut is suspended while the settings recorder listens.
    @Published var isRecordingShortcut = false
    /// Runtime only: true when macOS refused to register the shortcut (already taken).
    @Published var shortcutUnavailable = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        Self.migrateLegacySettings(into: defaults)
        let rows = defaults.integer(forKey: Key.rows)
        let columns = defaults.integer(forKey: Key.columns)
        let legacyColumns = defaults.integer(forKey: Key.columnsPerSide) * 2
        let disabled = Set((defaults.stringArray(forKey: Key.disabledSlots) ?? []).compactMap(Self.decodeSlot))
        var home: HomePoint?
        if let x = defaults.object(forKey: Key.homeX) as? Int, let y = defaults.object(forKey: Key.homeY) as? Int,
           x >= 0, y >= 0 {
            home = HomePoint(x: x, y: y)
        }
        layout = HiveLayout(rows: rows > 0 ? rows : 3,
                            columns: columns > 0 ? columns : (legacyColumns > 0 ? legacyColumns : 4),
                            disabled: disabled, placedHome: home)
        startAtHome = defaults.object(forKey: Key.startAtHome) as? Bool ?? true
        showPanel = defaults.object(forKey: Key.showPanel) as? Bool ?? true
        moveMouseToApp = defaults.bool(forKey: Key.moveMouseToApp)
        focusWhileMoving = defaults.bool(forKey: Key.focusWhileMoving)
        returnHomeDelayMs = max(0, defaults.integer(forKey: Key.returnHomeDelayMs))
        soundMode = defaults.string(forKey: Key.soundMode).flatMap(SoundMode.init) ?? .blindOnly
        soundVolume = defaults.object(forKey: Key.soundVolume) as? Double ?? 0.4
        if let code = defaults.object(forKey: Key.hotKeyCode) as? Int,
           let mods = defaults.object(forKey: Key.hotKeyModifiers) as? Int, mods != 0,
           let label = defaults.string(forKey: Key.hotKeyLabel) {
            shortcut = Shortcut(keyCode: code, carbonModifiers: mods, keyLabel: label)
        } else {
            shortcut = .default
        }

        var loaded: [Cursor: LaunchableApp] = [:]
        for (key, path) in defaults.dictionary(forKey: Key.slots) as? [String: String] ?? [:] {
            guard let place = Self.decode(key), FileManager.default.fileExists(atPath: path) else { continue }
            loaded[place] = LaunchableApp(url: URL(fileURLWithPath: path))
        }
        slots = loaded
    }

    /// The app was called GridLauncher (bundle id local.gridlauncher) before; carry its settings over once.
    private static func migrateLegacySettings(into defaults: UserDefaults) {
        guard defaults.object(forKey: Key.rows) == nil,
              let legacy = defaults.persistentDomain(forName: "local.gridlauncher") else { return }
        for (key, value) in legacy { defaults.set(value, forKey: key) }
    }

    /// Position of the last app opened from the switcher, kept across restarts.
    var lastOpened: Cursor? {
        get { defaults.string(forKey: Key.lastOpenedSlot).flatMap(Self.decode) }
        set { defaults.set(newValue.flatMap(Self.encode), forKey: Key.lastOpenedSlot) }
    }

    private static func encode(_ slot: Slot) -> String { "\(slot.row),\(slot.column)" }

    private static func encode(_ place: Cursor) -> String? {
        switch place {
        case .home: return nil
        case let .slot(slot): return encode(slot)
        }
    }

    private static func decodeSlot(_ key: String) -> Slot? {
        let parts = key.split(separator: ",").compactMap { Int($0) }
        return parts.count == 2 ? Slot(row: parts[0], column: parts[1]) : nil
    }

    private static func decode(_ key: String) -> Cursor? {
        decodeSlot(key).map(Cursor.slot)
    }

    var hasVisibleApps: Bool { slots.keys.contains(where: layout.canHoldApp) }

    func app(at place: Cursor) -> LaunchableApp? {
        layout.canHoldApp(place) ? slots[place] : nil
    }

    func assign(_ url: URL?, to place: Cursor) {
        slots[place] = url.map(LaunchableApp.init)
    }

    /// Moves the app at `source` to `target`; an app already at `target` takes `source`'s place.
    func moveApp(from source: Cursor, to target: Cursor) {
        guard source != target, layout.canHoldApp(target), let app = app(at: source) else { return }
        var slots = slots
        slots[source] = slots[target]
        slots[target] = app
        self.slots = slots // one change, one save
    }

    private func save() {
        defaults.set(layout.rows, forKey: Key.rows)
        defaults.set(layout.columns, forKey: Key.columns)
        defaults.set(layout.disabled.map(Self.encode), forKey: Key.disabledSlots)
        defaults.set(layout.placedHome?.x ?? -1, forKey: Key.homeX)
        defaults.set(layout.placedHome?.y ?? -1, forKey: Key.homeY)
        defaults.set(startAtHome, forKey: Key.startAtHome)
        defaults.set(showPanel, forKey: Key.showPanel)
        defaults.set(moveMouseToApp, forKey: Key.moveMouseToApp)
        defaults.set(focusWhileMoving, forKey: Key.focusWhileMoving)
        defaults.set(returnHomeDelayMs, forKey: Key.returnHomeDelayMs)
        defaults.set(soundMode.rawValue, forKey: Key.soundMode)
        defaults.set(soundVolume, forKey: Key.soundVolume)
        defaults.set(shortcut.keyCode, forKey: Key.hotKeyCode)
        defaults.set(shortcut.carbonModifiers, forKey: Key.hotKeyModifiers)
        defaults.set(shortcut.keyLabel, forKey: Key.hotKeyLabel)
        let encoded = Dictionary(uniqueKeysWithValues: slots.compactMap { place, app in
            Self.encode(place).map { ($0, app.url.path) }
        })
        defaults.set(encoded, forKey: Key.slots)
    }
}
