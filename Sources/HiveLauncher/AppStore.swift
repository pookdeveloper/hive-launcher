import AppKit
import GridCore

/// Hive configuration persisted in UserDefaults: every grid as JSON (the export format) plus the app settings.
/// Items outside the current layout are kept, so shrinking and growing the hive loses nothing.
final class AppStore: ObservableObject {
    private enum Key {
        static let config = "hiveConfig"
        // Single-grid keys from earlier versions, read once to build the first grid.
        static let rows = "hiveRows"
        static let columns = "hiveColumns"
        static let columnsPerSide = "hiveColumnsPerSide"
        static let disabledSlots = "hiveDisabledSlots"
        static let homeX = "hiveHomeX"
        static let homeY = "hiveHomeY"
        static let slots = "hiveSlots"

        static let startAtHome = "startAtHome"
        static let cycleOnRepeat = "cycleOnRepeat"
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

    /// Every grid and which one is in use.
    @Published var config: HiveConfig { didSet { save() } }
    /// true: every shortcut starts on the red dot. false: starts on the last opened item.
    @Published var startAtHome: Bool { didSet { save() } }
    /// true: pressing the shortcut key again moves to the next item, like ⌃⇥. false: back to the red dot.
    @Published var cycleOnRepeat: Bool { didSet { save() } }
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
        config = Self.loadConfig(from: defaults)
        startAtHome = defaults.object(forKey: Key.startAtHome) as? Bool ?? true
        cycleOnRepeat = defaults.bool(forKey: Key.cycleOnRepeat)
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
        save() // writes the grids in the current format, migrating earlier single-grid settings
    }

    /// The app was called GridLauncher (bundle id local.gridlauncher) before; carry its settings over once.
    private static func migrateLegacySettings(into defaults: UserDefaults) {
        guard defaults.object(forKey: Key.rows) == nil, defaults.data(forKey: Key.config) == nil,
              let legacy = defaults.persistentDomain(forName: "local.gridlauncher") else { return }
        for (key, value) in legacy { defaults.set(value, forKey: key) }
    }

    /// The saved grids, or a first grid built from the single-grid keys of earlier versions.
    private static func loadConfig(from defaults: UserDefaults) -> HiveConfig {
        if let data = defaults.data(forKey: Key.config), let config = try? HiveConfig(json: data) { return config }
        let rows = defaults.integer(forKey: Key.rows)
        let columns = defaults.integer(forKey: Key.columns)
        let legacyColumns = defaults.integer(forKey: Key.columnsPerSide) * 2
        let disabled = Set((defaults.stringArray(forKey: Key.disabledSlots) ?? []).compactMap(HiveGrid.slot(forKey:)))
        var home: HomePoint?
        if let x = defaults.object(forKey: Key.homeX) as? Int, let y = defaults.object(forKey: Key.homeY) as? Int,
           x >= 0, y >= 0 {
            home = HomePoint(x: x, y: y)
        }
        let layout = HiveLayout(rows: rows > 0 ? rows : 3,
                                columns: columns > 0 ? columns : (legacyColumns > 0 ? legacyColumns : 4),
                                disabled: disabled, placedHome: home)
        var items: [Slot: SlotItem] = [:]
        for (key, path) in defaults.dictionary(forKey: Key.slots) as? [String: String] ?? [:] {
            if let slot = HiveGrid.slot(forKey: key) { items[slot] = .app(path: path) }
        }
        return HiveConfig(grids: [HiveGrid(name: "Main", layout: layout, items: items)])
    }

    // MARK: Current grid

    var grid: HiveGrid {
        get { config.grids[config.current] }
        set { config.grids[config.current] = newValue }
    }

    var layout: HiveLayout {
        get { grid.layout }
        set { grid.layout = newValue }
    }

    var hasVisibleApps: Bool { config.grids.contains { grid in grid.items.keys.contains(where: grid.layout.contains) } }

    func item(at place: Cursor) -> SlotItem? { grid.item(at: place) }

    func assign(_ item: SlotItem?, to place: Cursor) {
        guard case let .slot(slot) = place else { return }
        grid.items[slot] = item
    }

    /// Moves the item at `source` to `target`; an item already at `target` takes `source`'s place.
    /// Jump keys stay with their slots.
    func moveItem(from source: Cursor, to target: Cursor) {
        guard source != target, case let .slot(from) = source, case let .slot(to) = target,
              layout.contains(to), let item = item(at: source) else { return }
        var grid = grid
        grid.items[from] = grid.items[to]
        grid.items[to] = item
        self.grid = grid // one change, one save
    }

    func setJumpKey(_ key: String?, for place: Cursor) {
        guard case let .slot(slot) = place else { return }
        grid.setJumpKey(key, for: slot)
    }

    // MARK: Grids

    func selectGrid(_ index: Int) {
        guard config.grids.indices.contains(index), index != config.current else { return }
        config.current = index
    }

    func addGrid() {
        var config = config
        config.grids.append(HiveGrid(name: "Grid \(config.grids.count + 1)", layout: layout))
        config.current = config.grids.count - 1
        self.config = config
    }

    func removeCurrentGrid() {
        guard config.grids.count > 1 else { return }
        var config = config
        config.grids.remove(at: config.current)
        config.current = min(config.current, config.grids.count - 1)
        self.config = config
    }

    // MARK: Export and import

    func exportJSON() throws -> Data { try config.json() }

    func importJSON(_ data: Data) throws {
        config = try HiveConfig(json: data)
        lastOpened = nil
    }

    // MARK: Persistence

    /// Position of the last item opened from the switcher, kept across restarts.
    var lastOpened: Cursor? {
        get { defaults.string(forKey: Key.lastOpenedSlot).flatMap(HiveGrid.slot(forKey:)).map(Cursor.slot) }
        set {
            if case let .slot(slot)? = newValue {
                defaults.set(HiveGrid.key(for: slot), forKey: Key.lastOpenedSlot)
            } else {
                defaults.removeObject(forKey: Key.lastOpenedSlot)
            }
        }
    }

    private func save() {
        if let data = try? config.json() { defaults.set(data, forKey: Key.config) }
        defaults.set(startAtHome, forKey: Key.startAtHome)
        defaults.set(cycleOnRepeat, forKey: Key.cycleOnRepeat)
        defaults.set(showPanel, forKey: Key.showPanel)
        defaults.set(moveMouseToApp, forKey: Key.moveMouseToApp)
        defaults.set(focusWhileMoving, forKey: Key.focusWhileMoving)
        defaults.set(returnHomeDelayMs, forKey: Key.returnHomeDelayMs)
        defaults.set(soundMode.rawValue, forKey: Key.soundMode)
        defaults.set(soundVolume, forKey: Key.soundVolume)
        defaults.set(shortcut.keyCode, forKey: Key.hotKeyCode)
        defaults.set(shortcut.carbonModifiers, forKey: Key.hotKeyModifiers)
        defaults.set(shortcut.keyLabel, forKey: Key.hotKeyLabel)
    }
}
