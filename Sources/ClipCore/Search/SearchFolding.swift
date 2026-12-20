import Foundation

/// Turns text into the form that search compares: lowercase, without accents and with
/// Turkish letters mapped to plain Latin ones, so "sifre" finds "Şifre" and "kapi" finds "kapı".
public enum SearchFolding {
    private static let posix = Locale(identifier: "en_US_POSIX")

    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: posix)
            .replacingOccurrences(of: "ı", with: "i")
    }

    /// The folded words of a query. Every word must appear in a match.
    public static func tokens(from query: String) -> [String] {
        fold(query)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }
}
