import Foundation

// Modèles JSON de l'API Discogs (décodés avec .convertFromSnakeCase).

struct DiscogsIdentity: Decodable {
    let id: Int
    let username: String
}

struct DiscogsPagination: Decodable {
    let page: Int
    let pages: Int
    let items: Int
}

struct DiscogsArtistRef: Decodable, Hashable {
    let name: String
    let anv: String?
    let join: String?
}

struct DiscogsLabelRef: Decodable, Hashable {
    let name: String
    let catno: String?
}

struct DiscogsFormat: Decodable, Hashable {
    let name: String
    let qty: String?
    let descriptions: [String]?
    let text: String?
}

struct DiscogsBasicInformation: Decodable {
    let id: Int
    let title: String
    let year: Int?
    let thumb: String?
    let coverImage: String?
    let artists: [DiscogsArtistRef]?
    let labels: [DiscogsLabelRef]?
    let formats: [DiscogsFormat]?
    let genres: [String]?
    let styles: [String]?
    let masterId: Int?
}

struct DiscogsCollectionItem: Decodable {
    let id: Int
    let instanceId: Int
    let folderId: Int
    let rating: Int?
    let dateAdded: String?
    let basicInformation: DiscogsBasicInformation
}

struct DiscogsCollectionResponse: Decodable {
    let pagination: DiscogsPagination
    let releases: [DiscogsCollectionItem]
}

struct DiscogsWantItem: Decodable {
    let id: Int
    let rating: Int?
    let dateAdded: String?
    let basicInformation: DiscogsBasicInformation
}

struct DiscogsWantsResponse: Decodable {
    let pagination: DiscogsPagination
    let wants: [DiscogsWantItem]
}

struct DiscogsAddInstanceResponse: Decodable {
    let instanceId: Int
}

struct DiscogsCollectionValue: Decodable {
    let maximum: String
    let median: String
    let minimum: String
}

struct DiscogsCommunity: Decodable {
    struct Rating: Decodable { let count: Int; let average: Double }
    let have: Int?
    let want: Int?
    let rating: Rating?
}

struct DiscogsSearchResult: Decodable, Identifiable, Hashable {
    struct Community: Decodable, Hashable { let want: Int?; let have: Int? }
    let id: Int
    let type: String
    let title: String
    let year: String?
    let thumb: String?
    let coverImage: String?
    let country: String?
    let format: [String]?
    let label: [String]?
    let catno: String?
    let masterId: Int?
    let community: Community?

    /// Le titre de recherche est au format « Artiste - Titre ».
    var splitTitle: (artist: String, title: String) {
        if let range = title.range(of: " - ") {
            return (DiscogsText.cleanName(String(title[..<range.lowerBound])), String(title[range.upperBound...]))
        }
        return ("", title)
    }
}

struct DiscogsSearchResponse: Decodable {
    let pagination: DiscogsPagination
    let results: [DiscogsSearchResult]
}

struct DiscogsTrack: Decodable, Hashable {
    let position: String
    let title: String
    let duration: String?
    let type_: String?
}

struct DiscogsImage: Decodable, Hashable {
    let type: String
    let uri: String
}

struct DiscogsIdentifier: Decodable, Hashable {
    let type: String
    let value: String
    let description: String?
}

struct DiscogsRelease: Decodable {
    let id: Int
    let title: String
    let year: Int?
    let country: String?
    let released: String?
    let notes: String?
    let uri: String?
    let masterId: Int?
    let artists: [DiscogsArtistRef]?
    let labels: [DiscogsLabelRef]?
    let formats: [DiscogsFormat]?
    let genres: [String]?
    let styles: [String]?
    let tracklist: [DiscogsTrack]?
    let images: [DiscogsImage]?
    let identifiers: [DiscogsIdentifier]?
    let community: DiscogsCommunity?
    let lowestPrice: Double?
    let numForSale: Int?

    var primaryImage: String? {
        let img = images?.first(where: { $0.type == "primary" }) ?? images?.first
        guard let uri = img?.uri, !uri.isEmpty else { return nil }
        return uri
    }
}

