import Carbon.HIToolbox

/// Keys that open the panel from any app.
enum Shortcut: String, Codable, CaseIterable {
    case none = "None"
    case controlOptionT = "⌃⌥T"
    case optionCommandT = "⌥⌘T"
    case controlOptionSpace = "⌃⌥Space"

    fileprivate var keys: (code: Int, modifiers: Int)? {
        switch self {
        case .none: nil
        case .controlOptionT: (kVK_ANSI_T, controlKey | optionKey)
        case .optionCommandT: (kVK_ANSI_T, optionKey | cmdKey)
        case .controlOptionSpace: (kVK_Space, controlKey | optionKey)
        }
    }
}

/// Listens for one shortcut in every app. Carbon is still the only way that needs no extra permission.
final class ShortcutListener {
    private var hotKey: EventHotKeyRef?
    private let onPress: () -> Void

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, listener in
            guard let listener else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                Unmanaged<ShortcutListener>.fromOpaque(listener).takeUnretainedValue().onPress()
            }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    func listen(for shortcut: Shortcut) {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        guard let keys = shortcut.keys else { return }
        let id = EventHotKeyID(signature: 0x54534F52, id: 1) // "TSOR"
        let status = RegisterEventHotKey(UInt32(keys.code), UInt32(keys.modifiers), id, GetApplicationEventTarget(), 0, &hotKey)
        if status != noErr { NSLog("Could not register the shortcut \(shortcut.rawValue): \(status)") }
    }
}
