import AppKit
import ApplicationServices

/// What the hive shows under running apps: how many windows they have and their Dock badge.
struct AppStatus {
    /// Normal windows per process, from the window list (no permission needed).
    let windowCounts: [pid_t: Int]
    /// Dock badge text per app name ("3", "•"); empty without Accessibility permission.
    let badges: [String: String]

    static func snapshot() -> AppStatus {
        AppStatus(windowCounts: windowCounts(), badges: WindowCycler.isTrusted(prompt: false) ? dockBadges() : [:])
    }

    func windows(of app: NSRunningApplication?) -> Int? {
        app.map { windowCounts[$0.processIdentifier] ?? 0 }
    }

    private static func windowCounts() -> [pid_t: Int] {
        let options: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [:] }
        var counts: [pid_t: Int] = [:]
        for window in windows {
            guard let pid = window[kCGWindowOwnerPID as String] as? pid_t,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width > 50, bounds.height > 50 else { continue }
            counts[pid, default: 0] += 1
        }
        return counts
    }

    /// Reads the badge ("status label") of every Dock item through the Accessibility API.
    private static func dockBadges() -> [String: String] {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return [:]
        }
        var badges: [String: String] = [:]
        for list in children(of: AXUIElementCreateApplication(dock.processIdentifier)) {
            for item in children(of: list) {
                guard let title = string(item, kAXTitleAttribute), let label = string(item, "AXStatusLabel"),
                      !label.isEmpty else { continue }
                badges[title] = label
            }
        }
        return badges
    }

    private static func children(of element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value)
        return value as? [AXUIElement] ?? []
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value as? String
    }
}
