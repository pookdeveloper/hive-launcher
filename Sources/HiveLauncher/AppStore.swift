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
        static let columnsPerSide = "hiveColumnsPerSide"
        static let disabledSlots = "hiveDisabledSlots"
        static let homeRow = "hiveHomeRow" // -1 or missing: centre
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
    @Published private(set) var slots: [Slot: LaunchableApp] { didSet { save() } }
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
        let perSide = defaults.integer(forKey: Key.columnsPerSide)
        let disabled = Set((defaults.stringArray(forKey: Key.disabledSlots) ?? []).compactMap(Self.decode))
        let homeRow = (defaults.object(forKey: Key.homeRow) as? Int).flatMap { $0 >= 0 ? $0 : nil }
        layout = HiveLayout(rows: rows > 0 ? rows : 3, columnsPerSide: perSide > 0 ? perSide : 2,
                            disabled: disabled, homeRow: homeRow)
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

        var loaded: [Slot: LaunchableApp] = [:]
        for (key, path) in defaults.dictionary(forKey: Key.slots) as? [String: String] ?? [:] {
            guard let slot = Self.decode(key), FileManager.default.fileExists(atPath: path) else { continue }
            loaded[slot] = LaunchableApp(url: URL(fileURLWithPath: path))
        }
        slots = loaded
    }

    /// The app was called GridLauncher (bundle id local.gridlauncher) before; carry its settings over once.
    private static func migrateLegacySettings(into defaults: UserDefaults) {
        guard defaults.object(forKey: Key.rows) == nil,
              let legacy = defaults.persistentDomain(forName: "local.gridlauncher") else { return }
        for (key, value) in legacy { defaults.set(value, forKey: key) }
    }

    /// Slot of the last app opened from the switcher, kept across restarts.
    var lastOpenedSlot: Slot? {
        get { defaults.string(forKey: Key.lastOpenedSlot).flatMap(Self.decode) }
        set { defaults.set(newValue.map(Self.encode), forKey: Key.lastOpenedSlot) }
    }

    private static func encode(_ slot: Slot) -> String { "\(slot.row),\(slot.column)" }

    private static func decode(_ key: String) -> Slot? {
        let parts = key.split(separator: ",").compactMap { Int($0) }
        return parts.count == 2 ? Slot(row: parts[0], column: parts[1]) : nil
    }

    var hasVisibleApps: Bool { slots.keys.contains(where: layout.contains) }

    func app(at slot: Slot) -> LaunchableApp? {
        layout.contains(slot) ? slots[slot] : nil
    }

    func assign(_ url: URL?, to slot: Slot) {
        slots[slot] = url.map(LaunchableApp.init)
    }

    private func save() {
        defaults.set(layout.rows, forKey: Key.rows)
        defaults.set(layout.columnsPerSide, forKey: Key.columnsPerSide)
        defaults.set(layout.disabled.map(Self.encode), forKey: Key.disabledSlots)
        defaults.set(layout.homeRow ?? -1, forKey: Key.homeRow)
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
        let encoded = Dictionary(uniqueKeysWithValues: slots.map { (Self.encode($0.key), $0.value.url.path) })
        defaults.set(encoded, forKey: Key.slots)
    }
}
