import GridCore
import SwiftUI

/// Panel shape editor: Width and Height set the size, then each box is clicked on or off.
/// Boxes switched off become holes in the hive. The red dot (home) sits where four box corners meet.
struct LayoutPicker: View {
    @Binding var layout: HiveLayout

    private let maxRows = 12
    private let maxColumns = 16
    private let cell: CGFloat = 20
    private let spacing: CGFloat = 3
    private let spot: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Panel shape").font(.headline)
                Spacer()
                sizeField("Width", value: width, range: 1...maxColumns, step: 1)
                sizeField("Height", value: height, range: 1...maxRows, step: 1)
            }

            boxes
                .overlay(alignment: .topLeading) { homeSpots }

            Text("Set the size, then click a box to turn that slot on or off. Click any small dot between or around the boxes to move the red dot there, or right-click a box to put it on top: that app becomes the default.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.accentColor.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.accentColor.opacity(0.2)))
    }

    private var boxes: some View {
        VStack(spacing: spacing) {
            ForEach(0..<layout.rows, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(0..<layout.columns, id: \.self) { column in
                        box(Slot(row: row, column: column))
                    }
                }
            }
        }
    }

    /// A spot on every gap and edge where home can sit; the red one is home.
    private var homeSpots: some View {
        ForEach(spotPoints, id: \.self) { point in
            homeSpot(point)
                .position(x: offset(point.x, of: layout.columns), y: offset(point.y, of: layout.rows))
        }
    }

    private var spotPoints: [HomePoint] {
        (0...2 * layout.rows).flatMap { y in
            (0...2 * layout.columns).map { HomePoint(x: $0, y: y) }
        }
        .filter { layout.canPlaceHome(at: $0) && !(isInsideBox($0) && layout.home != $0) }
    }

    /// Box middles get no spot (a click there toggles the box); right-click the box instead.
    private func isInsideBox(_ point: HomePoint) -> Bool { point.x % 2 == 1 && point.y % 2 == 1 }

    /// Position of a home coordinate (in half boxes): odd is the middle of a box, even the centre of a gap.
    private func offset(_ half: Int, of total: Int) -> CGFloat {
        let length = { (n: Int) in CGFloat(n) * cell + CGFloat(max(n - 1, 0)) * spacing }
        if half % 2 == 1 { return CGFloat(half / 2) * (cell + spacing) + cell / 2 }
        let count = half / 2
        if count <= 0 { return 0 }
        if count >= total { return length(total) }
        return length(count) + spacing / 2
    }

    private func homeSpot(_ point: HomePoint) -> some View {
        let isHome = layout.home == point
        return Circle()
            .fill(isHome ? Color.red : Color.secondary.opacity(0.35))
            .overlay(Circle().stroke(Color.white, lineWidth: isHome ? 1.5 : 0))
            .frame(width: isHome ? 9 : 4, height: isHome ? 9 : 4)
            .frame(width: spot, height: spot)
            .contentShape(Circle())
            .onTapGesture { placeHome(at: point) }
            .accessibilityElement()
            .accessibilityLabel("Red dot position \(point.x), \(point.y)")
            .accessibilityAddTraits(isHome ? [.isButton, .isSelected] : .isButton)
    }

    /// The centre is stored as "centre", not as a fixed point, so it follows resizing.
    private func placeHome(at point: HomePoint) {
        let centre = HiveLayout(rows: layout.rows, columns: layout.columns).home
        layout = layout.placingHome(at: point == centre ? nil : point)
    }

    private func box(_ slot: Slot) -> some View {
        let enabled = layout.contains(slot)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color.accentColor.opacity(enabled ? 1 : 0.15))
            .frame(width: cell, height: cell)
            .contentShape(Rectangle())
            .onTapGesture { layout = layout.toggling(slot) }
            .contextMenu {
                if layout.homeSlot == slot {
                    Button("Remove the red dot") { layout = layout.placingHome(at: nil) }
                } else {
                    Button("Put the red dot here") { placeHome(at: HomePoint(x: 2 * slot.column + 1, y: 2 * slot.row + 1)) }
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Row \(slot.row + 1), column \(slot.column + 1)")
            .accessibilityValue(enabled ? "On" : "Off")
            .accessibilityAddTraits(.isButton)
    }

    private var width: Binding<Int> {
        Binding(
            get: { layout.columns },
            set: { layout = layout.resized(rows: layout.rows, columns: min(max($0, 1), maxColumns)) }
        )
    }

    private var height: Binding<Int> {
        Binding(
            get: { layout.rows },
            set: { layout = layout.resized(rows: min(max($0, 1), maxRows), columns: layout.columns) }
        )
    }

    private func sizeField(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, step: Int) -> some View {
        HStack(spacing: 4) {
            Text(title).font(.callout).foregroundStyle(.secondary)
            TextField(title, value: value, format: .number)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .frame(width: 44)
                .labelsHidden()
            Stepper(title, value: value, in: range, step: step)
                .labelsHidden()
        }
        .padding(.leading, 10)
    }
}
