public enum Direction {
    case left, right, up, down
}

/// A fixed position in the hive, counted from the top-left slot.
public struct Slot: Hashable, Codable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

/// Where the selection is: the red home dot, a slot, or an item inside the group held by a slot.
public enum Cursor: Hashable {
    case home
    case slot(Slot)
    case inGroup(Slot, Int)
}

/// Where home sits, in half slots from the top-left corner of the hive. An even coordinate is a gap
/// line between slots (or an outer edge), an odd one the middle of a slot: (4, 4) is a corner where
/// four slots meet, (3, 2) the gap right under the middle of slot (0, 1), (3, 1) on top of slot (0, 1).
public struct HomePoint: Hashable, Codable {
    public let x: Int
    public let y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

/// A grid of slots with the red home dot anywhere on it: at a corner where four slots meet, between
/// two neighbouring slots, on an outer edge, or on top of a slot, which makes that slot the default.
/// The dot takes no room, so slots can sit right above, below or beside it. Disabled slots are holes that keep their place but are skipped
/// when moving. Edges are walls: there is no wrap-around, so every app keeps a stable spatial position.
public struct HiveLayout: Equatable, Codable {
    public let rows: Int
    public let columns: Int
    public let disabled: Set<Slot>
    /// Point chosen by the user for home; nil keeps it at the centre.
    public let placedHome: HomePoint?

    public init(rows: Int, columns: Int, disabled: Set<Slot> = [], placedHome: HomePoint? = nil) {
        self.rows = max(1, rows)
        self.columns = max(1, columns)
        self.disabled = disabled
        self.placedHome = placedHome
    }

    /// Where home is drawn and moves start from. A placement that no longer fits falls back to the centre:
    /// horizontally the middle of the hive, vertically the gap line nearest the middle (rounding up).
    public var home: HomePoint {
        if let placedHome, canPlaceHome(at: placedHome) { return placedHome }
        return HomePoint(x: columns, y: 2 * (rows / 2))
    }

    /// Home can sit anywhere inside the hive or on its outer edges.
    public func canPlaceHome(at point: HomePoint) -> Bool {
        (0...2 * columns).contains(point.x) && (0...2 * rows).contains(point.y)
    }

    /// The slot home sits on top of, if any (enabled or not).
    public var homeSlot: Slot? {
        let home = home
        guard home.x % 2 == 1, home.y % 2 == 1 else { return nil }
        return Slot(row: home.y / 2, column: home.x / 2)
    }

    /// Where the cursor goes when it goes home: the enabled slot under the red dot (the default app),
    /// otherwise the dot itself.
    public var homeCursor: Cursor {
        if let homeSlot, contains(homeSlot) { return .slot(homeSlot) }
        return .home
    }

    /// Same hive with home moved to `point` (nil: centre). A point outside the hive is ignored.
    public func placingHome(at point: HomePoint?) -> HiveLayout {
        guard point.map(canPlaceHome) ?? true else { return self }
        return HiveLayout(rows: rows, columns: columns, disabled: disabled, placedHome: point)
    }

    /// Rows worth drawing: from the first to the last row with an enabled slot, grown to keep home
    /// on the edge or inside. With no enabled slot, every row.
    public var visibleRows: ClosedRange<Int> {
        span(of: enabledSlots.map(\.row), count: rows, home: home.y)
    }

    /// Columns worth drawing, like `visibleRows`.
    public var visibleColumns: ClosedRange<Int> {
        span(of: enabledSlots.map(\.column), count: columns, home: home.x)
    }

    private var enabledSlots: [Slot] {
        (0..<rows).flatMap { row in (0..<columns).map { Slot(row: row, column: $0) } }.filter(contains)
    }

    private func span(of indices: [Int], count: Int, home: Int) -> ClosedRange<Int> {
        guard var first = indices.min(), var last = indices.max() else { return 0...count - 1 }
        if home % 2 == 1 {
            first = min(first, home / 2)
            last = max(last, home / 2)
        } else {
            let line = home / 2 // gap line before index `line`; must lie within first...last + 1
            if line < first { first = line }
            if line > last + 1 { last = line - 1 }
        }
        return first...last
    }

    /// Whether `slot` is an enabled slot inside the hive.
    public func contains(_ slot: Slot) -> Bool {
        isInBounds(slot) && !disabled.contains(slot)
    }

    public func isInBounds(_ slot: Slot) -> Bool {
        (0..<rows).contains(slot.row) && (0..<columns).contains(slot.column)
    }

