import Testing
@testable import GridCore

private func at(_ r: Int, _ c: Int) -> Cursor { .slot(Slot(row: r, column: c)) }
private let occupied: Set<Cursor> = [at(0, 0), at(1, 1)]
private func feedback(_ from: Cursor, _ to: Cursor) -> MoveFeedback {
    MoveFeedback(from: from, to: to, isOccupied: occupied.contains)
}

@Test func stayingPutIsAWall() {
    #expect(feedback(at(0, 0), at(0, 0)) == .wall)
    #expect(feedback(.home, .home) == .wall)
}

@Test func arrivingHomeIsHome() {
    #expect(feedback(at(0, 0), .home) == .home)
}

@Test func arrivingAtASlotWithoutAnAppIsEmptySlot() {
    #expect(feedback(at(0, 0), at(0, 1)) == .emptySlot)
    #expect(feedback(.home, at(2, 1)) == .emptySlot)
}

@Test func arrivingAtAnAppIsAStep() {
    #expect(feedback(at(0, 1), at(0, 0)) == .step)
    #expect(feedback(.home, at(1, 1)) == .step)
}

@Test func arrivingAtTheDefaultSlotIsHome() {
    #expect(MoveFeedback(from: at(0, 1), to: at(0, 0), home: at(0, 0), isOccupied: occupied.contains) == .home)
}
