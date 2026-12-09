import GridCore
import SwiftUI

/// The hive drawn as one grid of fixed slots with the red home dot in a gap between them.
/// Shared by the switcher (with a cursor) and settings (with slot actions).
struct HiveGridView: View {
    @ObservedObject var store: AppStore
    var cursor: Cursor?
    var onSelect: ((Cursor) -> Void)?
    var onClear: ((Cursor) -> Void)?
    /// Settings only: an item dragged from the first slot was dropped on the second.
    var onMove: ((Cursor, Cursor) -> Void)?
    /// Switcher only: the mouse moved over a slot, or clicked it.
    var onHover: ((Cursor) -> Void)?
    var onClick: ((Cursor) -> Void)?

    // ObservableObject instead of @State: the Command Line Tools ship without the SwiftUI macro plugin.
    @StateObject private var drop = DropState()

    private static let cell: CGFloat = 104
    private static let spacing: CGFloat = 10
    private var cell: CGFloat { Self.cell }
    private var spacing: CGFloat { Self.spacing }

    /// Natural width of the hive, so containers can size themselves to it.
    static func width(for layout: HiveLayout) -> CGFloat {
        length(of: layout.visibleColumns.count)
    }

    private static func length(of count: Int) -> CGFloat {
        CGFloat(count) * cell + CGFloat(max(count - 1, 0)) * spacing
    }

    /// Position of a home coordinate (in half slots) along a drawn axis starting at slot `first`.
    private static func offset(_ half: Int, in visible: ClosedRange<Int>) -> CGFloat {
        offset(half - 2 * visible.lowerBound, of: visible.count)
    }

    /// Position of a home coordinate (in half slots) along an axis of `total` slots:
    /// odd is the middle of a slot, even the centre of a gap (or the outer edge).
    private static func offset(_ half: Int, of total: Int) -> CGFloat {
        if half % 2 == 1 { return CGFloat(half / 2) * (cell + spacing) + cell / 2 }
        let count = half / 2
        if count <= 0 { return 0 }
        if count >= total { return length(of: total) }
        return length(of: count) + spacing / 2
    }

    var body: some View {
        let layout = store.layout
        let status = AppStatus.snapshot()
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            // Only the rows and columns that hold enabled slots (or home), so the panel fits the hive.
            ForEach(Array(layout.visibleRows), id: \.self) { row in
                GridRow {
                    ForEach(Array(layout.visibleColumns), id: \.self) { column in
                        let slot = Slot(row: row, column: column)
                        if layout.contains(slot) {
                            slotView(.slot(slot), status: status)
                        } else {
                            Color.clear.frame(width: cell, height: cell) // hole keeps its place
                        }
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            // On top of a slot the dot becomes a badge in its corner, so the app stays visible.
            let badge: CGFloat = layout.homeSlot == nil ? 0 : cell / 2 - 14
            homeDot(selected: cursor == layout.homeCursor)
                .position(x: Self.offset(layout.home.x, in: layout.visibleColumns) + badge,
                          y: Self.offset(layout.home.y, in: layout.visibleRows) - badge)
                .allowsHitTesting(false)
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.8), value: cursor)
    }

    private func homeDot(selected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(Color.red.opacity(0.25))
                .frame(width: 34, height: 34)
                .scaleEffect(selected ? 1 : 0.4)
                .opacity(selected ? 1 : 0)
            Circle()
                .fill(Color(red: 1, green: 0.27, blue: 0.27))
                .frame(width: 14, height: 14)
                .shadow(color: .red.opacity(selected ? 0.8 : 0.3), radius: selected ? 8 : 3)
        }
        .accessibilityElement()
        .accessibilityLabel("Home")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func slotView(_ place: Cursor, status: AppStatus) -> some View {
        let item = store.item(at: place)
        let jumpKey: String? = { if case let .slot(slot) = place { return store.grid.jumpKeys[slot] }; return nil }()
        let tile = SlotTile(item: item, selected: cursor == place, dropTarget: drop.target == place,
                            jumpKey: jumpKey, status: status, editable: onSelect != nil, cell: cell)

        if let onSelect {
            tile
                .onTapGesture { onSelect(place) }
                .accessibilityAddTraits(.isButton)
                .contextMenu { SlotMenu(store: store, place: place, onClear: onClear) }
                .modifier(SlotDragAndDrop(place: place, canDrag: item != nil, onMove: onMove, dropTarget: $drop.target))
        } else if onHover != nil || onClick != nil {
            tile
                .onHover { inside in if inside { onHover?(place) } }
                .onTapGesture { onClick?(place) }
        } else {
            tile
        }
    }
}

/// One slot: the item's icon and name, its jump key, running state (window count) and Dock badge.
struct SlotTile: View {
    let item: SlotItem?
    let selected: Bool
    var dropTarget = false
    var jumpKey: String?
    var status: AppStatus?
    var editable = false
    let cell: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let running = item?.runningApp
        VStack(spacing: 6) {
            if let item {
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 60, height: 60)
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    .overlay(alignment: .topTrailing) { badge(running) }
                    .overlay(alignment: .bottomTrailing) {
                        if item.isGroup { groupMark }
                    }
                    .scaleEffect(selected ? 1.08 : 1)
                Text(item.name)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 6)
                windowDots(status?.windows(of: running))
            } else if editable {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: cell, height: cell)
        .overlay(alignment: .topLeading) {
            if let jumpKey {
                Text(jumpKey)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.1)))
                    .padding(6)
            }
        }
        .background {
            if dropTarget {
                shape.fill(Color.accentColor.opacity(0.25))
                    .overlay(shape.strokeBorder(Color.accentColor, lineWidth: 2))
            } else if selected {
                shape.fill(Color.white.opacity(0.18))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            } else if item == nil {
                shape.strokeBorder(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            } else {
                shape.fill(Color.primary.opacity(0.04))
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(running))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The Dock badge of a running app (unread count, "•").
    @ViewBuilder
    private func badge(_ running: NSRunningApplication?) -> some View {
        if let running, let name = running.localizedName, let label = status?.badges[name] {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 18)
                .background(Capsule().fill(Color.red))
                .offset(x: 6, y: -6)
        }
    }

    private var groupMark: some View {
        Image(systemName: "chevron.right.circle.fill")
            .font(.system(size: 16))
            .foregroundStyle(.white, Color.accentColor)
            .offset(x: 4, y: 4)
    }

    /// One dot per window (up to three), a number beyond that; a dim dot for a running app with none.
    @ViewBuilder
    private func windowDots(_ count: Int?) -> some View {
        if let count, count > 3 {
            Text("\(count)").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary).frame(height: 6)
        } else {
            HStack(spacing: 3) {
                ForEach(0..<max(count ?? 0, 1), id: \.self) { _ in
                    Circle()
                        .fill(Color.primary.opacity(count == nil ? 0 : (count == 0 ? 0.3 : 0.7)))
                        .frame(width: 4, height: 4)
                }
            }
            .frame(height: 6)
        }
    }

    private func accessibilityText(_ running: NSRunningApplication?) -> String {
        guard let item else { return "Empty slot" }
        var parts = [item.isGroup ? "\(item.name) group" : item.name]
        if let windows = status?.windows(of: running) { parts.append("\(windows) windows") }
        if let jumpKey { parts.append("key \(jumpKey)") }
        return parts.joined(separator: ", ")
    }
}

