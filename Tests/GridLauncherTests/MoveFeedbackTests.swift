import Testing
@testable import GridCore

private func at(_ r: Int, _ c: Int) -> Cursor { .slot(Slot(row: r, column: c)) }
private let occupied: Set<Slot> = [Slot(row: 0, column: 0)]
private func feedback(_ from: Cursor, _ to: Cursor) -> MoveFeedback {
    MoveFeedback(from: from, to: to, isOccupied: occupied.contains)
}

@Test func stayingPutIsAWall() {
    #expect(feedback(at(0, 0), at(0, 0)) == .wall)
    #expect(feedback(.home, .home) == .wall)
}

@Test func arrivingHomeIsHome() {
    #expect(feedback(.aisle(0), .home) == .home)
    #expect(feedback(at(0, 0), .home) == .home)
}

@Test func arrivingAtASlotWithoutAnAppIsEmptySlot() {
    #expect(feedback(at(0, 0), at(0, 1)) == .emptySlot)
}

@Test func arrivingAtAnAppOrAnAisleStopIsAStep() {
    #expect(feedback(at(0, 1), at(0, 0)) == .step)
    #expect(feedback(.home, .aisle(0)) == .step)
}
