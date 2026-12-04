import SwiftUI
import SwiftData

struct ReleaseDetailView: View {
    let releaseId: Int
    @Query private var localMatches: [Record]
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context
    @AppStorage("currency") private var currency = "EUR"

    @State private var release: DiscogsRelease?
    @State private var stats: DiscogsMarketplaceStats?
    @State private var suggestions: [String: DiscogsPrice] = [:]
    @State private var loadError: String?
    @State private var working = false
    @State private var actionError: String?
    @State private var listTarget: Record?

    init(releaseId: Int) {
        self.releaseId = releaseId
        _localMatches = Query(filter: #Predicate<Record> { $0.releaseId == releaseId })
    }

    private var record: Record? { localMatches.first }
    private var summary: ReleaseSummary? { release.map { ReleaseSummary($0) } }

    var body: some View {
        List {
            headerSection
            actionSection
            if let loadError {
                Section { Label(loadError, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary) }
            }
            if let release {
                priceSection(release)
                communitySection(release)
                tracklistSection(release)
                detailsSection(release)
            } else if loadError == nil {
                Section { HStack { Spacer(); ProgressView(); Spacer() } }
            }
            notesSection
            linksSection
        }
        .navigationTitle(release?.title ?? record?.title ?? "Disque")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: currency) { await load() }
        .sheet(item: $listTarget) { ListMembershipSheet(record: $0) }
        .alert("Erreur", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionError ?? "")
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        Section {
            VStack(spacing: 12) {
                CoverView(url: release?.primaryImage ?? record?.bestImage, cornerRadius: 8)
                    .frame(maxWidth: 280)
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
                VStack(spacing: 4) {
                    Text(release?.title ?? record?.title ?? "")
                        .font(.title2.bold())
                    Text(summary?.artist ?? record?.artist ?? "")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text(subtitleLine)
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                }
                .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .listRowBackground(Color.clear)
    }

    private var subtitleLine: String {
        let year = release?.year ?? record?.year ?? 0
        let parts = [
            year > 0 ? String(year) : "",
            release?.country ?? "",
            summary?.format ?? record?.format ?? ""
        ]
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var actionSection: some View {
        Section {
            HStack(spacing: 12) {
                let owned = record?.inCollection == true
                let wanted = record?.inWishlist == true
                Button {
                    Task { await toggleCollection() }
                } label: {
                    Label(owned ? "Dans ma collection" : "Ajouter",
                          systemImage: owned ? "checkmark.circle.fill" : "plus.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(owned ? .green : .accentColor)

                Button {
                    Task { await toggleWishlist() }
                } label: {
                    Label(wanted ? "Dans mes envies" : "Envie",
                          systemImage: wanted ? "heart.fill" : "heart")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.pink)
            }
            .disabled(working || (release == nil && record == nil))
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .overlay { if working { ProgressView() } }
        }
    }

    private func priceSection(_ release: DiscogsRelease) -> some View {
        Section("Marché Discogs") {
            if let price = stats?.lowestPrice {
                LabeledContent("Prix le plus bas", value: price.value.formatted(.currency(code: price.currency)))
            } else if let lowest = release.lowestPrice {
                LabeledContent("Prix le plus bas", value: lowest.formatted(.currency(code: currency)))
            } else {
                LabeledContent("Prix le plus bas", value: "Aucune offre")
            }
            LabeledContent("En vente", value: "\(stats?.numForSale ?? release.numForSale ?? 0) exemplaire(s)")
            if stats?.blockedFromSale == true {
                Text("Vente bloquée sur Discogs pour cette édition.").font(.footnote).foregroundStyle(.orange)
            }
            if !suggestions.isEmpty {
                DisclosureGroup("Estimation selon l'état") {
                    ForEach(DiscogsText.conditions, id: \.self) { condition in
                        if let price = suggestions[condition] {
                            LabeledContent(condition, value: price.value.formatted(.currency(code: price.currency)))
                                .font(.subheadline)
                        }
                    }
                }
            }
            Link(destination: URL(string: "https://www.discogs.com/sell/release/\(release.id)")!) {
                Label("Voir les offres", systemImage: "cart")
            }
        }
    }

    private func communitySection(_ release: DiscogsRelease) -> some View {
        Section("Communauté") {
            HStack {
                stat("\(release.community?.have ?? 0)", "l'ont")
                Divider()
                stat("\(release.community?.want ?? 0)", "le veulent")
                Divider()
                if let rating = release.community?.rating, rating.count > 0 {
                    stat(String(format: "%.1f ★", rating.average), "\(rating.count) notes")
                } else {
                    stat("—", "pas de note")
                }
            }
        }
    }

    private func stat(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline)
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func tracklistSection(_ release: DiscogsRelease) -> some View {
        if let tracks = release.tracklist, !tracks.isEmpty {
            Section("Titres") {
                ForEach(Array(tracks.enumerated()), id: \.offset) { _, track in
                    if track.type_ == "heading" {
                        Text(track.title).font(.subheadline.bold()).foregroundStyle(.secondary)
                    } else {
                        HStack(alignment: .firstTextBaseline) {
                            Text(track.position)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .leading)
                            Text(track.title)
                            Spacer()
                            if let d = track.duration, !d.isEmpty {
                                Text(d).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func detailsSection(_ release: DiscogsRelease) -> some View {
        Section("Édition") {
            ForEach(release.labels ?? [], id: \.self) { label in
                LabeledContent(DiscogsText.cleanName(label.name), value: label.catno ?? "")
            }
            if let released = release.released, !released.isEmpty {
                LabeledContent("Sortie", value: released)
            }
            if let genres = release.genres, !genres.isEmpty {
                LabeledContent("Genres", value: genres.joined(separator: ", "))
            }
            if let styles = release.styles, !styles.isEmpty {
                LabeledContent("Styles", value: styles.joined(separator: ", "))
            }
            let identifiers = (release.identifiers ?? []).filter { ["Barcode", "Matrix / Runout"].contains($0.type) }
            if !identifiers.isEmpty {
                DisclosureGroup("Code-barres et matrices") {
                    ForEach(identifiers, id: \.self) { id in
                        VStack(alignment: .leading) {
                            Text(id.type + (id.description.map { " (\($0))" } ?? ""))
                                .font(.caption).foregroundStyle(.secondary)
                            Text(id.value).font(.callout.monospaced()).textSelection(.enabled)
                        }
                    }
                }
            }
            LabeledContent("ID Discogs", value: String(release.id))
            if let notes = release.notes, !notes.isEmpty {
                DisclosureGroup("Notes de l'édition") {
                    Text(notes).font(.footnote)
                }
            }
        }
    }

    @ViewBuilder
    private var notesSection: some View {
        if let record {
            NotesEditor(record: record)
        } else if let summary {
            Section("Ma note") {
                Button("Ajouter une note") {
                    sync.ensureLocalRecord(summary, context: context)
                }
            }
        }
    }

    private var linksSection: some View {
        Section {
            Button {
                if let record {
                    listTarget = record
                } else if let summary {
                    listTarget = sync.ensureLocalRecord(summary, context: context)
                }
            } label: {
                Label(listsLabel, systemImage: "text.badge.plus")
            }
            .disabled(record == nil && summary == nil)

            if let masterId = release?.masterId ?? record?.masterId, masterId > 0 {
                NavigationLink(value: MasterRoute(id: masterId)) {
                    Label("Toutes les éditions", systemImage: "square.stack.3d.up")
                }
            }
            if let uri = release?.uri, let url = URL(string: uri) {
                Link(destination: url) {
                    Label("Ouvrir sur Discogs", systemImage: "safari")
                }
            }
        }
    }

    private var listsLabel: String {
        guard let lists = record?.lists, !lists.isEmpty else { return "Ajouter à une liste" }
        return "Listes : " + lists.map(\.name).sorted().joined(separator: ", ")
    }

    // MARK: - Données

    private func load() async {
        loadError = nil
        do {
            let fetched = try await DiscogsClient.shared.release(id: releaseId, currency: currency)
            release = fetched
            // Rafraîchit les métadonnées locales si on connaît déjà ce disque.
            if let record { record.apply(ReleaseSummary(fetched)) }
        } catch {
            loadError = error.localizedDescription
            return
        }
        stats = try? await DiscogsClient.shared.marketplaceStats(releaseId: releaseId, currency: currency)
        suggestions = (try? await DiscogsClient.shared.priceSuggestions(releaseId: releaseId)) ?? [:]
    }

    private func toggleCollection() async {
        working = true
        defer { working = false }
        do {
            if let record, record.inCollection {
                try await sync.removeFromCollection(record, context: context)
            } else if let summary = summary ?? record.map(summaryFromRecord) {
                try await sync.addToCollection(summary, context: context)
            }
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func toggleWishlist() async {
        working = true
        defer { working = false }
        do {
            if let record, record.inWishlist {
                try await sync.removeFromWishlist(record, context: context)
            } else if let summary = summary ?? record.map(summaryFromRecord) {
                try await sync.addToWishlist(summary, context: context)
            }
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func summaryFromRecord(_ r: Record) -> ReleaseSummary {
        ReleaseSummary(r)
    }
}

extension ReleaseSummary {
    init(_ r: Record) {
        self.init(id: r.releaseId, title: r.title, artist: r.artist, year: r.year, thumb: r.thumbURL,
                  cover: r.coverURL, format: r.format, label: r.label, catno: r.catno,
                  genres: r.genres, styles: r.styles, masterId: r.masterId)
    }
}

/// Note personnelle, stockée sur l'appareil.
private struct NotesEditor: View {
    @Bindable var record: Record
    @Environment(\.modelContext) private var context

    var body: some View {
        Section("Ma note") {
            TextField("État, provenance, souvenirs…", text: $record.note, axis: .vertical)
                .lineLimit(3...10)
                .onSubmit { try? context.save() }
        }
    }
}
