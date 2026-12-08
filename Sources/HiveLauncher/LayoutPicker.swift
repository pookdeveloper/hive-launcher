import GridCore
import SwiftUI

/// Panel shape editor: Width and Height set the size, then each box is clicked on or off.
/// Boxes switched off become holes in the hive. The red dot marks the centre (home).
struct LayoutPicker: View {
    @Binding var layout: HiveLayout

    private let maxRows = 12
    private let maxColumns = 16
    private let cell: CGFloat = 20
    private let spacing: CGFloat = 3
    private let aisle: CGFloat = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Panel shape").font(.headline)
                Spacer()
                sizeField("Width", value: width, range: 2...maxColumns, step: 2)
                sizeField("Height", value: height, range: 1...maxRows, step: 1)
            }

            HStack(spacing: spacing) {
                block(columns: 0..<layout.columnsPerSide)
                aisleColumn
                block(columns: layout.columnsPerSide..<layout.columns)
            }

            Text("Set the size, then click a box to turn that slot on or off, middle column included. Right-click a middle box to move the red dot there; the small centre spot keeps it centred.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.accentColor.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.accentColor.opacity(0.2)))
    }

    private func block(columns: Range<Int>) -> some View {
        VStack(spacing: spacing) {
            ForEach(0..<layout.rows, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(columns, id: \.self) { column in
                        box(Slot(row: row, column: column))
                    }
                }
            }
        }
    }

    /// Middle column: the red dot on its row, and an aisle box on every other row (off by default).
    /// With even rows a centre spot sits between the middle rows. Clicking a box turns it on or off;
    /// right-click (or clicking a spot) moves the red dot there.
    private var aisleColumn: some View {
        ZStack {
            VStack(spacing: spacing) {
                ForEach(0..<layout.rows, id: \.self) { row in
                    Group {
                        if layout.homeOnRow == row {
                            homeSpot(isHome: true, label: "Row \(row + 1)") {}
                        } else {
                            aisleBox(row)
                        }
                    }
                    .frame(width: cell, height: cell)
                }
            }
            if layout.rows % 2 == 0 {
                homeSpot(isHome: layout.homeIsBetweenRows, label: "Centre") {
                    layout = layout.placingHome(at: nil)
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func aisleBox(_ row: Int) -> some View {
        let enabled = layout.hasAisleSlot(row)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color.accentColor.opacity(enabled ? 1 : 0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(enabled ? 0 : 0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            )
            .frame(width: cell, height: cell)
            .contentShape(Rectangle())
            .onTapGesture { layout = layout.togglingAisle(row) }
            .contextMenu {
                Button("Put the red dot here") { placeHome(on: row) }
            }
            .accessibilityElement()
            .accessibilityLabel("Aisle, row \(row + 1)")
            .accessibilityValue(enabled ? "On" : "Off")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Put the red dot here") { placeHome(on: row) }
    }

    /// The natural centre of an odd hive is stored as "centre", not as a fixed row.
    private func placeHome(on row: Int) {
        let centre = layout.rows % 2 == 1 && row == (layout.rows - 1) / 2
        layout = layout.placingHome(at: centre ? nil : row)
    }

    private func homeSpot(isHome: Bool, label: String, action: @escaping () -> Void) -> some View {
        Circle()
            .fill(isHome ? Color.red : Color.secondary.opacity(0.35))
            .overlay(Circle().stroke(Color.white, lineWidth: isHome ? 1.5 : 0))
            .frame(width: isHome ? 9 : 5, height: isHome ? 9 : 5)
            .frame(width: aisle, height: aisle)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .accessibilityElement()
            .accessibilityLabel("Red dot position: \(label)")
            .accessibilityAddTraits(isHome ? [.isButton, .isSelected] : .isButton)
    }

    private func box(_ slot: Slot) -> some View {
        let enabled = layout.contains(slot)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color.accentColor.opacity(enabled ? 1 : 0.15))
            .frame(width: cell, height: cell)
            .contentShape(Rectangle())
            .onTapGesture { layout = layout.toggling(slot) }
            .accessibilityElement()
            .accessibilityLabel("Row \(slot.row + 1), column \(slot.column + 1)")
            .accessibilityValue(enabled ? "On" : "Off")
            .accessibilityAddTraits(.isButton)
    }

    /// Total columns. Odd values round up so both sides of the red dot stay equal.
    private var width: Binding<Int> {
        Binding(
            get: { layout.columns },
            set: { value in
                let columns = min(max(value, 2), maxColumns)
                layout = layout.resized(rows: layout.rows, columnsPerSide: (columns + 1) / 2)
            }
        )
    }

    private var height: Binding<Int> {
        Binding(
            get: { layout.rows },
            set: { layout = layout.resized(rows: min(max($0, 1), maxRows), columnsPerSide: layout.columnsPerSide) }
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
