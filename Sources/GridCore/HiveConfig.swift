import Foundation

/// What a slot opens.
public enum SlotItem: Hashable, Codable {
    case app(path: String)
    case url(String)
    case folder(path: String)
    case script(path: String)
    /// A Shortcuts.app shortcut, run by name.
    case shortcut(name: String)
    /// A named row of items, entered with → from its slot.
    case group(name: String, items: [SlotItem])
}

/// One hive the user can switch to: its shape, what each slot opens and the jump keys.
public struct HiveGrid: Equatable, Codable {
    public var name: String
    public var layout: HiveLayout
    public var items: [Slot: SlotItem]
    /// One uppercase letter or digit per slot, unique within the grid.
    public private(set) var jumpKeys: [Slot: String]
    /// Display (screen name) this grid is used on automatically; nil: any.
    public var display: String?

    public init(name: String, layout: HiveLayout = HiveLayout(rows: 3, columns: 4),
                items: [Slot: SlotItem] = [:], jumpKeys: [Slot: String] = [:], display: String? = nil) {
        self.name = name
        self.layout = layout
        self.items = items
        self.jumpKeys = [:]
        self.display = display
        for (slot, key) in jumpKeys { setJumpKey(key, for: slot) }
    }

    /// Gives `slot` the jump `key` (nil removes it), taking the key away from any other slot.
    public mutating func setJumpKey(_ key: String?, for slot: Slot) {
        guard let key = key?.uppercased(), !key.isEmpty else { jumpKeys[slot] = nil; return }
        for (other, otherKey) in jumpKeys where otherKey == key { jumpKeys[other] = nil }
        jumpKeys[slot] = key
    }

    public func slot(forJumpKey key: String) -> Slot? {
        jumpKeys.first { $0.value == key.uppercased() }?.key
    }

    /// Item count of every enabled slot holding a group, for `HiveLayout.move(_:_:groupSizes:)`.
    public var groupSizes: [Slot: Int] {
        var sizes: [Slot: Int] = [:]
        for (slot, item) in items where layout.contains(slot) {
            if case let .group(_, members) = item { sizes[slot] = members.count }
        }
        return sizes
    }

    /// The next filled enabled slot after `cursor` in reading order (row by row, left to right),
    /// wrapping to the first one: the ⌃⇥-style cycle. Home and items inside a group start from their
    /// slot; with no item at all the cursor stays where it is.
    public func nextItem(after cursor: Cursor) -> Cursor {
        let filled = items.keys.filter(layout.contains).sorted { ($0.row, $0.column) < ($1.row, $1.column) }
        guard let first = filled.first else { return cursor }
        let current: Slot
        switch cursor {
        case .home: return .slot(first)
        case let .slot(slot), let .inGroup(slot, _): current = slot
        }
        let next = filled.first { ($0.row, $0.column) > (current.row, current.column) } ?? first
        return .slot(next)
    }

    /// What the cursor is on: an item in an enabled slot or inside a group; nil for home, holes and empty slots.
    public func item(at cursor: Cursor) -> SlotItem? {
        switch cursor {
        case .home: return nil
        case let .slot(slot): return layout.contains(slot) ? items[slot] : nil
        case let .inGroup(slot, index):
            guard case let .group(_, members)? = item(at: .slot(slot)), members.indices.contains(index) else { return nil }
            return members[index]
        }
    }

    // Slots are written as "row,column" keys so the JSON stays readable.
    private enum CodingKeys: String, CodingKey { case name, layout, items, jumpKeys, display }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let items = try c.decodeIfPresent([String: SlotItem].self, forKey: .items) ?? [:]
        let keys = try c.decodeIfPresent([String: String].self, forKey: .jumpKeys) ?? [:]
        self.init(name: try c.decodeIfPresent(String.self, forKey: .name) ?? "Hive",
                  layout: try c.decodeIfPresent(HiveLayout.self, forKey: .layout) ?? HiveLayout(rows: 3, columns: 4),
                  items: Self.slotKeyed(items), jumpKeys: Self.slotKeyed(keys),
                  display: try c.decodeIfPresent(String.self, forKey: .display))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(layout, forKey: .layout)
        try c.encode(Self.stringKeyed(items), forKey: .items)
        try c.encode(Self.stringKeyed(jumpKeys), forKey: .jumpKeys)
        try c.encodeIfPresent(display, forKey: .display)
    }

    public static func key(for slot: Slot) -> String { "\(slot.row),\(slot.column)" }

    public static func slot(forKey key: String) -> Slot? {
        let parts = key.split(separator: ",").compactMap { Int($0) }
        return parts.count == 2 ? Slot(row: parts[0], column: parts[1]) : nil
    }

    private static func slotKeyed<T>(_ dictionary: [String: T]) -> [Slot: T] {
        Dictionary(uniqueKeysWithValues: dictionary.compactMap { key, value in slot(forKey: key).map { ($0, value) } })
    }

    private static func stringKeyed<T>(_ dictionary: [Slot: T]) -> [String: T] {
        Dictionary(uniqueKeysWithValues: dictionary.map { (key(for: $0.key), $0.value) })
    }
}

/// Every grid and which one is in use; also the JSON format for export and import.
public struct HiveConfig: Equatable, Codable {
    public enum ImportError: Error, Equatable { case noGrids }

    public var grids: [HiveGrid]
    public var current: Int

    public init(grids: [HiveGrid], current: Int = 0) {
        self.grids = grids.isEmpty ? [HiveGrid(name: "Hive")] : grids
        self.current = min(max(current, 0), self.grids.count - 1)
    }

    /// Reads exported JSON; a file without grids is rejected rather than wiping the user's hive.
    public init(json: Data) throws {
        let decoded = try JSONDecoder().decode(Self.self, from: json)
        guard !decoded.grids.isEmpty else { throw ImportError.noGrids }
        self = decoded
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let grids = try c.decode([HiveGrid].self, forKey: .grids)
        if grids.isEmpty { throw ImportError.noGrids }
        self.init(grids: grids, current: try c.decodeIfPresent(Int.self, forKey: .current) ?? 0)
    }

    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// The grid bound to `display`, otherwise the current one.
    public func gridIndex(forDisplay display: String?) -> Int {
        guard let display else { return current }
        return grids.firstIndex { $0.display == display } ?? current
    }

    public var nextGridIndex: Int { (current + 1) % grids.count }
}
