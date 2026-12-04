import Foundation
import SwiftData

/// Liste personnelle (ex. « Disques du dimanche », « À faire écouter »). Stockée sur l'appareil.
@Model
final class RecordList {
    var name: String
    var details: String
    var createdAt: Date
    @Relationship(inverse: \Record.lists) var records: [Record] = []

    init(name: String, details: String = "") {
        self.name = name
        self.details = details
        self.createdAt = .now
    }
}
