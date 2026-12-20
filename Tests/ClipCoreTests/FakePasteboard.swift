import Foundation
@testable import ClipCore

/// A pasteboard double that records whether its data was read.
final class FakePasteboard: PasteboardSource {
    var changeCount = 0
    var types: [String] = []
    var strings: [String: String] = [:]
    var result: SnapshotReadResult = .empty
    private(set) var readSnapshotCallCount = 0
    private(set) var stringReadCount = 0

    func currentTypeIdentifiers() -> [String] { types }

    func string(forTypeIdentifier type: String) -> String? {
        stringReadCount += 1
        return strings[type]
    }

    func readSnapshot(maxBytes: Int) -> SnapshotReadResult {
        readSnapshotCallCount += 1
        return result
    }

    /// Simulates another app copying plain text.
    func copy(_ text: String, extraTypes: [String] = [], strings extraStrings: [String: String] = [:]) {
        changeCount += 1
        types = ["public.utf8-plain-text"] + extraTypes
        strings = extraStrings
        result = .snapshot(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.utf8-plain-text", data: Data(text.utf8)),
        ])]))
    }
}