struct DiscogsMasterVersion: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let format: String?
    let label: String?
    let catno: String?
    let country: String?
    let released: String?
    let thumb: String?
}

struct DiscogsMasterVersionsResponse: Decodable {
    let pagination: DiscogsPagination
    let versions: [DiscogsMasterVersion]
}

struct DiscogsPrice: Decodable, Hashable {
    let value: Double
    let currency: String
}

struct DiscogsMarketplaceStats: Decodable {
    let lowestPrice: DiscogsPrice?
    let numForSale: Int?
    let blockedFromSale: Bool?
}

/// Résumé commun utilisé pour créer / mettre à jour un disque local.
struct ReleaseSummary {
    let id: Int
    let title: String
    let artist: String
    let year: Int
    let thumb: String?
    let cover: String?
    let format: String
    let label: String
    let catno: String
    let genres: [String]
    let styles: [String]
    let masterId: Int?

    init(id: Int, title: String, artist: String, year: Int, thumb: String?, cover: String?,
         format: String, label: String, catno: String, genres: [String], styles: [String], masterId: Int?) {
        self.id = id
        self.title = title
        self.artist = artist
        self.year = year
        self.thumb = thumb
        self.cover = cover
        self.format = format
        self.label = label
        self.catno = catno
        self.genres = genres
        self.styles = styles
        self.masterId = masterId
    }

    init(_ b: DiscogsBasicInformation) {
        id = b.id
        title = b.title
        artist = DiscogsText.artistLine(b.artists)
        year = b.year ?? 0
        thumb = b.thumb
        cover = b.coverImage
        format = DiscogsText.formatLine(b.formats)
        label = b.labels?.first.map { DiscogsText.cleanName($0.name) } ?? ""
        catno = b.labels?.first?.catno ?? ""
        genres = b.genres ?? []
        styles = b.styles ?? []
        masterId = (b.masterId ?? 0) > 0 ? b.masterId : nil
    }

    init(_ r: DiscogsRelease) {
        id = r.id
        title = r.title
        artist = DiscogsText.artistLine(r.artists)
        year = r.year ?? 0
        let img = r.primaryImage
        thumb = img
        cover = img
        format = DiscogsText.formatLine(r.formats)
        label = r.labels?.first.map { DiscogsText.cleanName($0.name) } ?? ""
        catno = r.labels?.first?.catno ?? ""
        genres = r.genres ?? []
        styles = r.styles ?? []
        masterId = (r.masterId ?? 0) > 0 ? r.masterId : nil
    }
}

enum DiscogsText {
    /// Discogs ajoute « (2) » aux homonymes : on le retire pour l'affichage.
    static func cleanName(_ name: String) -> String {
        name.replacingOccurrences(of: #"\s\(\d+\)$"#, with: "", options: .regularExpression)
    }

    static func artistLine(_ artists: [DiscogsArtistRef]?) -> String {
        guard let artists, !artists.isEmpty else { return "Artiste inconnu" }
        var line = ""
        for (index, artist) in artists.enumerated() {
            let display = (artist.anv?.isEmpty == false) ? artist.anv! : artist.name
            line += cleanName(display)
            if index < artists.count - 1 {
                let join = (artist.join ?? "").trimmingCharacters(in: .whitespaces)
                line += (join.isEmpty || join == ",") ? ", " : " \(join) "
            }
        }
        return line
    }

    static func formatLine(_ formats: [DiscogsFormat]?) -> String {
        guard let formats, !formats.isEmpty else { return "" }
        return formats.map { f in
            var parts = [f.name]
            if let d = f.descriptions { parts += d }
            var s = parts.joined(separator: ", ")
            if let qty = f.qty, let n = Int(qty), n > 1 { s = "\(n)× " + s }
            return s
        }.joined(separator: " + ")
    }

    static let conditions = [
        "Mint (M)", "Near Mint (NM or M-)", "Very Good Plus (VG+)", "Very Good (VG)",
        "Good Plus (G+)", "Good (G)", "Fair (F)", "Poor (P)"
    ]

    static let currencies = ["EUR", "USD", "GBP", "CHF", "CAD", "AUD", "JPY", "SEK", "NZD", "MXN", "BRL", "ZAR"]
}
