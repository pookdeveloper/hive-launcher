/// What a single move felt like, so it can be heard in blind mode.
public enum MoveFeedback: Equatable {
    case step
    case wall
    case home
    case emptySlot

    /// One feedback per move, by priority: wall, home, empty slot, otherwise a plain step.
    /// `home` is where the cursor goes home: the red dot, or the default slot under it.
    public init(from: Cursor, to: Cursor, home: Cursor = .home, isOccupied: (Cursor) -> Bool) {
        if from == to {
            self = .wall
        } else if to == home {
            self = .home
        } else if !isOccupied(to) {
            self = .emptySlot
        } else {
            self = .step
        }
    }
}
