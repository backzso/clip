import Foundation
import Vision

/// Reads the text in an image.
public protocol TextRecognizer: Sendable {
    /// The lines of text found in the image file, joined with newlines; empty when there is none.
    /// Takes a while: call it off the main thread.
    func recognizeText(in imageURL: URL) throws -> String
}

/// Reads text with Apple's Vision framework, on this Mac, in Turkish and English.
public struct VisionTextRecognizer: TextRecognizer {
    public init() {}

    public func recognizeText(in imageURL: URL) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["tr-TR", "en-US"]
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(url: imageURL).perform([request])
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }
}
