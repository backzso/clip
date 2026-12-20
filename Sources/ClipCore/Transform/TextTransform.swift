import Foundation

/// A conversion of an entry's text that is pasted instead of the entry itself. The entry stays as it is.
public enum TextTransform: CaseIterable, Hashable, Sendable {
    case formatJSON
    case minifyJSON
    case decodeBase64
    case encodeBase64
    case decodeURL
    case encodeURL
    case unixTimeToDate

    /// The converted text, or nil when the transform does not apply to this text.
    public func apply(to text: String, timeZone: TimeZone = .current) -> String? {
        switch self {
        case .formatJSON: Self.isJSONContainer(text) ? Self.reflowJSON(text, pretty: true) : nil
        case .minifyJSON: Self.isJSONContainer(text) ? Self.reflowJSON(text, pretty: false) : nil
        case .decodeBase64: Self.decodeBase64(text)
        case .encodeBase64: Data(text.utf8).base64EncodedString()
        case .decodeURL: Self.decodeURL(text)
        case .encodeURL: text.addingPercentEncoding(withAllowedCharacters: Self.unreserved)
        case .unixTimeToDate: Self.date(fromUnixTime: text, timeZone: timeZone)
        }
    }

    /// The transforms worth offering for this text: those that apply and change it.
    public static func available(for text: String) -> [TextTransform] {
        guard !text.isEmpty, text.utf8.count <= ClipLimits.maxTransformBytes else { return [] }
        return allCases.filter { transform in
            switch transform {
            case .encodeBase64, .encodeURL:
                return true
            default:
                guard let result = transform.apply(to: text) else { return false }
                return result != text
            }
        }
    }

    // MARK: JSON

    /// True for a valid JSON object or array. A bare number or string is not worth formatting.
    private static func isJSONContainer(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first, first == "{" || first == "[" else { return false }
        return (try? JSONSerialization.jsonObject(with: Data(trimmed.utf8), options: [.fragmentsAllowed])) != nil
    }

    /// Rewrites the whitespace of valid JSON without parsing it, so keys keep their order and
    /// numbers keep their exact spelling. Strings are copied as they are.
    private static func reflowJSON(_ text: String, pretty: Bool) -> String {
        let characters = Array(text.trimmingCharacters(in: .whitespacesAndNewlines))
        var output = ""
        var depth = 0
        var inString = false
        var escaped = false

        func newline() {
            guard pretty else { return }
            output.append("\n")
            output.append(String(repeating: "  ", count: depth))
        }

        var index = 0
        while index < characters.count {
            let character = characters[index]
            if inString {
                output.append(character)
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
            } else {
                switch character {
                case "\"":
                    inString = true
                    output.append(character)
                case "{", "[":
                    var next = index + 1
                    while next < characters.count, characters[next].isWhitespace { next += 1 }
                    let close: Character = character == "{" ? "}" : "]"
                    if next < characters.count, characters[next] == close {
                        // An empty object or array stays on one line.
                        output.append(character)
                        output.append(close)
                        index = next
                    } else {
                        output.append(character)
                        depth += 1
                        newline()
                    }
                case "}", "]":
                    depth -= 1
                    newline()
                    output.append(character)
                case ",":
                    output.append(character)
                    newline()
                case ":":
                    output.append(pretty ? ": " : ":")
                default:
                    if !character.isWhitespace { output.append(character) }
                }
            }
            index += 1
        }
        return output
    }

    // MARK: Base64

    /// Standard or URL-safe Base64, with or without padding and line breaks, that decodes to readable text.
    private static func decodeBase64(_ text: String) -> String? {
        var encoded = text.filter { !$0.isWhitespace }
        let alphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/-_=")
        guard encoded.count >= 4, encoded.allSatisfy(alphabet.contains) else { return nil }
        encoded = encoded.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        switch encoded.count % 4 {
        case 1: return nil
        case 2: encoded += "=="
        case 3: encoded += "="
        default: break
        }
        guard let data = Data(base64Encoded: encoded),
              let decoded = String(data: data, encoding: .utf8), !decoded.isEmpty,
              decoded.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .control || "\n\r\t".unicodeScalars.contains($0) })
        else { return nil }
        return decoded
    }

    // MARK: URLs

    /// Letters, digits and - . _ ~ stay as they are; everything else is percent-encoded.
    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    /// Decodes percent-encoding, and + as a space. Text without a %XX sequence is not URL-encoded.
    private static func decodeURL(_ text: String) -> String? {
        guard text.contains(#/%[0-9A-Fa-f]{2}/#) else { return nil }
        return text.replacingOccurrences(of: "+", with: " ").removingPercentEncoding
    }

    // MARK: Unix time

    /// 10 digits are seconds and 13 digits milliseconds since 1970, between 2001 and 2100.
    private static func date(fromUnixTime text: String, timeZone: TimeZone) -> String? {
        let digits = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard digits.count == 10 || digits.count == 13, digits.allSatisfy(\.isASCII),
              let value = Int64(digits) else { return nil }
        let seconds = digits.count == 13 ? value / 1000 : value
        guard (978_307_200..<4_102_444_800).contains(seconds) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(seconds)))
    }
}
