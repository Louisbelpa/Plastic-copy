import Foundation

/// Rapproche un morceau reconnu (titre + artiste) des titres d'un disque Discogs.
enum TrackMatcher {
    static func normalize(_ text: String) -> String {
        var t = text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
        // « (Remastered 2011) », « [Live] »
        t = t.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
        // « - 2011 Remaster », « - Mono Version »
        t = t.replacingOccurrences(of: #"\s+-\s+.*(remaster|version|mix|edit|live|mono|stereo).*$"#,
                                   with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: "&", with: " and ")
        t = t.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        if t.hasPrefix("the ") { t.removeFirst(4) }
        return t
    }

    static func primaryArtist(_ artist: String) -> String {
        var result = artist
        for separator in [" feat.", " feat ", " ft.", " featuring ", ", ", " x ", " & "] {
            if let range = result.range(of: separator, options: .caseInsensitive) {
                result = String(result[..<range.lowerBound])
            }
        }
        return result
    }

    static func artistMatches(_ recognized: String, _ discogs: String) -> Bool {
        let a = normalize(primaryArtist(recognized))
        let b = normalize(discogs)
        guard !a.isEmpty, !b.isEmpty else { return false }
        return a == b || b.contains(a) || a.contains(b)
    }

    static func index(of title: String, in tracks: [StoredTrack]) -> Int? {
        let t = normalize(title)
        guard !t.isEmpty else { return nil }
        if let exact = tracks.firstIndex(where: { normalize($0.title) == t }) { return exact }
        return tracks.firstIndex { track in
            let n = normalize(track.title)
            return n.count >= 4 && t.count >= 4 && (n.contains(t) || t.contains(n))
        }
    }
}
