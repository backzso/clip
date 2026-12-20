import Carbon.HIToolbox
import ClipCore

/// A system-wide shortcut registered with Carbon. It needs no permission.
final class GlobalHotKey {
    enum RegistrationError: Error {
        /// Another app already holds this shortcut.
        case alreadyTaken
        case failed(OSStatus)
    }

    private static let signature: OSType = 0x434C_4950 // "CLIP"
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var handler: (() -> Void)?

    func register(_ combo: HotKeyCombo, handler: @escaping () -> Void) throws {
        unregister()
        self.handler = handler

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue().handler?()
            return noErr
        }, 1, &eventType, context, &handlerRef)
        guard installStatus == noErr else {
            unregister()
            throw RegistrationError.failed(installStatus)
        }

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode, combo.modifiers, EventHotKeyID(signature: Self.signature, id: 1),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &ref
        )
        guard status == noErr, let ref else {
            unregister()
            throw status == OSStatus(eventHotKeyExistsErr) ? RegistrationError.alreadyTaken : RegistrationError.failed(status)
        }
        hotKeyRef = ref
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
        handler = nil
    }

    deinit {
        unregister()
    }
}
