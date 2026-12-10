import AppKit
import GridCore
import SwiftUI
import UniformTypeIdentifiers

/// Settings inside a vertical scroll view, so a window shorter than the settings still reaches the top.
struct SettingsWindowContent: View {
    @ObservedObject var store: AppStore

    var body: some View {
        ScrollView(.vertical) { SettingsView(store: store) }
            .frame(minWidth: max(420, HiveGridView.width(for: store.layout)) + 48, minHeight: 240)
    }
}

struct SettingsView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ShortcutRecorder(store: store)

            Text("Hold \(store.shortcut.modifierSymbols) and press \(store.shortcut.keyLabel), move with the arrows or press \(store.shortcut.keyLabel) again for the next item, release \(store.shortcut.modifierSymbols) to open, Esc to cancel.")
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

            GridsSection(store: store)

            LayoutPicker(layout: Binding(get: { store.layout }, set: { store.layout = $0 }))

            HiveGridView(
                store: store,
                onSelect: pickApp,
                onClear: { store.assign(nil, to: $0) },
                onMove: store.moveItem
            )
            .fixedSize()

            Text("Click a slot to assign an app. Drag an item to another slot to move it (it swaps with one already there). Right-click a slot to add a website, folder, script, shortcut or group, give it a jump key, put the red dot on it (that item becomes the default) or remove it.")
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
        if panel.runModal() == .OK, let url = panel.url { store.assign(.app(path: url.path), to: place) }
    }
}

/// Grids: pick the one being edited, add, rename, remove, bind it to a display; export and import them all.
private struct GridsSection: View {
    @ObservedObject var store: AppStore
    // ObservableObject instead of @State: the Command Line Tools ship without the SwiftUI macro plugin.
    @StateObject private var message = Message()

    private final class Message: ObservableObject {
        @Published var error: String?
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The picker gets its own row so long grid names are never squeezed by the buttons.
            Picker("Grid", selection: Binding(get: { store.config.current }, set: store.selectGrid)) {
                ForEach(Array(store.config.grids.enumerated()), id: \.offset) { index, grid in
                    Text(grid.name).tag(index)
                }
            }
            .fixedSize()
            HStack(spacing: 8) {
                Button("Rename…") {
                    if let name = ItemPrompt.text(title: "Rename grid", message: "New name:", placeholder: store.grid.name) {
                        store.grid.name = name
                    }
                }
                Button("New") { store.addGrid() }
                Button("Delete") { store.removeCurrentGrid() }
                    .disabled(store.config.grids.count < 2)
                Spacer()
                Button("Export…", action: export)
                Button("Import…", action: importConfig)
            }
            HStack(spacing: 8) {
                Picker("Use automatically on", selection: Binding(get: { store.grid.display ?? "" },
                                                                    set: { store.grid.display = $0.isEmpty ? nil : $0 })) {
                    Text("Any display").tag("")
                    ForEach(NSScreen.screens.map(\.localizedName), id: \.self) { Text($0).tag($0) }
                }
                .fixedSize()
            }
            Text("With several grids, press \(store.shortcut.modifierSymbols)Space while the hive is open to switch. A grid bound to a display opens when the mouse is on it.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            // Re-checked every second so the hint goes away as soon as access is granted.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                if !WindowCycler.isTrusted(prompt: false) {
                    HStack(spacing: 6) {
                        Text("Allow Accessibility to cycle an app's windows and show Dock badges. If HiveLauncher is already listed (from an older version), remove it with − and add it again.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Allow…") { WindowCycler.requestAccess() }
                            .controlSize(.small)
                    }
                }
            }
            if let error = message.error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "HiveLauncher.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try store.exportJSON().write(to: url) } catch { message.error = "Export failed: \(error.localizedDescription)" }
    }

    private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.importJSON(Data(contentsOf: url))
            message.error = nil
        } catch {
            message.error = "That file is not a HiveLauncher configuration."
        }
    }
}
