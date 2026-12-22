import AppKit

/// What a key press in the history panel does.
public enum PanelCommand: Equatable, Sendable {
    case moveSelection(Int)
    /// Adds the next row up or down to a selection of several entries.
    case extendSelection(Int)
    case paste(PasteMode)
    case copyOnly
    /// Pastes the entry at this position of the visible list (0-based).
    case pasteIndex(Int)
    case togglePin
    case delete
    case showActions
    /// Shows the selected image large, or closes it.
    case toggleImage
    case cycleKindFilter
    case openSettings
    case escape
}

/// Maps key presses to panel commands. Anything it returns nil for goes to the search field.
public enum KeyRouter {
    private enum Key {
        static let returnKey: UInt16 = 36
        static let keypadEnter: UInt16 = 76
        static let escape: UInt16 = 53
        static let up: UInt16 = 126
        static let down: UInt16 = 125
        static let delete: UInt16 = 51
        /// The comma key of a US keyboard.
        static let comma: UInt16 = 43
    }

    /// `characters` should be the event's charactersIgnoringModifiers, so letter shortcuts follow the
    /// keyboard layout rather than the key position.
    public static func command(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) -> PanelCommand? {
        let modifiers = modifiers.intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])

        switch keyCode {
        case Key.returnKey, Key.keypadEnter:
            switch modifiers {
            case []: return .paste(.original)
            case .shift: return .paste(.plainText)
            case .command: return .copyOnly
            default: return nil
            }
        case Key.escape:
            return modifiers.isEmpty ? .escape : nil
        case Key.up, Key.down:
            let step = keyCode == Key.up ? -1 : 1
            switch modifiers {
            case []: return .moveSelection(step)
            case .shift: return .extendSelection(step)
            default: return nil
            }
        case Key.delete:
            return modifiers == .command ? .delete : nil
        default:
            break
        }

        guard modifiers == .command, let character = characters?.lowercased(), character.count == 1 else { return nil }
        switch character {
        case "1", "2", "3", "4", "5", "6", "7", "8", "9":
            return .pasteIndex(Int(character)! - 1)
        case "p":
            return .togglePin
        case "k":
            return .showActions
        case "y":
            return .toggleImage
        case "t":
            return .cycleKindFilter
        case ",":
            return .openSettings
        default:
            // With a layout such as Turkish Q on a US keyboard, the key printed "," types a letter like "ö".
            return keyCode == Key.comma && !character.allSatisfy(\.isASCII) ? .openSettings : nil
        }
    }
}
