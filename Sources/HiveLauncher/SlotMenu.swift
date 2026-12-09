import AppKit
import GridCore
import SwiftUI
import UniformTypeIdentifiers

/// Right-click menu of a slot in settings: what it opens, its jump key, the red dot and removal.
/// A group slot also lists its items, to add or remove them.
struct SlotMenu: View {
    @ObservedObject var store: AppStore
    let place: Cursor
    var onClear: ((Cursor) -> Void)?

    var body: some View {
        if case let .slot(slot) = place {
            let item = store.item(at: place)
            if case let .group(name, members)? = item {
                Menu("Add to “\(name)”") { ItemChoices { new in store.assign(.group(name: name, items: members + [new]), to: place) } }
                if !members.isEmpty {
                    Menu("Remove from “\(name)”") {
                        ForEach(Array(members.enumerated()), id: \.offset) { index, member in
                            Button(member.name) {
                                var rest = members
                                rest.remove(at: index)
                                store.assign(.group(name: name, items: rest), to: place)
                            }
                        }
                    }
                }
            } else {
                Menu(item == nil ? "Add" : "Replace with") {
                    ItemChoices { store.assign($0, to: place) }
                    Divider()
                    Button("Group…") {
                        if let name = ItemPrompt.text(title: "New group", message: "Name of the group (e.g. Browsers):") {
                            store.assign(.group(name: name, items: item.map { [$0] } ?? []), to: place)
                        }
                    }
                }
            }

            Menu("Jump key") {
                Button("None") { store.setJumpKey(nil, for: place) }
                Divider()
                ForEach(JumpKeys.all, id: \.self) { key in
                    let owner = store.grid.slot(forJumpKey: key)
                    Button(owner == slot ? "✓ \(key)" : (owner == nil ? key : "\(key) (moves it here)")) {
                        store.setJumpKey(key, for: place)
                    }
                }
            }

            if store.layout.homeSlot == slot {
                Button("Remove the red dot") { store.layout = store.layout.placingHome(at: nil) }
            } else {
                Button("Put the red dot here") {
                    store.layout = store.layout.placingHome(at: HomePoint(x: 2 * slot.column + 1, y: 2 * slot.row + 1))
                }
            }

            if item != nil, let onClear {
                Divider()
                Button(item?.isGroup == true ? "Remove group" : "Remove") { onClear(place) }
            }
        }
    }
}

/// The kinds of item a slot (or a group) can hold, each asking for what it needs.
struct ItemChoices: View {
    let choose: (SlotItem) -> Void

    var body: some View {
        Button("App…") { ItemPrompt.file(types: [.application], directory: "/Applications").map { choose(.app(path: $0)) } }
        Button("Website…") {
            if let text = ItemPrompt.text(title: "Website", message: "Address to open:", placeholder: "https://"),
               let url = ItemPrompt.normalizedURL(text) { choose(.url(url)) }
        }
        Button("Folder…") { ItemPrompt.folder().map { choose(.folder(path: $0)) } }
        Button("Script…") {
            ItemPrompt.file(types: [.shellScript, .script, .unixExecutable, .item], directory: nil).map { choose(.script(path: $0)) }
        }
        Button("Shortcut…") {
            if let name = ItemPrompt.text(title: "Shortcut", message: "Name of the shortcut in the Shortcuts app:") {
                choose(.shortcut(name: name))
            }
        }
    }
}

/// Small modal prompts used by the settings menus.
enum ItemPrompt {
    static func file(types: [UTType], directory: String?) -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = false
        if let directory { panel.directoryURL = URL(fileURLWithPath: directory) }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    static func folder() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    static func text(title: String, message: String, placeholder: String = "") -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = placeholder
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// "github.com" becomes "https://github.com"; anything without a host is rejected.
    static func normalizedURL(_ text: String) -> String? {
        let candidate = text.contains("://") ? text : "https://\(text)"
        guard let url = URL(string: candidate), url.host != nil else { return nil }
        return url.absoluteString
    }
}
