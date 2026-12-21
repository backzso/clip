import ClipCore
import Foundation

/// Reads the text in stored images one at a time, in the background, so search can find images by it.
/// Each image is read once; one that cannot be read is marked read with no text.
@MainActor
final class RecognitionQueue {
    private let store: ClipStore
    private let recognizer: TextRecognizer
    /// Called after an image's text is stored, so the list can show it.
    var onRecognized: (() -> Void)?
    /// The reading in progress, if any.
    private(set) var running: Task<Void, Never>?
    private var wokenWhileRunning = false

    init(store: ClipStore, recognizer: TextRecognizer = VisionTextRecognizer()) {
        self.store = store
        self.recognizer = recognizer
    }

    /// Reads the images that wait, unless it is reading already. Call at launch and after each copy.
    func wake() {
        guard running == nil else {
            wokenWhileRunning = true
            return
        }
        running = Task { [weak self] in
            await self?.readWaitingImages()
            self?.running = nil
        }
    }

    private func readWaitingImages() async {
        var tried: Set<ClipID> = []
        repeat {
            wokenWhileRunning = false
            while let id = try? await store.imagesAwaitingRecognition(limit: 1).first, !tried.contains(id) {
                tried.insert(id)
                let url = try? await store.detail(id)?.imageFileURL
                let text = await Self.read(url, with: recognizer)
                try? await store.setRecognizedText(text, for: id)
                onRecognized?()
            }
        } while wokenWhileRunning
    }

    /// Reads off the main thread, at low priority. No file, or a failure, gives no text.
    private nonisolated static func read(_ url: URL?, with recognizer: TextRecognizer) async -> String {
        guard let url else { return "" }
        return await Task.detached(priority: .utility) {
            (try? recognizer.recognizeText(in: url)) ?? ""
        }.value
    }
}
