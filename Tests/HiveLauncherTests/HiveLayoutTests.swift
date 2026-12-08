import Testing
@testable import GridCore

private func at(_ r: Int, _ c: Int) -> Cursor { .slot(Slot(row: r, column: c)) }

// Odd rows: home sits ON the middle row of the aisle.
//  (0,0) (0,1)  a0  (0,2) (0,3)
//  (1,0) (1,1)  H   (1,2) (1,3)
//  (2,0) (2,1)  a2  (2,2) (2,3)
private let odd = HiveLayout(rows: 3, columnsPerSide: 2, aisleSlots: [0, 2])

// Even rows: home sits BETWEEN the two middle rows.
//  (0,0) (0,1) (0,2)  a0  (0,3) (0,4) (0,5)
//  (1,0) (1,1) (1,2)  a1  (1,3) (1,4) (1,5)
//                     H
//  (2,0) (2,1) (2,2)  a2  (2,3) (2,4) (2,5)
//  (3,0) (3,1) (3,2)  a3  (3,3) (3,4) (3,5)
private let even = HiveLayout(rows: 4, columnsPerSide: 3, aisleSlots: [0, 1, 2, 3])

@Test func oddRows_leavingHomeSidewaysEntersTheMiddleRow() {
    #expect(odd.move(.home, .left) == at(1, 1))
    #expect(odd.move(.home, .right) == at(1, 2))
}

@Test func oddRows_verticalMovesFromHomeWalkTheAisle() {
    #expect(odd.move(.home, .up) == .aisle(0))
    #expect(odd.move(.aisle(0), .down) == .home)
    #expect(odd.move(.aisle(0), .up) == .aisle(0))
}

@Test func evenRows_upThenLeftReachesTheUpperLeftApp() {
    let up = even.move(.home, .up)
    #expect(up == .aisle(1))
    #expect(even.move(up, .left) == at(1, 2))
    #expect(even.move(.aisle(1), .right) == at(1, 3))
}

@Test func evenRows_homeIsBetweenTheMiddleRows() {
    #expect(even.move(.home, .down) == .aisle(2))
    #expect(even.move(.aisle(1), .down) == .home)
    #expect(even.move(.aisle(2), .up) == .home)
}

@Test func evenRows_sidewaysFromHomeGoesToTheNearestUpperRow() {
    #expect(even.move(.home, .left) == at(1, 2))
    #expect(even.move(.home, .right) == at(1, 3))
}

// Home placed by the user on row 0 of the aisle.
private let topHome = HiveLayout(rows: 4, columnsPerSide: 3, homeRow: 0, aisleSlots: [1, 2, 3])

@Test func placedHomeSitsOnItsRow() {
    #expect(!topHome.homeIsBetweenRows)
    #expect(topHome.move(.home, .right) == at(0, 3))
    #expect(topHome.move(.home, .down) == .aisle(1))
    #expect(topHome.move(.aisle(1), .up) == .home)
    #expect(topHome.move(at(0, 2), .right) == .home)
}

@Test func placementOutsideTheHiveFallsBackToCentre() {
    let shrunk = topHome.resized(rows: 4, columnsPerSide: 3).placingHome(at: 9)
    #expect(shrunk.homeIsBetweenRows)
}

@Test func crossingTheGapStopsInTheAisle() {
    #expect(odd.move(at(1, 1), .right) == .home)
    #expect(odd.move(at(1, 2), .left) == .home)
    #expect(odd.move(at(0, 1), .right) == .aisle(0))
    #expect(odd.move(.aisle(0), .right) == at(0, 2))
}

@Test func edgesAreWalls() {
    #expect(odd.move(at(0, 0), .left) == at(0, 0))
    #expect(odd.move(at(0, 3), .right) == at(0, 3))
    #expect(odd.move(at(0, 3), .up) == at(0, 3))
    #expect(odd.move(at(2, 0), .down) == at(2, 0))
    #expect(even.move(.aisle(3), .down) == .aisle(3))
}

@Test func verticalMovesStayInTheColumn() {
    #expect(odd.move(at(0, 2), .down) == at(1, 2))
    #expect(odd.move(at(2, 1), .up) == at(1, 1))
}

