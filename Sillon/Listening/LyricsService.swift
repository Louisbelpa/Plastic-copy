import Foundation

struct LyricLine: Hashable, Identifiable {
    let id: Int
    let time: TimeInterval
    let text: String
}

struct Lyrics: Equatable {
    let lines: [LyricLine]
    let plain: String?
    var isSynced: Bool { !lines.isEmpty }

    /// Index de la ligne en cours à la position donnée (secondes depuis le début du morceau).
    func currentIndex(at position: TimeInterval) -> Int? {
        lines.lastIndex { $0.time <= position }
    }
}

/// Paroles via LRCLIB (https://lrclib.net) : base ouverte et gratuite, sans clé.
enum LyricsService {
    private struct Entry: Decodable {
        let syncedLyrics: String?
        let plainLyrics: String?
    }

    static func fetch(title: String, artist: String, album: String?, duration: Int) async -> Lyrics? {
        if let album, !album.isEmpty, duration > 0,
           let entry: Entry = await get("/api/get", [
               "track_name": title, "artist_name": artist, "album_name": album, "duration": String(duration)
           ]), let lyrics = make(entry) {
            return lyrics
        }
        guard let results: [Entry] = await get("/api/search", ["track_name": title, "artist_name": artist]) else { return nil }
        let best = results.first { !($0.syncedLyrics ?? "").isEmpty } ?? results.first
        return best.flatMap(make)
    }

    private static func make(_ entry: Entry) -> Lyrics? {
        let lines = parse(entry.syncedLyrics ?? "")
        let plain = entry.plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines)
        if lines.isEmpty && (plain ?? "").isEmpty { return nil }
        return Lyrics(lines: lines, plain: plain)
    }

    private static func get<T: Decodable>(_ path: String, _ params: [String: String]) async -> T? {
        var components = URLComponents(string: "https://lrclib.net" + path)!
        components.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("SillonApp/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static let linePattern = try! NSRegularExpression(pattern: #"^\[(\d+):(\d+(?:\.\d+)?)\](.*)$"#)

    /// Format LRC : « [01:23.45] paroles ».
    static func parse(_ lrc: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            let range = NSRange(raw.startIndex..., in: raw)
            guard let match = linePattern.firstMatch(in: raw, range: range),
                  let m = Range(match.range(at: 1), in: raw),
                  let s = Range(match.range(at: 2), in: raw),
                  let t = Range(match.range(at: 3), in: raw) else { continue }
            let time = (Double(raw[m]) ?? 0) * 60 + (Double(raw[s]) ?? 0)
            let text = raw[t].trimmingCharacters(in: .whitespaces)
            lines.append(LyricLine(id: lines.count, time: time, text: text.isEmpty ? "♪" : text))
        }
        return lines
    }
}
