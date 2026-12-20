import Carbon.HIToolbox

/// A global shortcut as Carbon understands it: a virtual key code plus a Carbon modifier mask.
public struct HotKeyCombo: Equatable, Codable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Shift-Command plus the key that types "V" on the current keyboard layout.
    public static func defaultCombo(vKeyCode: UInt32) -> HotKeyCombo {
        HotKeyCombo(keyCode: vKeyCode, modifiers: UInt32(cmdKey | shiftKey))
    }
}
