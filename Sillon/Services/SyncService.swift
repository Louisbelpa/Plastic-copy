import Foundation
import SwiftData
import Observation

/// Synchronisation bidirectionnelle collection / wishlist avec Discogs.
@MainActor
@Observable
final class SyncService {
    var isSyncing = false
    var progress = ""
    var lastError: String?
    var lastSync: Date?
    var collectionValue: DiscogsCollectionValue?
    var hasSyncedThisLaunch = false

    private let api = DiscogsClient.shared
    private var username: String { UserDefaults.standard.string(forKey: "username") ?? "" }

    // MARK: - Synchronisation complète

    func syncAll(context: ModelContext) async {
        guard !isSyncing, !username.isEmpty else { return }
        isSyncing = true
        lastError = nil
        hasSyncedThisLaunch = true
        defer { isSyncing = false; progress = "" }

        do {
            var collection: [DiscogsCollectionItem] = []
            var page = 1
            var pages = 1
            repeat {
                progress = "Collection : page \(page)/\(pages)"
                let response = try await api.collectionPage(username: username, page: page)
                collection += response.releases
                pages = response.pagination.pages
                page += 1
            } while page <= pages

            var wants: [DiscogsWantItem] = []
            page = 1
            pages = 1
            repeat {
                progress = "Wishlist : page \(page)/\(pages)"
                let response = try await api.wantsPage(username: username, page: page)
                wants += response.wants
                pages = response.pagination.pages
                page += 1
            } while page <= pages

            progress = "Enregistrement…"
            let existing = try context.fetch(FetchDescriptor<Record>())
            var byId: [Int: Record] = Dictionary(existing.map { ($0.releaseId, $0) }, uniquingKeysWith: { a, _ in a })
            let isoParser = ISO8601DateFormatter()

            func upsert(_ info: DiscogsBasicInformation) -> Record {
                let summary = ReleaseSummary(info)
                if let record = byId[info.id] {
                    record.apply(summary)
                    return record
                }
                let record = Record(summary: summary)
                context.insert(record)
                byId[info.id] = record
                return record
            }

            var collectionIds = Set<Int>()
            for item in collection where !collectionIds.contains(item.id) {
                collectionIds.insert(item.id)
                let record = upsert(item.basicInformation)
                record.inCollection = true
                record.instanceId = item.instanceId
                record.folderId = item.folderId
                record.rating = item.rating ?? 0
                if let raw = item.dateAdded, let date = isoParser.date(from: raw) { record.dateAdded = date }
            }

            var wantIds = Set<Int>()
            for item in wants {
                wantIds.insert(item.id)
                let record = upsert(item.basicInformation)
                record.inWishlist = true
                if !record.inCollection, let raw = item.dateAdded, let date = isoParser.date(from: raw) {
                    record.dateAdded = date
                }
            }

            for record in byId.values {
                if !collectionIds.contains(record.releaseId) {
                    record.inCollection = false
                    record.instanceId = nil
                    record.folderId = nil
                }
                if !wantIds.contains(record.releaseId) { record.inWishlist = false }
                if record.isOrphan { context.delete(record) }
            }
            try context.save()

            collectionValue = try? await api.collectionValue(username: username)
            lastSync = .now
        } catch {
            lastError = error.localizedDescription
            return
        }
        isSyncing = false
        await refreshWishlistPrices(context: context)
    }

    // MARK: - Prix des envies

    var isRefreshingPrices = false

    /// Met à jour le prix le plus bas des envies, au plus une fois par jour et par disque.
    /// Une requête par seconde environ pour rester sous la limite Discogs (60/min).
    func refreshWishlistPrices(context: ModelContext, force: Bool = false) async {
        guard !isRefreshingPrices else { return }
        isRefreshingPrices = true
        defer { isRefreshingPrices = false }
        let currency = UserDefaults.standard.string(forKey: "currency") ?? "EUR"
        let descriptor = FetchDescriptor<Record>(predicate: #Predicate { $0.inWishlist })
        guard let wishes = try? context.fetch(descriptor) else { return }
        let stale = wishes.filter { record in
            force || record.priceCurrency != currency
                || (record.priceUpdatedAt ?? .distantPast) < Date.now.addingTimeInterval(-86_400)
        }
        for record in stale {
            guard let stats = try? await api.marketplaceStats(releaseId: record.releaseId, currency: currency) else { continue }
            if record.priceCurrency == currency { record.previousLowestPrice = record.lowestPrice }
            record.lowestPrice = stats.lowestPrice?.value
            record.priceCurrency = stats.lowestPrice?.currency ?? currency
            record.numForSale = stats.numForSale ?? 0
            record.priceUpdatedAt = .now
            try? context.save()
            try? await Task.sleep(nanoseconds: 1_100_000_000)
        }
    }

    // MARK: - Actions unitaires

    @discardableResult
    func ensureLocalRecord(_ summary: ReleaseSummary, context: ModelContext) -> Record {
        let id = summary.id
        let descriptor = FetchDescriptor<Record>(predicate: #Predicate { $0.releaseId == id })
        if let record = try? context.fetch(descriptor).first {
            record.apply(summary)
            return record
        }
        let record = Record(summary: summary)
        context.insert(record)
        return record
    }

    func addToCollection(_ summary: ReleaseSummary, context: ModelContext) async throws {
        let response = try await api.addToCollection(username: username, releaseId: summary.id)
        let record = ensureLocalRecord(summary, context: context)
        record.inCollection = true
        record.instanceId = response.instanceId
        record.folderId = 1
        record.dateAdded = .now
        try? context.save()
        collectionValue = try? await api.collectionValue(username: username)
    }

    func removeFromCollection(_ record: Record, context: ModelContext) async throws {
        if let instanceId = record.instanceId {
            try await api.removeFromCollection(username: username, folderId: record.folderId ?? 1,
                                               releaseId: record.releaseId, instanceId: instanceId)
        }
        record.inCollection = false
        record.instanceId = nil
        record.folderId = nil
        cleanup(record, context: context)
        collectionValue = try? await api.collectionValue(username: username)
    }

    func addToWishlist(_ summary: ReleaseSummary, context: ModelContext) async throws {
        try await api.addWant(username: username, releaseId: summary.id)
        let record = ensureLocalRecord(summary, context: context)
        record.inWishlist = true
        if !record.inCollection { record.dateAdded = .now }
        try? context.save()
    }

    func removeFromWishlist(_ record: Record, context: ModelContext) async throws {
        try await api.removeWant(username: username, releaseId: record.releaseId)
        record.inWishlist = false
        cleanup(record, context: context)
    }

    func cleanup(_ record: Record, context: ModelContext) {
        if record.isOrphan { context.delete(record) }
        try? context.save()
    }

    func signOut(context: ModelContext) {
        Keychain.delete()
        try? context.delete(model: Record.self)
        try? context.delete(model: RecordList.self)
        try? context.delete(model: Play.self)
        try? context.delete(model: RecentFind.self)
        try? context.save()
        collectionValue = nil
        lastSync = nil
        hasSyncedThisLaunch = false
        UserDefaults.standard.removeObject(forKey: "username")
    }
}
