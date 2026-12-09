import AppKit
import GridCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ShortcutRecorder(store: store)

            Text("Hold \(store.shortcut.modifierSymbols) and press \(store.shortcut.keyLabel), move with the arrows, release \(store.shortcut.modifierSymbols) to open. Press \(store.shortcut.keyLabel) again to return to the red dot, Esc to cancel.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("When the shortcut opens, start on", selection: $store.startAtHome) {
                Text("The red dot").tag(true)
                Text("The last opened app").tag(false)
            }
            .pickerStyle(.radioGroup)

            Picker("While navigating", selection: $store.showPanel) {
                Text("Show the panel").tag(true)
                Text("Hide it — I know the map by heart").tag(false)
            }
            .pickerStyle(.radioGroup)

            Toggle("Move the mouse to the centre of the opened app", isOn: $store.moveMouseToApp)
            Toggle("Focus apps while moving (running apps come to the front as you pass them)",
                   isOn: $store.focusWhileMoving)

            HStack(spacing: 6) {
                Text("Return to the red dot after")
                TextField("Delay", value: delayMs, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .frame(width: 60)
                    .labelsHidden()
                Stepper("Delay", value: delayMs, in: 0...5000, step: 50).labelsHidden()
                Text("ms without moving (0 = never)").foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Picker("Sounds", selection: $store.soundMode) {
                    Text("Off").tag(SoundMode.off)
                    Text("Only in blind mode").tag(SoundMode.blindOnly)
                    Text("Always").tag(SoundMode.always)
                }
                .fixedSize()
                Slider(value: $store.soundVolume, in: 0...1) { Text("Volume") }
                    .frame(width: 160)
                    .disabled(store.soundMode == .off)
                    .accessibilityValue("\(Int(store.soundVolume * 100)) percent")
            }

            LayoutPicker(layout: $store.layout)

            HiveGridView(
                store: store,
                onSelect: pickApp,
                onClear: { store.assign(nil, to: $0) },
                onMove: store.moveApp
            )
            .fixedSize()

            Text("Click a slot to assign an app. Drag an app to another slot to move it (it swaps with an app already there). Right-click a slot to put the red dot on it (that app becomes the default), take the dot off again, or remove its app.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(width: max(420, HiveGridView.width(for: store.layout)), alignment: .leading)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var delayMs: Binding<Int> {
        Binding(get: { store.returnHomeDelayMs }, set: { store.returnHomeDelayMs = min(max($0, 0), 5000) })
    }

    private func pickApp(for place: Cursor) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url { store.assign(url, to: place) }
    }
}
