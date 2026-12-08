public enum Direction {
    case left, right, up, down
}

/// A fixed position in the hive. Columns `0..<columnsPerSide` are the left block,
/// `columnsPerSide..<2*columnsPerSide` the right block.
public struct Slot: Hashable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

/// Where the selection is: the red home dot, an aisle slot, or a slot in one of the blocks.
public enum Cursor: Hashable {
    case home
    case aisle(Int)
    case slot(Slot)
}

/// Two blocks of slots separated by a central aisle. The red home dot sits at the exact
/// centre: on the middle row when rows are odd, between the two middle rows when even.
/// Disabled slots are holes that keep their place but are skipped when moving.
/// The aisle has one slot per row (except home's row); aisle slots are holes until switched on.
/// Edges are walls: there is no wrap-around, so every app keeps a stable spatial position.
public struct HiveLayout: Equatable {
    public let rows: Int
    public let columnsPerSide: Int
    public let disabled: Set<Slot>
    /// Aisle row chosen by the user for home; nil keeps it at the centre.
    public let homeRow: Int?
    /// Rows whose aisle slot is switched on.
    public let aisleSlots: Set<Int>

    public init(rows: Int, columnsPerSide: Int, disabled: Set<Slot> = [], homeRow: Int? = nil,
                aisleSlots: Set<Int> = []) {
        self.rows = max(1, rows)
        self.columnsPerSide = max(1, columnsPerSide)
        self.disabled = disabled
        self.homeRow = homeRow
        self.aisleSlots = aisleSlots
    }

    public var columns: Int { columnsPerSide * 2 }

    /// Row home sits on, or nil when it sits between the two middle rows.
    /// A placement outside the hive falls back to the centre.
    public var homeOnRow: Int? {
        if let homeRow, (0..<rows).contains(homeRow) { return homeRow }
        return rows % 2 == 1 ? (rows - 1) / 2 : nil
    }

    public var homeIsBetweenRows: Bool { homeOnRow == nil }

    /// Same hive with home moved to `row` (nil: centre).
    public func placingHome(at row: Int?) -> HiveLayout {
        HiveLayout(rows: rows, columnsPerSide: columnsPerSide, disabled: disabled, homeRow: row, aisleSlots: aisleSlots)
    }

    /// Whether `slot` is an enabled slot inside the hive.
    public func contains(_ slot: Slot) -> Bool {
        isInBounds(slot) && !disabled.contains(slot)
    }

    public func isInBounds(_ slot: Slot) -> Bool {
        (0..<rows).contains(slot.row) && (0..<columns).contains(slot.column)
    }

    /// Whether the aisle slot on `row` is switched on (home's row never has one).
    public func hasAisleSlot(_ row: Int) -> Bool {
        (0..<rows).contains(row) && row != homeOnRow && aisleSlots.contains(row)
    }

    /// Whether an app can be placed at `cursor`: an enabled slot or a switched-on aisle slot.
    public func canHoldApp(_ cursor: Cursor) -> Bool {
        switch cursor {
        case .home: return false
        case let .aisle(row): return hasAisleSlot(row)
        case let .slot(slot): return contains(slot)
        }
    }

    /// Same size, with `slot` switched on or off.
    public func toggling(_ slot: Slot) -> HiveLayout {
        var disabled = disabled
        if disabled.remove(slot) == nil { disabled.insert(slot) }
        return HiveLayout(rows: rows, columnsPerSide: columnsPerSide, disabled: disabled, homeRow: homeRow, aisleSlots: aisleSlots)
    }

    /// Same hive, with the aisle slot on `row` switched on or off.
    public func togglingAisle(_ row: Int) -> HiveLayout {
        var aisleSlots = aisleSlots
        if aisleSlots.remove(row) == nil { aisleSlots.insert(row) }
        return HiveLayout(rows: rows, columnsPerSide: columnsPerSide, disabled: disabled, homeRow: homeRow, aisleSlots: aisleSlots)
    }

