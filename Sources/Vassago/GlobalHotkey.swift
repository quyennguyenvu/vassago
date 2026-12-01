import Carbon.HIToolbox
import Foundation
import VassagoEngine

/// Registers one shortcut with macOS. This needs no permission and no key hook.
final class GlobalHotkey {
    /// Called on the main thread when the shortcut is pressed.
    var onPress: () -> Void = {}

    private let id: UInt32
    private var registration: EventHotKeyRef?

    /// `id` tells this hotkey's presses from another's, so each hotkey of the app has its own.
    init(id: UInt32) {
        self.id = id
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // A press made while a menu is open arrives only once the menu has closed.
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, context in
                let hotkey = Unmanaged<GlobalHotkey>.fromOpaque(context!).takeUnretainedValue()
                var key = EventHotKeyID()
                _ = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &key)
                // Another hotkey's press goes on to that one's handler.
                guard key.id == hotkey.id else { return OSStatus(eventNotHandledErr) }
                // Out of the event handler first: the press opens a menu, which runs an event loop of its own.
                DispatchQueue.main.async { hotkey.onPress() }
                return noErr
            },
            1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
        if status != noErr { Diagnostics.note("[hotkey] no handler for the press: status \(status)") }
    }

    var isRegistered: Bool {
        registration != nil
    }

    /// False when macOS refuses the shortcut. Nothing is registered then. Without `noted`, only a refusal
    /// leaves a diagnostics line.
    func register(_ hotkey: Hotkey, noted: Bool = true) -> Bool {
        unregister()
        var modifiers = 0
        if hotkey.modifiers.contains(.control) { modifiers |= controlKey }
        if hotkey.modifiers.contains(.option) { modifiers |= optionKey }
        if hotkey.modifiers.contains(.shift) { modifiers |= shiftKey }
        if hotkey.modifiers.contains(.command) { modifiers |= cmdKey }
        let key = EventHotKeyID(signature: 0x5641_5353, id: id)
        let status = RegisterEventHotKey(
            UInt32(hotkey.keyCode), UInt32(modifiers), key, GetEventDispatcherTarget(), 0, &registration)
        if status != noErr {
            Diagnostics.note("[hotkey] macOS refused \(hotkey.name): status \(status)")
        } else if noted {
            Diagnostics.note("[hotkey] registered \(hotkey.name)")
        }
        return status == noErr
    }

    func unregister() {
        if let registration { UnregisterEventHotKey(registration) }
        registration = nil
    }
}
