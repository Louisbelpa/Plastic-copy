import Foundation
import SwiftData

/// Un morceau entendu en mode Écoute.
@Model
final class Play {
    var date: Date
    var title: String
    var artist: String
    var album: String
    /// Disque de la collection reconnu (nil si le morceau n'a pas été rattaché).
    var releaseId: Int?
    var position: String
    var duration: Int
    var artworkURL: String?
    var scrobbled: Bool

    init(date: Date = .now, title: String, artist: String, album: String, releaseId: Int?,
         position: String = "", duration: Int = 0, artworkURL: String? = nil) {
        self.date = date
        self.title = title
        self.artist = artist
        self.album = album
        self.releaseId = releaseId
        self.position = position
        self.duration = duration
        self.artworkURL = artworkURL
        self.scrobbled = false
    }
}

/// Disque trouvé récemment par scan, photo ou recherche (onglet Chercher).
@Model
final class RecentFind {
    @Attribute(.unique) var releaseId: Int
    var title: String
    var artist: String
    var thumbURL: String?
    /// « scan », « photo », « recherche »
    var source: String
    var date: Date

    init(releaseId: Int, title: String, artist: String, thumbURL: String?, source: String) {
        self.releaseId = releaseId
        self.title = title
        self.artist = artist
        self.thumbURL = thumbURL
        self.source = source
        self.date = .now
    }
}
