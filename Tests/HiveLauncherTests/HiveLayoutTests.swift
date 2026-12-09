import Testing
@testable import GridCore

private func at(_ r: Int, _ c: Int) -> Cursor { .slot(Slot(row: r, column: c)) }

// Home points are counted in half slots: even x/y sit on a gap line, odd x/y on a slot's middle.
// Even size: home sits where the corners of the four middle slots meet (x 4, y 4).
//  (0,0) (0,1) (0,2) (0,3)
//  (1,0) (1,1) (1,2) (1,3)
//              H
//  (2,0) (2,1) (2,2) (2,3)
//  (3,0) (3,1) (3,2) (3,3)
private let even = HiveLayout(rows: 4, columns: 4)

@Test func evenHiveCentresHomeOnACorner() {
    #expect(even.home == HomePoint(x: 4, y: 4))
}

@Test func sidewaysFromACornerGoesToTheUpperRow() {
    #expect(even.move(.home, .left) == at(1, 1))
    #expect(even.move(.home, .right) == at(1, 2))
}

@Test func verticalFromACornerGoesToTheLeftColumn() {
    #expect(even.move(.home, .up) == at(1, 1))
    #expect(even.move(.home, .down) == at(2, 1))
}

// Odd width, as drawn by the user: home right under the middle slot, between the two rows.
//  (0,0) (0,1) (0,2)
//          H
//  (1,0) (1,1) (1,2)
private let underBox = HiveLayout(rows: 2, columns: 3)

@Test func oddWidthCentresHomeUnderTheMiddleSlot() {
    #expect(underBox.home == HomePoint(x: 3, y: 2))
}

@Test func homeUnderASlotGoesStraightUpAndDown() {
    #expect(underBox.move(.home, .up) == at(0, 1))
    #expect(underBox.move(.home, .down) == at(1, 1))
}

@Test func homeUnderASlotGoesSidewaysIntoTheUpperRow() {
    #expect(underBox.move(.home, .left) == at(0, 0))
    #expect(underBox.move(.home, .right) == at(0, 2))
}

// Home between two slots of the same row.
@Test func homeBetweenTwoSlotsOfARow() {
    let between = even.placingHome(at: HomePoint(x: 2, y: 5))
    #expect(between.home == HomePoint(x: 2, y: 5))
    #expect(between.move(.home, .left) == at(2, 0))
    #expect(between.move(.home, .right) == at(2, 1))
    #expect(between.move(.home, .up) == at(1, 0))
    #expect(between.move(.home, .down) == at(3, 0))
}

@Test func homeOnTheTopEdgeAboveASlot() {
    let top = underBox.placingHome(at: HomePoint(x: 5, y: 0))
    #expect(top.move(.home, .up) == .home)
    #expect(top.move(.home, .down) == at(0, 2))
    #expect(top.move(.home, .left) == at(0, 1))
    #expect(top.move(.home, .right) == .home)
}

@Test func homeOnTheLeftEdge() {
    let left = even.placingHome(at: HomePoint(x: 0, y: 3))
    #expect(left.move(.home, .left) == .home)
    #expect(left.move(.home, .right) == at(1, 0))
    #expect(left.move(.home, .up) == at(0, 0))
    #expect(left.move(.home, .down) == at(2, 0))
}

@Test func homeOnTheBottomEdgeCannotGoDown() {
    let bottom = even.placingHome(at: HomePoint(x: 4, y: 8))
    #expect(bottom.move(.home, .down) == .home)
    #expect(bottom.move(.home, .up) == at(3, 1))
    #expect(bottom.move(.home, .right) == at(3, 2))
}

@Test func homeCanSitAnywhereInsideTheHive() {
    #expect(even.canPlaceHome(at: HomePoint(x: 1, y: 1)))
    #expect(even.canPlaceHome(at: HomePoint(x: 1, y: 0)))
    #expect(even.canPlaceHome(at: HomePoint(x: 8, y: 8)))
    #expect(!even.canPlaceHome(at: HomePoint(x: 9, y: 0)))
    #expect(even.placingHome(at: HomePoint(x: 9, y: 0)).home == HomePoint(x: 4, y: 4))
}

// Home on top of a slot makes that slot the default: the cursor starts and returns there.
@Test func homeInAGapIsItsOwnCursor() {
    #expect(even.homeCursor == .home)
}

@Test func homeOnASlotMakesThatSlotTheDefault() {
    let onSlot = even.placingHome(at: HomePoint(x: 3, y: 5))
    #expect(onSlot.homeCursor == at(2, 1))
    #expect(onSlot.homeSlot == Slot(row: 2, column: 1))
}

@Test func movingFromHomeOnASlotMovesFromThatSlot() {
    let onSlot = even.placingHome(at: HomePoint(x: 3, y: 5))
    #expect(onSlot.move(.home, .right) == at(2, 2))
    #expect(onSlot.move(.home, .up) == at(1, 1))
    #expect(onSlot.move(.home, .left) == at(2, 0))
}

@Test func homeOnAHoleIsStillHome() {
    let onHole = holes.placingHome(at: HomePoint(x: 3, y: 1))
    #expect(onHole.homeCursor == .home)
    #expect(onHole.move(.home, .left) == at(0, 0))
}

@Test func placementOutsideAShrunkHiveFallsBackToCentre() {
    let shrunk = even.placingHome(at: HomePoint(x: 4, y: 8)).resized(rows: 2, columns: 3)
    #expect(shrunk.home == HomePoint(x: 3, y: 2))
}

@Test func slotsAroundHomeAreOrdinarySlots() {
    #expect(underBox.canHoldApp(at(0, 1)))
    #expect(underBox.canHoldApp(at(1, 1)))
    #expect(!underBox.canHoldApp(.home))
}

