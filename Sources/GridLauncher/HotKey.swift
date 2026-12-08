import Carbon.HIToolbox

/// Global hotkey via Carbon. Needs no Accessibility permission and fires whichever app is active.
/// Unregistered when the instance is released.
final class HotKey {
    private static var pressActions: [UInt32: () -> Void] = [:]
    private static var releaseActions: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handlerInstalled = false

    private let id: UInt32
    private var ref: EventHotKeyRef?

    /// `onRelease` fires when the key (not the modifiers) is let go; used for key repeat.
    init(keyCode: Int, modifiers: Int, onRelease: (() -> Void)? = nil, action: @escaping () -> Void) {
        Self.installHandlerOnce()
        id = Self.nextID
        Self.nextID += 1
        Self.pressActions[id] = action
        Self.releaseActions[id] = onRelease
        let hotKeyID = EventHotKeyID(signature: OSType(0x47524C4E), id: id) // "GRLN"
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref)
        isRegistered = status == noErr
    }

    /// false when the combination is already taken (e.g. by macOS or another app).
    let isRegistered: Bool

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        Self.pressActions[id] = nil
        Self.releaseActions[id] = nil
    }

    private static func installHandlerOnce() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
                HotKey.releaseActions[hotKeyID.id]?()
            } else {
                HotKey.pressActions[hotKeyID.id]?()
            }
            return noErr
        }, specs.count, &specs, nil, nil)
    }
}
