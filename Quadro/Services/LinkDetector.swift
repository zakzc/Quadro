import Foundation

/// Finds http and https links in card text (spec R9). Other schemes are never linked.
enum LinkDetector {
    private static let allowedSchemes: Set<String> = ["http", "https"]

    // Immutable after creation; `NSDataDetector` matching is safe to call from any thread.
    nonisolated(unsafe) private static let detector: NSDataDetector = {
        do {
            return try NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        } catch {
            preconditionFailure("Link detector could not be created: \(error.localizedDescription)")
        }
    }()

    /// Links in `text` with their ranges, http(s) only.
    private static func matches(in text: String) -> [(range: NSRange, url: URL)] {
        let whole = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, options: [], range: whole).compactMap { match in
            guard let url = match.url, let scheme = url.scheme?.lowercased(), allowedSchemes.contains(scheme)
            else { return nil }
            return (match.range, url)
        }
    }

    /// The http(s) links in `text`, in order.
    static func links(in text: String) -> [URL] {
        matches(in: text).map(\.url)
    }

    /// `text` with each http(s) link marked as a link attribute.
    static func attributedText(_ text: String) -> AttributedString {
        var attributed = AttributedString(text)
        for match in matches(in: text) {
            if let range = Range(match.range, in: attributed) {
                attributed[range].link = match.url
            }
        }
        return attributed
    }
}