    /// Whether an app can be placed at `cursor`: any enabled slot, never home.
    public func canHoldApp(_ cursor: Cursor) -> Bool {
        if case let .slot(slot) = cursor { return contains(slot) }
        return false
    }

    /// Same size, with `slot` switched on or off.
    public func toggling(_ slot: Slot) -> HiveLayout {
        var disabled = disabled
        if disabled.remove(slot) == nil { disabled.insert(slot) }
        return HiveLayout(rows: rows, columns: columns, disabled: disabled, placedHome: placedHome)
    }

    /// Same holes and home placement, new size.
    public func resized(rows: Int, columns: Int) -> HiveLayout {
        HiveLayout(rows: rows, columns: columns, disabled: disabled, placedHome: placedHome)
    }

    /// Missing keys take their defaults, and sizes are clamped like in `init`.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(rows: try c.decode(Int.self, forKey: .rows),
                  columns: try c.decode(Int.self, forKey: .columns),
                  disabled: try c.decodeIfPresent(Set<Slot>.self, forKey: .disabled) ?? [],
                  placedHome: try c.decodeIfPresent(HomePoint.self, forKey: .placedHome))
    }

    /// Like `move(_:_:)`, with groups: `groupSizes` gives the item count of each slot holding a group.
    /// → on a group slot enters its row of items; ← from the first item leaves it; up and down are walls inside.
    public func move(_ cursor: Cursor, _ direction: Direction, groupSizes: [Slot: Int]) -> Cursor {
        switch cursor {
        case let .inGroup(group, index):
            guard contains(group), let count = groupSizes[group], count > 0 else { return move(.home, direction) }
            let index = min(index, count - 1)
            switch direction {
            case .left: return index == 0 ? .slot(group) : .inGroup(group, index - 1)
            case .right: return .inGroup(group, min(index + 1, count - 1))
            case .up, .down: return .inGroup(group, index)
            }
        case let .slot(slot) where direction == .right && contains(slot) && (groupSizes[slot] ?? 0) > 0:
            return .inGroup(slot, 0)
        default:
            return move(cursor, direction)
        }
    }

    public func move(_ cursor: Cursor, _ direction: Direction) -> Cursor {
        guard case let .slot(slot) = cursor, contains(slot) else {
            // Home, or a position that no longer exists: start from the default slot when there is one.
            if case let .slot(slot) = homeCursor { return firstEnabled(after: slot, direction) ?? homeCursor }
            return moveFromHome(direction)
        }
        return firstEnabled(after: slot, direction) ?? cursor
    }

    /// Up and down enter the slot straight above or below home (the left one when home is on a
    /// vertical gap); left and right enter the slot beside it (in the row above when home is on a
    /// horizontal gap, the row below on the top edge). Holes are skipped.
    private func moveFromHome(_ direction: Direction) -> Cursor {
        let home = home
        // Row for sideways moves and column for vertical moves.
        let sideRow = home.y % 2 == 1 ? home.y / 2 : (home.y > 0 ? home.y / 2 - 1 : 0)
        let upDownColumn = home.x % 2 == 1 ? home.x / 2 : (home.x > 0 ? home.x / 2 - 1 : 0)
        let start: Slot
        switch direction {
        case .left: start = Slot(row: sideRow, column: (home.x + 1) / 2 - 1 - home.x % 2)
        case .right: start = Slot(row: sideRow, column: home.x / 2 + home.x % 2)
        case .up: start = Slot(row: (home.y + 1) / 2 - 1 - home.y % 2, column: upDownColumn)
        case .down: start = Slot(row: home.y / 2 + home.y % 2, column: upDownColumn)
        }
        guard isInBounds(start) else { return .home }
        if contains(start) { return .slot(start) }
        return firstEnabled(after: start, direction) ?? .home
    }

    /// The first enabled slot beyond `slot` in `direction`, or nil when only holes and a wall lie ahead.
    private func firstEnabled(after slot: Slot, _ direction: Direction) -> Cursor? {
        var current = slot
        while let next = step(current, direction) {
            if contains(next) { return .slot(next) }
            current = next
        }
        return nil
    }

    /// A single grid step ignoring holes; nil at a wall.
    private func step(_ slot: Slot, _ direction: Direction) -> Slot? {
        let next: Slot
        switch direction {
        case .left: next = Slot(row: slot.row, column: slot.column - 1)
        case .right: next = Slot(row: slot.row, column: slot.column + 1)
        case .up: next = Slot(row: slot.row - 1, column: slot.column)
        case .down: next = Slot(row: slot.row + 1, column: slot.column)
        }
        return isInBounds(next) ? next : nil
    }
}