@Test func cursorOutsideAShrunkLayoutRestartsFromHome() {
    #expect(odd.move(at(5, 5), .right) == at(1, 2))
    #expect(odd.move(.aisle(9), .left) == at(1, 1))
}

// Disabled slots are holes: never selected, skipped over in the direction of travel.
//  (0,0)  ··   a0  (0,2) (0,3)
//  (1,0) (1,1)  H   ··   (1,3)
//  (2,0) (2,1)  a2  (2,2)  ··
private let holes = HiveLayout(
    rows: 3, columnsPerSide: 2,
    disabled: [Slot(row: 0, column: 1), Slot(row: 1, column: 2), Slot(row: 2, column: 3)],
    aisleSlots: [0, 2]
)

@Test func disabledSlotsAreNotPartOfTheHive() {
    #expect(!holes.contains(Slot(row: 0, column: 1)))
    #expect(holes.contains(Slot(row: 0, column: 0)))
}

@Test func movesSkipOverHoles() {
    #expect(holes.move(.home, .right) == at(1, 3))
    #expect(holes.move(.aisle(0), .left) == at(0, 0))
    #expect(holes.move(at(2, 2), .up) == at(0, 2))
}

@Test func moveIntoOnlyHolesStaysPut() {
    #expect(holes.move(at(2, 2), .right) == at(2, 2))
    #expect(holes.move(at(1, 3), .up) == at(0, 3))
}

@Test func aDisabledCursorRestartsFromHome() {
    #expect(holes.move(at(0, 1), .left) == at(1, 1))
}

// Aisle slots: off (holes) until the user switches them on.
//  (0,0) (0,1)  ··  (0,2) (0,3)
//  (1,0) (1,1)  H   (1,2) (1,3)
//  (2,0) (2,1)  ··  (2,2) (2,3)
private let plain = HiveLayout(rows: 3, columnsPerSide: 2)

@Test func aisleSlotsAreOffByDefault() {
    #expect(plain.move(.home, .up) == .home)
    #expect(plain.move(.home, .down) == .home)
    #expect(plain.move(at(1, 1), .right) == .home)
}

@Test func crossingASwitchedOffAisleSlotReachesTheOtherBlock() {
    #expect(plain.move(at(0, 1), .right) == at(0, 2))
    #expect(plain.move(at(2, 2), .left) == at(2, 1))
}

@Test func crossingIntoOnlyHolesStaysPut() {
    let oneSided = HiveLayout(rows: 3, columnsPerSide: 1, disabled: [Slot(row: 0, column: 1)])
    #expect(oneSided.move(at(0, 0), .right) == at(0, 0))
}

@Test func verticalMovesSkipSwitchedOffAisleSlots() {
    let sparse = HiveLayout(rows: 5, columnsPerSide: 1, aisleSlots: [0])
    #expect(sparse.move(.home, .up) == .aisle(0))
    #expect(sparse.move(.aisle(0), .down) == .home)
    #expect(sparse.move(.home, .down) == .home)
}

@Test func onlySwitchedOnAisleSlotsAndSlotsCanHoldAnApp() {
    #expect(odd.canHoldApp(.aisle(0)))
    #expect(odd.canHoldApp(at(0, 0)))
    #expect(!odd.canHoldApp(.home))
    #expect(!plain.canHoldApp(.aisle(0)))
    #expect(!holes.canHoldApp(at(0, 1)))
}

@Test func homeRowHasNoAisleSlot() {
    let onHomeRow = HiveLayout(rows: 3, columnsPerSide: 2, aisleSlots: [1])
    #expect(!onHomeRow.canHoldApp(.aisle(1)))
    #expect(onHomeRow.move(.home, .up) == .home)
}

@Test func aisleSlotsToggleAndSurviveResizingAndHomePlacement() {
    let on = plain.togglingAisle(0)
    #expect(on.canHoldApp(.aisle(0)))
    #expect(!on.togglingAisle(0).canHoldApp(.aisle(0)))
    #expect(on.resized(rows: 5, columnsPerSide: 3).canHoldApp(.aisle(0)))
    #expect(on.placingHome(at: 2).canHoldApp(.aisle(0)))
}

@Test func aSwitchedOffAisleCursorRestartsFromHome() {
    #expect(plain.move(.aisle(0), .left) == at(1, 1))
}
