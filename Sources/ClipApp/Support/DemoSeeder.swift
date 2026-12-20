#if DEBUG
import ClipCore
import Foundation

/// Fills a store with sample entries for performance checks: launch with --seed-demo-items N
/// (and -storePath <dir> to keep them out of the real history).
enum DemoSeeder {
    static func seedIfRequested(into store: ClipStore) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "--seed-demo-items"),
              arguments.indices.contains(flag + 1), let count = Int(arguments[flag + 1]), count > 0
        else { return }
        Task.detached(priority: .utility) {
            let start = ContinuousClock.now
            let words = ["kelime", "şifre", "kapı", "rapor", "fatura", "toplantı", "adres", "kod", "deneme", "liste"]
            let now = Date()
            let clips: [(ClassifiedClip, ClipSource, Date)] = (0..<count).compactMap { index in
                let text = index % 10 == 0
                    ? "https://example.com/demo/\(index)"
                    : "Demo \(index) \(words[index % words.count]) \(words[(index / 7) % words.count]) satır \(index * 31)"
                let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
                    PasteboardRepresentation(type: PasteboardTypes.plainText, data: Data(text.utf8)),
                ])])
                guard let clip = Classifier.classify(snapshot) else { return nil }
                return (clip, ClipSource(bundleIdentifier: "com.apple.TextEdit", name: "TextEdit"),
                        now.addingTimeInterval(-Double(index) * 60))
            }
            try? await store.record(contentsOf: clips)
            PerfLog.measure("seed.done", since: start)
        }
    }
}
#endif
