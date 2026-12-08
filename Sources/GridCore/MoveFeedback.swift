/// What a single move felt like, so it can be heard in blind mode.
public enum MoveFeedback: Equatable {
    case step
    case wall
    case home
    case emptySlot

    /// One feedback per move, by priority: wall, home, empty slot, otherwise a plain step.
    public init(from: Cursor, to: Cursor, isOccupied: (Slot) -> Bool) {
        if from == to {
            self = .wall
        } else if to == .home {
            self = .home
        } else if case let .slot(slot) = to, !isOccupied(slot) {
            self = .emptySlot
        } else {
            self = .step
        }
    }
}
