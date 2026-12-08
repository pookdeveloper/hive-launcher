import AppKit
import Carbon.HIToolbox

/// The global shortcut that opens the hive. Its modifiers are held while navigating:
/// the arrows use the same modifiers and releasing them opens the selected app.
struct Shortcut: Equatable {
    var keyCode: Int
    /// Carbon modifier mask (cmdKey, optionKey, controlKey, shiftKey).
    var carbonModifiers: Int
    var keyLabel: String

    static let `default` = Shortcut(keyCode: kVK_Tab, carbonModifiers: optionKey, keyLabel: "⇥")

    /// Keys reserved for navigating the hive, so they cannot be the trigger.
    private static let reservedKeys: Set<Int> = [
        kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow,
        kVK_Escape, kVK_Return, kVK_ANSI_KeypadEnter,
    ]

    private static let modifierTable: [(carbon: Int, flag: NSEvent.ModifierFlags, symbol: String)] = [
        (controlKey, .control, "⌃"), (optionKey, .option, "⌥"), (shiftKey, .shift, "⇧"), (cmdKey, .command, "⌘"),
    ]

    var modifierFlags: NSEvent.ModifierFlags {
        Self.modifierTable.reduce(into: []) { flags, entry in
            if carbonModifiers & entry.carbon != 0 { flags.insert(entry.flag) }
        }
    }

    var modifierSymbols: String {
        Self.modifierTable.filter { carbonModifiers & $0.carbon != 0 }.map(\.symbol).joined()
    }

    var display: String { modifierSymbols + keyLabel }

    enum RecordingError: Error {
        case needsModifier, reservedKey
    }

    /// Builds a shortcut from a recorded key press.
    /// Requires ⌃, ⌥ or ⌘ (⇧ alone is too easy to hit while typing).
    static func from(event: NSEvent) -> Result<Shortcut, RecordingError> {
        let keyCode = Int(event.keyCode)
        guard !reservedKeys.contains(keyCode) else { return .failure(.reservedKey) }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard !flags.isDisjoint(with: [.control, .option, .command]) else { return .failure(.needsModifier) }
        let carbon = modifierTable.reduce(0) { mask, entry in flags.contains(entry.flag) ? mask | entry.carbon : mask }
        return .success(Shortcut(keyCode: keyCode, carbonModifiers: carbon,
                                 keyLabel: label(for: keyCode, characters: event.charactersIgnoringModifiers)))
    }

    private static func label(for keyCode: Int, characters: String?) -> String {
        let named: [Int: String] = [
            kVK_Tab: "⇥", kVK_Space: "Space", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        if let name = named[keyCode] { return name }
        let text = (characters ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return text.isEmpty ? "Key \(keyCode)" : text
    }
}
