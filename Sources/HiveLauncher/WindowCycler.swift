import AppKit
import ApplicationServices

/// Brings an app's next window to the front through the Accessibility API.
/// macOS asks the user for Accessibility permission the first time this is used.
enum WindowCycler {
    @discardableResult
    static func isTrusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    /// macOS shows its prompt only once per app identity, and every unsigned build is a new identity
    /// whose old entry silently stops working, so also open the Accessibility pane itself.
    static func requestAccess() {
        isTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Raises the app's backmost window, so repeating it walks through all of them.
    /// Returns false when there is nothing to cycle (one window, no permission).
    @discardableResult
    static func raiseNextWindow(of app: NSRunningApplication) -> Bool {
        guard isTrusted(prompt: true) else { return false }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return false }
        let cyclable = windows.filter { !isMinimized($0) }
        guard cyclable.count > 1, let target = cyclable.last else { return false }
        AXUIElementPerformAction(target, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        app.activate()
        return true
    }

    private static func isMinimized(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &value)
        return (value as? Bool) ?? false
    }
}
