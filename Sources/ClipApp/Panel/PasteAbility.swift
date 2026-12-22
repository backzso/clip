/// What Return does in the panel right now.
enum PasteAbility {
    /// Clip presses Command-V in the app the user was in.
    case pastes
    /// Clip should paste but macOS has not allowed it yet, so it copies.
    case needsPermission
    /// Automatic pasting is off, so it copies.
    case copiesOnly

    init(autoPaste: Bool, isTrusted: Bool) {
        self = !autoPaste ? .copiesOnly : isTrusted ? .pastes : .needsPermission
    }
}