@Test func movesBetweenSlotsCrossHomeFreely() {
    #expect(even.move(at(1, 1), .right) == at(1, 2))
    #expect(even.move(at(1, 2), .down) == at(2, 2))
}

@Test func edgesAreWalls() {
    #expect(even.move(at(0, 0), .left) == at(0, 0))
    #expect(even.move(at(0, 3), .right) == at(0, 3))
    #expect(even.move(at(0, 3), .up) == at(0, 3))
    #expect(even.move(at(3, 0), .down) == at(3, 0))
}

@Test func oddRowsPutHomeAboveTheMiddleRow() {
    let odd = HiveLayout(rows: 3, columns: 4)
    #expect(odd.home == HomePoint(x: 4, y: 2))
    #expect(odd.move(.home, .down) == at(1, 1))
}

@Test func cursorOutsideAShrunkLayoutRestartsFromHome() {
    #expect(even.move(at(9, 9), .right) == at(1, 2))
}

// Disabled slots are holes: never selected, skipped over in the direction of travel.
//  (0,0)  ··  (0,2) (0,3)
//              H
//  (1,0) (1,1)  ··  (1,3)
//  (2,0) (2,1) (2,2)  ··
private let holes = HiveLayout(
    rows: 3, columns: 4,
    disabled: [Slot(row: 0, column: 1), Slot(row: 1, column: 2), Slot(row: 2, column: 3)]
)

@Test func disabledSlotsAreNotPartOfTheHive() {
    #expect(!holes.contains(Slot(row: 0, column: 1)))
    #expect(holes.contains(Slot(row: 0, column: 0)))
    #expect(!holes.canHoldApp(at(0, 1)))
}

@Test func movesFromHomeSkipOverHoles() {
    #expect(holes.move(.home, .left) == at(0, 0))
    #expect(holes.move(.home, .up) == .home)
}

@Test func movesSkipOverHoles() {
    #expect(holes.move(at(1, 1), .right) == at(1, 3))
    #expect(holes.move(at(2, 2), .up) == at(0, 2))
}

@Test func moveIntoOnlyHolesStaysPut() {
    #expect(holes.move(at(2, 2), .right) == at(2, 2))
}

@Test func aDisabledCursorRestartsFromHome() {
    #expect(holes.move(at(0, 1), .right) == at(0, 2))
}

@Test func holesSurviveResizingAndHomePlacement() {
    let resized = holes.resized(rows: 5, columns: 5).placingHome(at: HomePoint(x: 2, y: 2))
    #expect(!resized.contains(Slot(row: 0, column: 1)))
    #expect(resized.toggling(Slot(row: 0, column: 1)).contains(Slot(row: 0, column: 1)))
}

// The drawn hive is cropped to the enabled slots, always keeping home inside.
@Test func visibleBoundsCropToEnabledSlots() {
    let all = Set((0..<4).flatMap { r in (0..<6).map { Slot(row: r, column: $0) } })
    let block = Set((1...2).flatMap { r in (2...4).map { Slot(row: r, column: $0) } })
    let small = HiveLayout(rows: 4, columns: 6, disabled: all.subtracting(block),
                           placedHome: HomePoint(x: 7, y: 4))
    #expect(small.visibleRows == 1...2)
    #expect(small.visibleColumns == 2...4)
}

@Test func visibleBoundsGrowToKeepHome() {
    let one = HiveLayout(rows: 4, columns: 4,
                         disabled: Set((0..<4).flatMap { r in (0..<4).map { Slot(row: r, column: $0) } })
                             .subtracting([Slot(row: 0, column: 0)]),
                         placedHome: HomePoint(x: 8, y: 8))
    #expect(one.visibleRows == 0...3)
    #expect(one.visibleColumns == 0...3)
}

@Test func visibleBoundsWithNoSlotsShowTheWholeHive() {
    let none = HiveLayout(rows: 2, columns: 3,
                          disabled: Set((0..<2).flatMap { r in (0..<3).map { Slot(row: r, column: $0) } }))
    #expect(none.visibleRows == 0...1)
    #expect(none.visibleColumns == 0...2)
}

// Groups: → on a group slot enters its row of items, ← from the first item leaves it.
private let groups: [Slot: Int] = [Slot(row: 1, column: 1): 3]

@Test func rightOnAGroupEntersIt() {
    #expect(even.move(at(1, 1), .right, groupSizes: groups) == .inGroup(Slot(row: 1, column: 1), 0))
    #expect(even.move(at(1, 0), .right, groupSizes: groups) == at(1, 1))
}

@Test func insideAGroupLeftAndRightWalkItsItems() {
    let group = Slot(row: 1, column: 1)
    #expect(even.move(.inGroup(group, 0), .right, groupSizes: groups) == .inGroup(group, 1))
    #expect(even.move(.inGroup(group, 2), .right, groupSizes: groups) == .inGroup(group, 2))
    #expect(even.move(.inGroup(group, 1), .left, groupSizes: groups) == .inGroup(group, 0))
    #expect(even.move(.inGroup(group, 0), .left, groupSizes: groups) == at(1, 1))
}

@Test func upAndDownInsideAGroupAreWalls() {
    let group = Slot(row: 1, column: 1)
    #expect(even.move(.inGroup(group, 1), .up, groupSizes: groups) == .inGroup(group, 1))
}

@Test func aGroupCursorWhoseGroupIsGoneRestartsFromHome() {
    #expect(even.move(.inGroup(Slot(row: 0, column: 0), 0), .right, groupSizes: groups) == at(1, 2))
}
