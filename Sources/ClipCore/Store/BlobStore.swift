import CryptoKit
import Foundation

/// Large data and image files, named by the SHA-256 of their content. Files are readable only by the user.
struct BlobStore {
    let directory: URL

    init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createPrivateDirectory(at: directory)
    }

    /// Writes the data unless a file with the same content already exists, and returns its name.
    func write(_ data: Data) throws -> String {
        let name = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let url = url(for: name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.writePrivateFile(data, to: url)
        }
        return name
    }

    func read(_ name: String) throws -> Data {
        try Data(contentsOf: url(for: name))
    }

    func url(for name: String) -> URL {
        directory.appendingPathComponent(name, isDirectory: false)
    }

    func remove(_ name: String) {
        try? FileManager.default.removeItem(at: url(for: name))
    }
}

extension FileManager {
    /// Creates the directory (and parents) if needed and makes it accessible only to the user (0700).
    func createPrivateDirectory(at url: URL) throws {
        try createDirectory(at: url, withIntermediateDirectories: true)
        try setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }

    /// Writes a file readable and writable only by the user (0600).
    func writePrivateFile(_ data: Data, to url: URL) throws {
        guard createFile(atPath: url.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])
        }
    }
}
