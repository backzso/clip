import ClipCore
import Foundation

/// Reads the text in an image in a short-lived helper process: Clip started again with
/// --recognize-text <image>. The memory Vision takes is given back when the helper exits,
/// so Clip itself stays small.
struct ProcessTextRecognizer: TextRecognizer {
    static let helperFlag = "--recognize-text"

    let executable: URL
    let arguments: @Sendable (URL) -> [String]
    /// A helper that takes longer is stopped and the image counts as unreadable.
    var timeout: TimeInterval = 60

    enum Failure: Error {
        case exited(Int32)
        case timedOut
    }

    /// Clip itself as the helper.
    static func clipHelper() -> ProcessTextRecognizer? {
        guard let executable = Bundle.main.executableURL else { return nil }
        return ProcessTextRecognizer(executable: executable, arguments: { [helperFlag, $0.path] })
    }

    func recognizeText(in imageURL: URL) throws -> String {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments(imageURL)
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        try process.run()

        // Read while the helper runs, so a long text can't fill the pipe and stop it.
        let collected = CollectedOutput()
        let readAll = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            collected.data = output.fileHandleForReading.readDataToEndOfFile()
            readAll.signal()
        }

        if exited.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            _ = exited.wait(timeout: .now() + 2)
            throw Failure.timedOut
        }
        readAll.wait()
        guard process.terminationStatus == 0 else { throw Failure.exited(process.terminationStatus) }
        return String(decoding: collected.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// The helper's output, filled on a reading thread and read after it signals.
private final class CollectedOutput: @unchecked Sendable {
    var data = Data()
}

/// The helper side: reads the image named after --recognize-text, prints the text and exits.
/// Returns without doing anything when Clip was started normally.
enum TextRecognitionHelper {
    static func runIfRequested(arguments: [String] = CommandLine.arguments) {
        guard arguments.count == 3, arguments[1] == ProcessTextRecognizer.helperFlag else { return }
        let text = (try? VisionTextRecognizer().recognizeText(in: URL(fileURLWithPath: arguments[2]))) ?? ""
        FileHandle.standardOutput.write(Data(text.utf8))
        exit(0)
    }
}
