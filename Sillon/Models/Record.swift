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
    var yearText: String { year > 0 ? String(year) : "—" }

    /// Plus rien ne justifie de garder ce disque en local.
    var isOrphan: Bool { !inCollection && !inWishlist && note.isEmpty && lists.isEmpty }
}
