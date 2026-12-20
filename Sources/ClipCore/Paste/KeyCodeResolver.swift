import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Finds the key that types a character on the current keyboard layout. Shortcuts follow the
/// character, not the key position: on a Turkish F keyboard "V" sits where QWERTY has "C".
public enum KeyCodeResolver {
    /// The QWERTY position of "V", used when no layout types the character.
    public static let ansiV: CGKeyCode = 9

    /// The first key code (0 through 127) whose output is `character`, ignoring case.
    public static func keyCode(for character: Character, translate: (CGKeyCode) -> String?) -> CGKeyCode? {
        let wanted = String(character).lowercased()
        for code in CGKeyCode(0)...CGKeyCode(127) where translate(code)?.lowercased() == wanted {
            return code
        }
        return nil
    }

    /// Looks in the current layout, then in the current Latin (ASCII-capable) layout, then falls back to
    /// the QWERTY position. Text Input Sources must be used on the main thread.
    @MainActor
    public static func currentKeyCode(for character: Character) -> CGKeyCode {
        let sources = [TISCopyCurrentKeyboardLayoutInputSource(), TISCopyCurrentASCIICapableKeyboardLayoutInputSource()]
        for source in sources {
            guard let source = source?.takeRetainedValue(), let translate = translator(for: source) else { continue }
            if let code = keyCode(for: character, translate: translate) {
                return code
            }
        }
        return ansiV
    }

    /// Translates a key code as it would be typed with Command held, which is how apps match shortcuts.
    private static func translator(for source: TISInputSource) -> ((CGKeyCode) -> String?)? {
        guard let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        let keyboardType = UInt32(LMGetKbdType())
        let commandState = UInt32((cmdKey >> 8) & 0xFF)
        return { code in
            layoutData.withUnsafeBytes { buffer -> String? in
                guard let layout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
                var deadKeyState: UInt32 = 0
                var characters = [UniChar](repeating: 0, count: 4)
                var length = 0
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), commandState, keyboardType,
                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, characters.count, &length, &characters
                )
                guard status == noErr, length > 0 else { return nil }
                return String(utf16CodeUnits: characters, count: length)
            }
        }
    }
}