    /// Same holes, aisle slots and home placement, new size.
    public func resized(rows: Int, columnsPerSide: Int) -> HiveLayout {
        HiveLayout(rows: rows, columnsPerSide: columnsPerSide, disabled: disabled, homeRow: homeRow, aisleSlots: aisleSlots)
    }

    public func move(_ cursor: Cursor, _ direction: Direction) -> Cursor {
        let cursor = normalized(cursor)
        switch cursor {
        case let .slot(slot):
            return move(slot, direction)
        case .home, .aisle:
            switch direction {
            case .up, .down:
                let stops = aisleStops
                let index = stops.firstIndex(of: cursor) ?? 0
                let next = index + (direction == .up ? -1 : 1)
                return stops.indices.contains(next) ? stops[next] : cursor
            case .left, .right:
                guard let row = aisleRow(of: cursor) else { return cursor }
                return firstEnabled(from: entry(row: row, direction), direction) ?? cursor
            }
        }
    }

    /// One step from a slot, then keep going over holes (switched-off aisle slots included);
    /// a wall behind the holes means stay put.
    private func move(_ slot: Slot, _ direction: Direction) -> Cursor {
        var current = slot
        while true {
            var next = step(current, direction)
            if case let .aisle(row) = next, !hasAisleSlot(row) {
                next = .slot(entry(row: row, direction)) // switched-off aisle slot: cross to the other block
            }
            guard case let .slot(nextSlot) = next else { return next } // reached home or an aisle slot
            if nextSlot == current { return .slot(slot) }              // wall
            if contains(nextSlot) { return next }
            current = nextSlot                                          // hole: keep going
        }
    }

    /// First slot of the block entered when leaving the aisle on `row` towards `direction`.
    private func entry(row: Int, _ direction: Direction) -> Slot {
        Slot(row: row, column: direction == .left ? columnsPerSide - 1 : columnsPerSide)
    }

    /// `start` if enabled, otherwise the first enabled slot beyond it in `direction`.
    private func firstEnabled(from start: Slot, _ direction: Direction) -> Cursor? {
        if contains(start) { return .slot(start) }
        let next = move(start, direction)
        return next == .slot(start) ? nil : next
    }

    /// A single grid step ignoring holes.
    private func step(_ slot: Slot, _ direction: Direction) -> Cursor {
        let r = slot.row, c = slot.column
        switch direction {
        case .left:
            if c == columnsPerSide { return aisle(r) }
            return .slot(Slot(row: r, column: max(c - 1, 0)))
        case .right:
            if c == columnsPerSide - 1 { return aisle(r) }
            return .slot(Slot(row: r, column: min(c + 1, columns - 1)))
        case .up:
            return .slot(Slot(row: max(r - 1, 0), column: c))
        case .down:
            return .slot(Slot(row: min(r + 1, rows - 1), column: c))
        }
    }

    /// The aisle position level with `row`; on home's row it is home itself.
    private func aisle(_ row: Int) -> Cursor {
        row == homeOnRow ? .home : .aisle(row)
    }

    /// Home and the switched-on aisle slots, from top to bottom.
    private var aisleStops: [Cursor] {
        var stops: [Cursor] = []
        for row in 0..<rows {
            if homeIsBetweenRows, row == rows / 2 { stops.append(.home) }
            if row == homeOnRow {
                stops.append(.home)
            } else if hasAisleSlot(row) {
                stops.append(.aisle(row))
            }
        }
        return stops
    }

    /// Row a sideways move leaves from. Home between rows leaves towards the nearest upper row.
    private func aisleRow(of cursor: Cursor) -> Int? {
        switch cursor {
        case let .aisle(row): return row
        case .home: return homeOnRow ?? rows / 2 - 1
        case .slot: return nil
        }
    }

    /// Positions that no longer exist (hive shrank, slot switched off) fall back to home.
    private func normalized(_ cursor: Cursor) -> Cursor {
        switch cursor {
        case .home: return .home
        case let .aisle(row): return hasAisleSlot(row) ? cursor : .home
        case let .slot(slot): return contains(slot) ? cursor : .home
        }
    }
}
