import Foundation
import SwiftData

/// Un disque connu localement : dans la collection, la wishlist, ou simplement annoté / rangé dans une liste.
@Model
final class Record {
    @Attribute(.unique) var releaseId: Int
    var instanceId: Int?
    var folderId: Int?
    var title: String
    var artist: String
    var year: Int
    var thumbURL: String?
    var coverURL: String?
    var format: String
    var label: String
    var catno: String
    var genres: [String]
    var styles: [String]
    var masterId: Int?
    var dateAdded: Date
    var inCollection: Bool
    var inWishlist: Bool
    var note: String
    var rating: Int
    var lists: [RecordList] = []

    // Ajouts v2 (optionnels : migration automatique SwiftData)
    /// Prix le plus bas en vente (envies), et sa valeur précédente pour signaler les changements.
    var lowestPrice: Double?
    var previousLowestPrice: Double?
    var priceCurrency: String?
    var numForSale: Int?
    var priceUpdatedAt: Date?
    /// Couleur dominante de la pochette, en hexadécimal.
    var dominantHex: String?
    /// Titres du disque (JSON de [StoredTrack]), pour le mode Écoute.
    var tracklistData: Data?

    init(summary: ReleaseSummary) {
        releaseId = summary.id
        title = summary.title
        artist = summary.artist
        year = summary.year
        thumbURL = summary.thumb
        coverURL = summary.cover
        format = summary.format
        label = summary.label
        catno = summary.catno
        genres = summary.genres
        styles = summary.styles
        masterId = summary.masterId
        dateAdded = .now
        inCollection = false
        inWishlist = false
        note = ""
        rating = 0
    }

    func apply(_ summary: ReleaseSummary) {
        title = summary.title
        artist = summary.artist
        year = summary.year
        if let thumb = summary.thumb, !thumb.isEmpty { thumbURL = thumb }
        if let cover = summary.cover, !cover.isEmpty { coverURL = cover }
        format = summary.format
        label = summary.label
        catno = summary.catno
        genres = summary.genres
        styles = summary.styles
        masterId = summary.masterId
    }

    var bestImage: String? { coverURL ?? thumbURL }

    var tracks: [StoredTrack] {
        get { tracklistData.flatMap { try? JSONDecoder().decode([StoredTrack].self, from: $0) } ?? [] }
        set { tracklistData = try? JSONEncoder().encode(newValue) }
    }

    /// Le prix a baissé (ou une offre est apparue) depuis la synchro précédente.
    var priceDropped: Bool {
        guard let now = lowestPrice else { return false }
        guard let before = previousLowestPrice else { return false }
        return now < before - 0.009
    }
    var yearText: String { year > 0 ? String(year) : "—" }

    /// Plus rien ne justifie de garder ce disque en local.
    var isOrphan: Bool { !inCollection && !inWishlist && note.isEmpty && lists.isEmpty }
}

/// Un titre du disque, avec sa durée en secondes (0 si inconnue).
struct StoredTrack: Codable, Hashable {
    let position: String
    let title: String
    let duration: Int

    /// Face du disque : « A » pour « A1 », « 1 » pour « 1-3 » (CD), « » sinon.
    var side: String {
        if let first = position.first, first.isLetter { return String(first).uppercased() }
        if let dash = position.firstIndex(of: "-") { return String(position[..<dash]) }
        return ""
    }

    static func from(_ tracks: [DiscogsTrack]?) -> [StoredTrack] {
        (tracks ?? [])
            .filter { ($0.type_ ?? "track") == "track" }
            .map { StoredTrack(position: $0.position, title: $0.title, duration: parseDuration($0.duration)) }
    }

    /// « 4:32 » → 272 ; « 1:02:03 » → 3723.
    static func parseDuration(_ text: String?) -> Int {
        guard let text, !text.isEmpty else { return 0 }
        return text.split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
    }
}
