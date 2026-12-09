import GridCore
import SwiftUI

/// The hive drawn as one grid of fixed slots with the red home dot in a gap between them.
/// Shared by the switcher (with a cursor) and settings (with slot actions).
struct HiveGridView: View {
    @ObservedObject var store: AppStore
    var cursor: Cursor?
    var onSelect: ((Cursor) -> Void)?
    var onClear: ((Cursor) -> Void)?
    /// Settings only: an app dragged from the first slot was dropped on the second.
    var onMove: ((Cursor, Cursor) -> Void)?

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
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            // Only the rows and columns that hold enabled slots (or home), so the panel fits the hive.
            ForEach(Array(layout.visibleRows), id: \.self) { row in
                GridRow {
                    ForEach(Array(layout.visibleColumns), id: \.self) { column in
                        let slot = Slot(row: row, column: column)
                        if layout.contains(slot) {
                            slotView(.slot(slot))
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
    private func slotView(_ place: Cursor) -> some View {
        let app = store.app(at: place)
        let selected = cursor == place
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let content = VStack(spacing: 6) {
            if let app {
                Image(nsImage: app.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 60, height: 60)
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    .scaleEffect(selected ? 1.08 : 1)
                Text(app.name)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 6)
                Circle()
                    .fill(Color.primary.opacity(app.isRunning ? 0.7 : 0))
                    .frame(width: 4, height: 4)
            } else if onSelect != nil {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: cell, height: cell)
        .background {
            if drop.target == place {
                shape.fill(Color.accentColor.opacity(0.25))
                    .overlay(shape.strokeBorder(Color.accentColor, lineWidth: 2))
            } else if selected {
                shape.fill(Color.white.opacity(0.18))
                    .overlay(shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            } else if app == nil {
                shape.strokeBorder(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            } else {
                shape.fill(Color.primary.opacity(0.04))
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app?.name ?? "Empty slot")
        .accessibilityAddTraits(selected ? .isSelected : [])

        if let onSelect {
            content
                .onTapGesture { onSelect(place) }
                .modifier(SlotDragAndDrop(place: place, canDrag: app != nil, onMove: onMove, dropTarget: $drop.target))
                .accessibilityAddTraits(.isButton)
                .contextMenu {
                    if case let .slot(slot) = place {
                        if store.layout.homeSlot == slot {
                            Button("Remove the red dot") { store.layout = store.layout.placingHome(at: nil) }
                        } else {
                            Button("Put the red dot here") {
                                store.layout = store.layout.placingHome(at: HomePoint(x: 2 * slot.column + 1, y: 2 * slot.row + 1))
                            }
                        }
                    }
                    if app != nil, let onClear {
                        Button("Remove app") { onClear(place) }
                    }
                }
        } else {
            content
        }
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
