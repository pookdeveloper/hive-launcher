import AppKit
import CoreGraphics

/// Moves the mouse pointer to the centre of an app's frontmost window.
/// Needs no permission: window bounds come from the window list, the warp from CoreGraphics.
enum MouseMover {
    /// Retries for a short while because a launching or activating app may not have a window yet.
    static func moveToFrontWindow(of app: NSRunningApplication, attemptsLeft: Int = 20) {
        if let center = frontWindowCenter(pid: app.processIdentifier) {
            CGWarpMouseCursorPosition(center)
            CGAssociateMouseAndMouseCursorPosition(1) // avoid the brief freeze after a warp
            return
        }
        guard attemptsLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            moveToFrontWindow(of: app, attemptsLeft: attemptsLeft - 1)
        }
    }

    /// Window list is ordered front to back; take the first normal (layer 0), visible window of the app.
    /// Bounds use global top-left coordinates, the same space CGWarpMouseCursorPosition expects.
    private static func frontWindowCenter(pid: pid_t) -> CGPoint? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return nil }
        for window in windows {
            guard (window[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width > 50, bounds.height > 50 else { continue }
            return CGPoint(x: bounds.midX, y: bounds.midY)
        }
        return nil
    }
}
