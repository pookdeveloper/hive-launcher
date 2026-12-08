import AppKit
import SwiftUI

/// Click, then press the new shortcut. Esc (without modifiers) cancels.
/// While recording, the global shortcut is suspended so the current combination can be pressed too.
struct ShortcutRecorder: View {
    @ObservedObject var store: AppStore
    // ObservableObject instead of @State: the Command Line Tools ship without the SwiftUI macro plugin.
    @StateObject private var model = Model()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("Shortcut")
                Button(action: { model.isRecording ? model.stop(store) : model.start(store) }) {
                    Text(model.isRecording ? "Press the new shortcut…" : store.shortcut.display)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .frame(minWidth: 150)
                }
                .controlSize(.large)
                .accessibilityLabel("Shortcut")
                .accessibilityValue(store.shortcut.display)
                .accessibilityHint("Click, then press the new key combination")

                if store.shortcut != .default {
                    Button("Reset") { store.shortcut = .default }
                        .buttonStyle(.link)
                }
            }
            if let message = model.message ?? (store.shortcutUnavailable ? unavailableText : nil) {
                Text(message).font(.caption).foregroundStyle(.red)
            }
        }
        .onDisappear { model.stop(store) }
    }

    private var unavailableText: String {
        "\(store.shortcut.display) is already used by macOS or another app. Pick another one."
    }

    final class Model: ObservableObject {
        @Published var isRecording = false
        @Published var message: String?
        private var monitor: Any?

        func start(_ store: AppStore) {
            message = nil
            isRecording = true
            store.isRecordingShortcut = true
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.handle(event, store)
                return nil // swallow every key while recording
            }
        }

        func stop(_ store: AppStore) {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            isRecording = false
            store.isRecordingShortcut = false
        }

        private func handle(_ event: NSEvent, _ store: AppStore) {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if Int(event.keyCode) == 53, modifiers.isDisjoint(with: [.control, .option, .command, .shift]) {
                stop(store) // plain Esc cancels
                return
            }
            switch Shortcut.from(event: event) {
            case .success(let shortcut):
                store.shortcut = shortcut
                stop(store)
            case .failure(.needsModifier):
                NSSound.beep()
                message = "Use at least one of ⌃ ⌥ ⌘ together with a key."
            case .failure(.reservedKey):
                NSSound.beep()
                message = "Arrows, Return and Esc are used to navigate the hive. Pick another key."
            }
        }
    }
}