/// The items of the group under the cursor, shown under the hive; entered with → or a click.
struct GroupRow: View {
    @ObservedObject var store: AppStore
    let cursor: Cursor
    var onHover: ((Cursor) -> Void)?
    var onClick: ((Cursor) -> Void)?

    var body: some View {
        if let (slot, members) = group {
            let status = AppStatus.snapshot()
            HStack(spacing: 10) {
                ForEach(Array(members.enumerated()), id: \.offset) { index, item in
                    let place = Cursor.inGroup(slot, index)
                    SlotTile(item: item, selected: cursor == place, status: status, cell: 88)
                        .onHover { inside in if inside { onHover?(place) } }
                        .onTapGesture { onClick?(place) }
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.primary.opacity(0.06)))
        }
    }

    private var group: (Slot, [SlotItem])? {
        let slot: Slot
        switch cursor {
        case let .slot(s), let .inGroup(s, _): slot = s
        case .home: return nil
        }
        guard case let .group(_, members)? = store.item(at: .slot(slot)), !members.isEmpty else { return nil }
        return (slot, members)
    }
}

/// The slot an app is being dragged over, highlighted as the drop target.
private final class DropState: ObservableObject {
    @Published var target: Cursor?
}

/// Lets an app be dragged from its slot and dropped on any other slot (swapping with an app already there).
/// The drag carries the source slot as "row,column".
private struct SlotDragAndDrop: ViewModifier {
    let place: Cursor
    let canDrag: Bool
    let onMove: ((Cursor, Cursor) -> Void)?
    @Binding var dropTarget: Cursor?

    func body(content: Content) -> some View {
        if let onMove, case let .slot(slot) = place {
            content
                .draggable(canDrag ? "\(slot.row),\(slot.column)" : "") {
                    content.opacity(0.8)
                }
                .dropDestination(for: String.self) { items, _ in
                    guard let source = items.first.flatMap(Self.decode) else { return false }
                    onMove(source, place)
                    return true
                } isTargeted: { targeted in
                    if targeted { dropTarget = place } else if dropTarget == place { dropTarget = nil }
                }
        } else {
            content
        }
    }

    private static func decode(_ text: String) -> Cursor? {
        let parts = text.split(separator: ",").compactMap { Int($0) }
        return parts.count == 2 ? .slot(Slot(row: parts[0], column: parts[1])) : nil
    }
}
