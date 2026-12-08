import GridCore
import SwiftUI

/// The hive drawn as two blocks of fixed slots with the red home dot between them.
/// Shared by the switcher (with a cursor) and settings (with slot actions).
struct HiveGridView: View {
    @ObservedObject var store: AppStore
    var cursor: Cursor?
    var onSelect: ((Cursor) -> Void)?
    var onClear: ((Cursor) -> Void)?

    private static let cell: CGFloat = 104
    private static let spacing: CGFloat = 10
    private static let homeWidth: CGFloat = 36
    private static let blockGap: CGFloat = 18
    private var cell: CGFloat { Self.cell }
    private var spacing: CGFloat { Self.spacing }

    /// Natural width of the hive, so containers can size themselves to it.
    static func width(for layout: HiveLayout) -> CGFloat {
        let n = CGFloat(layout.columnsPerSide)
        let block = n * cell + (n - 1) * spacing
        return 2 * block + aisleWidth(for: layout) + 2 * blockGap
    }

    /// The aisle is a thin strip for the red dot until an aisle slot is switched on.
    private static func aisleWidth(for layout: HiveLayout) -> CGFloat {
        layout.aisleSlots.contains(where: layout.hasAisleSlot) ? cell : homeWidth
    }

    var body: some View {
        let layout = store.layout
        HStack(spacing: Self.blockGap) {
            block(layout, columns: 0..<layout.columnsPerSide)
            homeColumn(layout)
            block(layout, columns: layout.columnsPerSide..<layout.columns)
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.8), value: cursor)
    }

    private func block(_ layout: HiveLayout, columns: Range<Int>) -> some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(0..<layout.rows, id: \.self) { row in
                GridRow {
                    ForEach(columns, id: \.self) { column in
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
    }

    private func homeColumn(_ layout: HiveLayout) -> some View {
        // The aisle: home on its row (or centred between rows) and the switched-on aisle slots.
        ZStack {
            VStack(spacing: spacing) {
                ForEach(0..<layout.rows, id: \.self) { row in
                    ZStack {
                        if row == layout.homeOnRow {
                            homeDot(selected: cursor == .home)
                        } else if layout.hasAisleSlot(row) {
                            slotView(.aisle(row))
                        }
                    }
                    .frame(width: Self.aisleWidth(for: layout), height: cell)
                }
            }
            if layout.homeIsBetweenRows {
                homeDot(selected: cursor == .home)
            }
        }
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
            if selected {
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
                .accessibilityAddTraits(.isButton)
                .contextMenu {
                    if app != nil, let onClear {
                        Button("Remove app") { onClear(place) }
                    }
                }
        } else {
            content
        }
    }
}
