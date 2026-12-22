#if DEBUG
import AppKit
import ClipCore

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

    /// With --seed-demo-image, adds one picture with text in it, for checking text recognition: the PNG at the
    /// path given after the flag, or a drawn one.
    static func seedImageIfRequested(into store: ClipStore, then done: @escaping @MainActor () -> Void) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "--seed-demo-image") else { return }
        let file = arguments.indices.contains(flag + 1) ? FileManager.default.contents(atPath: arguments[flag + 1]) : nil
        let image = NSImage(size: NSSize(width: 640, height: 200), flipped: false) { rect in
            NSColor.white.setFill()
            rect.fill()
            ("Fatura Toplamı 1.250 TL\nKargo takip: TR4821" as NSString).draw(
                at: NSPoint(x: 24, y: 50),
                withAttributes: [.font: NSFont.systemFont(ofSize: 40), .foregroundColor: NSColor.black]
            )
            return true
        }
        guard let tiff = image.tiffRepresentation,
              let png = file ?? NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]),
              let clip = Classifier.classify(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
                  PasteboardRepresentation(type: PasteboardTypes.png, data: png),
              ])]))
        else { return }
        Task {
            _ = try? await store.record(clip, source: ClipSource(bundleIdentifier: "com.apple.Preview", name: "Preview"),
                                        at: Date())
            await done()
        }
    }
}
#endif
