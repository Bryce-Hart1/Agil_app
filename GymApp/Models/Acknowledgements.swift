import Foundation

// CLAUDE  Date 12/17/2026
// The credits the Settings > Acknowledgements screen shows (science_based_programming.md 5.1, T9):
// one entry per third-party work Agil ships. Today that is the body map artwork, whose text is
// `BodyMapArt.attribution` from the active art pack (the Apache-2.0 notice plus our modification
// statement). A pack with no attribution (our own art) yields no credit, and the whole Settings row
// disappears when the list is empty. Pure, so the rules can be checked without a view.
struct AcknowledgementCredit: Identifiable, Hashable {
    let id: String
    let title: String
    /// A short line under the credit, e.g. which pack it is.
    let caption: String?
    /// The notice, verbatim. It is shown as written because the license asks for it as written.
    let text: String

    /// The web links inside `text`, in order, for the tappable rows under it.
    var links: [URL] { Acknowledgements.links(in: text) }
}

enum Acknowledgements {

    /// The body map art credit, or none when the pack has no attribution (nil, or only blank space).
    static func bodyMapCredit(attribution: String?, packName: String) -> AcknowledgementCredit? {
        guard let attribution,
              !attribution.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return AcknowledgementCredit(id: "body-map-art", title: "Body map artwork",
                                     caption: "Art pack: \(packName)",
                                     text: attribution.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Every web link in `text`, in order, without repeats. Only http and https count.
    static func links(in text: String) -> [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<URL>()
        var result: [URL] = []
        detector.enumerateMatches(in: text, options: [], range: range) { match, _, _ in
            guard let url = match?.url, let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https", seen.insert(url).inserted else { return }
            result.append(url)
        }
        return result
    }

    /// "github.com/vulovix/body-muscles": a link as a person would read it, without the scheme.
    static func displayText(for url: URL) -> String {
        var text = url.absoluteString
        for prefix in ["https://", "http://"] where text.lowercased().hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
        }
        return text.hasSuffix("/") ? String(text.dropLast()) : text
    }
}
