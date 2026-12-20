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

import AppKit

extension HotKeyCombo {
    /// The shortcut for a key press, or nil when it holds none of Command, Option and Control
    /// (a plain or Shift-only key would block typing everywhere).
    public static func from(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> HotKeyCombo? {
        let flags = modifiers.intersection([.command, .option, .control, .shift])
        guard !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
        var carbon = 0
        if flags.contains(.command) { carbon |= cmdKey }
        if flags.contains(.shift) { carbon |= shiftKey }
        if flags.contains(.option) { carbon |= optionKey }
        if flags.contains(.control) { carbon |= controlKey }
        return HotKeyCombo(keyCode: UInt32(keyCode), modifiers: UInt32(carbon))
    }

    public var modifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        return flags
    }

    /// For example "⇧⌘V": modifiers in the order macOS menus use, then the key.
    public func displayString(keyName: String) -> String {
        let flags = modifierFlags
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text + keyName.uppercased()
    }
}
