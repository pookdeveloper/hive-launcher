import Foundation
import Testing
@testable import GridCore

private func slot(_ r: Int, _ c: Int) -> Slot { Slot(row: r, column: c) }

private let work = HiveGrid(
    name: "Work",
    layout: HiveLayout(rows: 2, columns: 3, disabled: [slot(1, 2)], placedHome: HomePoint(x: 3, y: 1)),
    items: [
        slot(0, 0): .app(path: "/Applications/Safari.app"),
        slot(0, 1): .url("https://github.com"),
        slot(0, 2): .folder(path: "/Users/me/Downloads"),
        slot(1, 0): .script(path: "/Users/me/bin/deploy.sh"),
        slot(1, 1): .group(name: "Browsers", items: [.app(path: "/Applications/Safari.app"), .shortcut(name: "Focus")]),
    ],
    jumpKeys: [slot(0, 0): "S", slot(0, 1): "G"],
    display: "LG UltraFine"
)

@Test func configRoundTripsThroughJSON() throws {
    let config = HiveConfig(grids: [work, HiveGrid(name: "Play")], current: 1)
    let decoded = try HiveConfig(json: config.json())
    #expect(decoded == config)
}

@Test func configJSONIsReadable() throws {
    let text = String(decoding: try HiveConfig(grids: [work]).json(), as: UTF8.self)
    #expect(text.contains("\"0,1\""))
    #expect(text.contains("https://github.com"))
    #expect(text.contains("\"name\" : \"Work\""))
}

@Test func importRejectsAConfigWithoutGrids() {
    #expect(throws: HiveConfig.ImportError.noGrids) { try HiveConfig(json: Data(#"{"grids":[],"current":0}"#.utf8)) }
    #expect(throws: (any Error).self) { try HiveConfig(json: Data("not json".utf8)) }
}

@Test func importClampsTheCurrentGrid() throws {
    let config = try HiveConfig(json: Data(#"{"grids":[{"name":"A","layout":{"rows":2,"columns":2}}],"current":7}"#.utf8))
    #expect(config.current == 0)
    #expect(config.grids[0].layout == HiveLayout(rows: 2, columns: 2))
    #expect(config.grids[0].items.isEmpty)
}

@Test func aDisplayPicksItsGridOtherwiseTheCurrentOneStays() {
    let config = HiveConfig(grids: [HiveGrid(name: "Play"), work], current: 0)
    #expect(config.gridIndex(forDisplay: "LG UltraFine") == 1)
    #expect(config.gridIndex(forDisplay: "Built-in Retina Display") == 0)
    #expect(config.gridIndex(forDisplay: nil) == 0)
}

@Test func nextGridWrapsAround() {
    let config = HiveConfig(grids: [HiveGrid(name: "A"), HiveGrid(name: "B")], current: 1)
    #expect(config.nextGridIndex == 0)
}

@Test func jumpKeysAreUppercasedAndUniquePerGrid() {
    var grid = work
    grid.setJumpKey("g", for: slot(1, 0))
    #expect(grid.jumpKeys[slot(1, 0)] == "G")
    #expect(grid.jumpKeys[slot(0, 1)] == nil) // the key moved from its old slot
    grid.setJumpKey(nil, for: slot(1, 0))
    #expect(grid.jumpKeys[slot(1, 0)] == nil)
    #expect(grid.slot(forJumpKey: "s") == slot(0, 0))
}

@Test func groupSizesListOnlyEnabledGroups() {
    #expect(work.groupSizes == [slot(1, 1): 2])
}

@Test func groupItemsAreResolvedFromTheCursor() {
    #expect(work.item(at: .inGroup(slot(1, 1), 1)) == .shortcut(name: "Focus"))
    #expect(work.item(at: .inGroup(slot(1, 1), 5)) == nil)
    #expect(work.item(at: .slot(slot(0, 1))) == .url("https://github.com"))
    #expect(work.item(at: .slot(slot(1, 2))) == nil) // hole
    #expect(work.item(at: .home) == nil)
}

@Test func nextItemCyclesThroughFilledSlotsInReadingOrderAndWraps() {
    #expect(work.nextItem(after: .home) == .slot(slot(0, 0)))
    #expect(work.nextItem(after: .slot(slot(0, 1))) == .slot(slot(0, 2)))
    #expect(work.nextItem(after: .slot(slot(0, 2))) == .slot(slot(1, 0)))
    #expect(work.nextItem(after: .slot(slot(1, 1))) == .slot(slot(0, 0)))
    #expect(work.nextItem(after: .inGroup(slot(1, 1), 1)) == .slot(slot(0, 0)))
}

@Test func nextItemSkipsEmptySlotsAndHoles() {
    var grid = HiveGrid(name: "Sparse", layout: HiveLayout(rows: 2, columns: 3, disabled: [slot(0, 1)]))
    grid.items = [slot(0, 0): .url("https://a.com"), slot(0, 1): .url("https://hole.com"), slot(1, 2): .url("https://b.com")]
    #expect(grid.nextItem(after: .slot(slot(0, 0))) == .slot(slot(1, 2)))
    #expect(grid.nextItem(after: .slot(slot(1, 2))) == .slot(slot(0, 0)))
}

@Test func nextItemStaysPutOnAnEmptyGrid() {
    #expect(HiveGrid(name: "Empty").nextItem(after: .home) == .home)
}
