import Foundation

/// Export CSV proche du format d'export Discogs.
enum CSVExporter {
    static func export(_ records: [Record], fileName: String) throws -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = ["Catalog#,Artist,Title,Label,Format,Rating,Released,release_id,Genres,Date Added,Lists,Notes"]
        for r in records.sorted(by: { $0.artist.localizedCaseInsensitiveCompare($1.artist) == .orderedAscending }) {
            let fields: [String] = [
                r.catno, r.artist, r.title, r.label, r.format,
                r.rating > 0 ? String(r.rating) : "",
                r.year > 0 ? String(r.year) : "",
                String(r.releaseId),
                r.genres.joined(separator: ", "),
                formatter.string(from: r.dateAdded),
                r.lists.map(\.name).joined(separator: ", "),
                r.note
            ]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func escape(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
