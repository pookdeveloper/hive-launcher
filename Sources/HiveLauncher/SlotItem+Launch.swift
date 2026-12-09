import AppKit
import GridCore

/// How a slot item looks in the hive and what happens when it is opened.
extension SlotItem {
    var name: String {
        switch self {
        case let .app(path), let .folder(path), let .script(path):
            return FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
        case let .url(text):
            return URL(string: text)?.host.map { $0.replacingOccurrences(of: "www.", with: "") } ?? text
        case let .shortcut(name), let .group(name, _):
            return name
        }
    }

    var icon: NSImage {
        switch self {
        case let .app(path), let .folder(path), let .script(path):
            return NSWorkspace.shared.icon(forFile: path)
        case .url:
            return Self.symbol("globe")
        case .shortcut:
            return Self.symbol("bolt.circle.fill")
        case let .group(_, items):
            return items.first?.icon ?? Self.symbol("square.stack.fill")
        }
    }

    var isGroup: Bool {
        if case .group = self { return true }
        return false
    }

    var appURL: URL? {
        if case let .app(path) = self { return URL(fileURLWithPath: path) }
        return nil
    }

    /// The running instance of an app item.
    var runningApp: NSRunningApplication? {
        guard let url = appURL?.standardizedFileURL else { return nil }
        return NSWorkspace.shared.runningApplications.first { $0.bundleURL?.standardizedFileURL == url }
    }

    /// Whether the item's file is still there (URLs and shortcuts always are).
    var exists: Bool {
        switch self {
        case let .app(path), let .folder(path), let .script(path): return FileManager.default.fileExists(atPath: path)
        case .url, .shortcut, .group: return true
        }
    }

    private static func symbol(_ name: String) -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: 44, weight: .regular)
            .applying(.init(paletteColors: [.white]))
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) ?? NSImage()
    }

    /// Opens the item. Apps are launched or brought to the front; `completion` gets the running app.
    func open(completion: @escaping (NSRunningApplication?) -> Void = { _ in }) {
        switch self {
        case let .app(path):
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init()) { running, _ in
                DispatchQueue.main.async { completion(running) }
            }
        case let .url(text):
            if let url = URL(string: text) { NSWorkspace.shared.open(url) }
        case let .folder(path):
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        case let .script(path):
            Self.run("/bin/zsh", [path], directory: URL(fileURLWithPath: path).deletingLastPathComponent())
        case let .shortcut(name):
            Self.run("/usr/bin/shortcuts", ["run", name], directory: nil)
        case .group:
            break // groups are entered with →, never opened
        }
    }

    /// Runs a command detached from the launcher; its output is discarded.
    private static func run(_ executable: String, _ arguments: [String], directory: URL?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}
