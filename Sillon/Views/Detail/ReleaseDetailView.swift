import SwiftUI
import SwiftData

struct ReleaseDetailView: View {
    let releaseId: Int
    @Query private var localMatches: [Record]
    @Environment(SyncService.self) private var sync
    @Environment(ListeningService.self) private var listening
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @AppStorage("currency") private var currency = "EUR"

    @State private var release: DiscogsRelease?
    @State private var stats: DiscogsMarketplaceStats?
    @State private var suggestions: [String: DiscogsPrice] = [:]
    @State private var dominant: Color?
    @State private var loadError: String?
    @State private var working = false
    @State private var actionError: String?
    @State private var listTarget: Record?
    @State private var addedTrigger = 0

    init(releaseId: Int) {
        self.releaseId = releaseId
        _localMatches = Query(filter: #Predicate<Record> { $0.releaseId == releaseId })
    }

    private var record: Record? { localMatches.first }
    private var summary: ReleaseSummary? { release.map { ReleaseSummary($0) } }
    private var halo: Color { dominant ?? Color(hex: "3A4A6B") }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                actions.padding(.horizontal)
                if let loadError {
                    Label(loadError, systemImage: "exclamationmark.triangle")
                        .font(.footnote).foregroundStyle(Color.encre2).card().padding(.horizontal)
                }
                if let release {
                    marketCard(release).padding(.horizontal)
                    communityCard(release).padding(.horizontal)
                    tracklistCard(release).padding(.horizontal)
                    editionCard(release).padding(.horizontal)
                } else if loadError == nil {
                    ProgressView().padding(40)
                }
                notesCard.padding(.horizontal)
                linksCard.padding(.horizontal)
            }
            .padding(.bottom, 32)
        }
        .background(Color.papier.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let url = URL(string: "https://www.discogs.com/release/\(releaseId)") {
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .task(id: currency) { await load() }
        .sheet(item: $listTarget) { ListMembershipSheet(record: $0) }
        .sensoryFeedback(.success, trigger: addedTrigger)
        .alert("Erreur", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionError ?? "")
        }
    }

    // MARK: - En-tête

    private var header: some View {
        let title = release?.title ?? record?.title ?? ""
        let artist = summary?.artist ?? record?.artist ?? ""
        let catno = summary?.catno ?? record?.catno ?? ""
        let year = release?.year ?? record?.year ?? 0
        return VStack(spacing: 14) {
            ShadowedCover(url: release?.primaryImage ?? record?.bestImage, title: title, artist: artist,
                          cornerRadius: 6, tint: halo)
                .frame(width: 218, height: 218)
                .shadow(color: halo.opacity(0.45), radius: 30, y: 24)
                .padding(.top, 8)
            VStack(spacing: 6) {
                Text(title)
                    .font(.serif(size: 30))
                    .tracking(-0.4)
                    .foregroundStyle(Color.encre)
                    .multilineTextAlignment(.center)
                Text(artist).font(.headline).foregroundStyle(Color.bleu)
                HStack(spacing: 6) {
                    if year > 0 { MetaTag(text: String(year)) }
                    if let country = release?.country, !country.isEmpty { MetaTag(text: country) }
                    if let format = FormatBadge.short(summary?.format ?? record?.format ?? "") { MetaTag(text: format) }
                    if !catno.isEmpty, catno.lowercased() != "none" { CatalogTicket(text: catno) }
                }
            }
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
        .background(alignment: .top) {
            ZStack {
                LinearGradient(colors: [halo, halo.opacity(0.55), Color.papier], startPoint: .top, endPoint: .bottom)
                GroovePattern(color: .white, opacity: 0.10, spacing: 7, center: UnitPoint(x: 0.5, y: 0.35))
                    .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom))
            }
            .frame(height: 360)
            .ignoresSafeArea(edges: .top)
            .animation(.easeOut(duration: 0.4), value: dominant)
        }
    }

    // MARK: - Actions

    private var actions: some View {
        let owned = record?.inCollection == true
        let wanted = record?.inWishlist == true
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task { await toggleCollection() }
                } label: {
                    Label(owned ? "Dans ma collection" : "Ajouter à ma collection",
                          systemImage: owned ? "checkmark" : "plus")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(owned ? AnyButtonStyle(PrimaryButtonStyle(color: .encre, foreground: .papier))
                                   : AnyButtonStyle(PrimaryButtonStyle()))

                Button {
                    Task { await toggleWishlist() }
                } label: {
                    Label("Envie", systemImage: wanted ? "heart.fill" : "heart")
                        .foregroundStyle(Color.cire)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(OutlineButtonStyle())
                .frame(maxWidth: 130)
            }
            if owned {
                Button {
                    Task { await playThisRecord() }
                } label: {
                    Label("Je mets ce disque", systemImage: "play.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.bleu)
                }
                .padding(.top, 2)
            }
        }
        .disabled(working || (release == nil && record == nil))
        .overlay { if working { ProgressView() } }
    }

    // MARK: - Marché

    private func marketCard(_ release: DiscogsRelease) -> some View {
        let price = stats?.lowestPrice
        let forSale = stats?.numForSale ?? release.numForSale ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prix le plus bas sur Discogs").font(.caption).foregroundStyle(Color.encre2)
                    if let price {
                        Text(price.value.formatted(.currency(code: price.currency)))
                            .font(.chiffre(34)).foregroundStyle(Color.encre)
                    } else if let lowest = release.lowestPrice {
                        Text(lowest.formatted(.currency(code: currency))).font(.chiffre(34)).foregroundStyle(Color.encre)
                    } else {
                        Text("Aucune offre").font(.serif(.title3)).foregroundStyle(Color.encre3)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(forSale) en vente").font(.subheadline.weight(.semibold)).foregroundStyle(Color.encre)
                    Link(destination: URL(string: "https://www.discogs.com/sell/release/\(release.id)")!) {
                        Label("Voir les offres", systemImage: "bag").font(.subheadline)
                    }
                }
            }
            if stats?.blockedFromSale == true {
                Text("Vente bloquée sur Discogs pour cette édition.").font(.footnote).foregroundStyle(Color.cire)
            }
            conditionLadder
        }
        .card()
    }

    @ViewBuilder
    private var conditionLadder: some View {
        let ladder: [(short: String, key: String)] = [
            ("M", "Mint (M)"), ("NM", "Near Mint (NM or M-)"), ("VG+", "Very Good Plus (VG+)"),
            ("VG", "Very Good (VG)"), ("G", "Good (G)")
        ]
        let values = ladder.compactMap { item in suggestions[item.key].map { (item.short, $0) } }
        if values.isEmpty {
            Text("Estimations selon l'état : remplis tes paramètres vendeur sur Discogs pour les voir ici.")
                .font(.caption).foregroundStyle(Color.encre3)
        } else {
            let maxValue = values.map(\.1.value).max() ?? 1
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(values, id: \.0) { item in
                    VStack(spacing: 4) {
                        Text(item.1.value.formatted(.currency(code: item.1.currency).precision(.fractionLength(0))))
                            .font(.chiffre(11)).foregroundStyle(Color.encre).lineLimit(1).minimumScaleFactor(0.7)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(item.0 == "VG+" ? Color.jaune : Color.jaune.opacity(0.35))
                            .frame(height: max(6, 54 * item.1.value / maxValue))
                        Text(item.0).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(Color.encre2)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 90, alignment: .bottom)
        }
    }

    private func communityCard(_ release: DiscogsRelease) -> some View {
        HStack(spacing: 0) {
            stat("\(release.community?.have ?? 0)", "l'ont", "person.2")
            Rectangle().fill(Color.filet).frame(width: 1, height: 36)
            stat("\(release.community?.want ?? 0)", "le veulent", "heart")
            Rectangle().fill(Color.filet).frame(width: 1, height: 36)
            if let rating = release.community?.rating, rating.count > 0 {
                stat(String(format: "%.1f", rating.average), "\(rating.count) notes", "star.fill")
            } else {
                stat("—", "pas de note", "star")
            }
        }
        .card(padding: 14)
    }

    private func stat(_ value: String, _ caption: String, _ symbol: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Text(value).font(.chiffre(19)).foregroundStyle(Color.encre)
                if symbol == "star.fill" { Image(systemName: symbol).font(.caption).foregroundStyle(Color.jaune) }
            }
            Text(caption).font(.caption).foregroundStyle(Color.encre2)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Titres, édition

    @ViewBuilder
    private func tracklistCard(_ release: DiscogsRelease) -> some View {
        let tracks = StoredTrack.from(release.tracklist)
        if !tracks.isEmpty {
            let sides = tracks.reduce(into: [String]()) { if !$0.contains($1.side) { $0.append($1.side) } }
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Titres")
                ForEach(sides, id: \.self) { side in
                    VStack(alignment: .leading, spacing: 8) {
                        if sides.count > 1 && !side.isEmpty {
                            Text(side.first?.isLetter == true ? "Face \(side)" : "Disque \(side)")
                                .font(.serif(.subheadline, weight: .semibold)).foregroundStyle(Color.encre2)
                        }
                        ForEach(tracks.filter { $0.side == side }, id: \.self) { track in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(track.position).font(.code).foregroundStyle(Color.encre3)
                                    .frame(width: 32, alignment: .leading)
                                Text(track.title).font(.subheadline).foregroundStyle(Color.encre)
                                Spacer()
                                if track.duration > 0 {
                                    Text(Self.duration(track.duration)).font(.chiffre(12, weight: .medium))
                                        .foregroundStyle(Color.encre3)
                                }
                            }
                        }
                    }
                }
            }
            .card()
        }
    }

    static func duration(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func editionCard(_ release: DiscogsRelease) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Édition")
            ForEach(release.labels ?? [], id: \.self) { label in
                HStack {
                    Text(DiscogsText.cleanName(label.name)).font(.subheadline).foregroundStyle(Color.encre)
                    Spacer()
                    if let catno = label.catno, !catno.isEmpty, catno.lowercased() != "none" { CatalogTicket(text: catno) }
                }
            }
            if let released = release.released, !released.isEmpty {
                LabeledContent("Sortie", value: released).font(.subheadline)
            }
            let tags = (release.genres ?? []) + (release.styles ?? [])
            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { ForEach(tags, id: \.self) { MetaTag(text: $0) } }
                }
            }
            let identifiers = (release.identifiers ?? []).filter { ["Barcode", "Matrix / Runout"].contains($0.type) }
            if !identifiers.isEmpty {
                DisclosureGroup("Code-barres et matrices") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(identifiers, id: \.self) { id in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(id.type + (id.description.map { " (\($0))" } ?? ""))
                                    .font(.caption).foregroundStyle(Color.encre2)
                                Text(id.value).font(.code).foregroundStyle(Color.encre).textSelection(.enabled)
                            }
                        }
                    }
                    .padding(.top, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.subheadline)
            }
            if let notes = release.notes, !notes.isEmpty {
                DisclosureGroup("Notes de l'édition") {
                    Text(notes).font(.footnote).foregroundStyle(Color.encre2).padding(.top, 6)
                }
                .font(.subheadline)
            }
            Text("Discogs n° \(release.id)").font(.caption2).foregroundStyle(Color.encre3)
        }
        .tint(Color.bleu)
        .card()
    }

    @ViewBuilder
    private var notesCard: some View {
        if let record {
            NotesEditor(record: record)
        } else if let summary {
            Button {
                sync.ensureLocalRecord(summary, context: context)
            } label: {
                Label("Ajouter une note", systemImage: "square.and.pencil").font(.subheadline)
            }
            .card()
        }
    }

    private var linksCard: some View {
        VStack(alignment: .leading, spacing: 14) {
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
                Link(destination: url) { Label("Ouvrir sur Discogs", systemImage: "arrow.up.right.square") }
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.bleu)
        .card()
    }

    private var listsLabel: String {
        guard let lists = record?.lists, !lists.isEmpty else { return "Ranger dans une liste" }
        return "Listes : " + lists.map(\.name).sorted().joined(separator: ", ")
    }

    // MARK: - Données

    private func load() async {
        loadError = nil
        if let hex = record?.dominantHex { dominant = Color(hex: hex) }
        do {
            let fetched = try await DiscogsClient.shared.release(id: releaseId, currency: currency)
            release = fetched
            if let record {
                record.apply(ReleaseSummary(fetched))
                record.tracks = StoredTrack.from(fetched.tracklist)
            }
            if dominant == nil, let hex = await DominantColor.hex(for: fetched.images?.first(where: { $0.type == "primary" })?.uri ?? fetched.primaryImage) {
                withAnimation { dominant = Color(hex: hex) }
                record?.dominantHex = hex
            }
            try? context.save()
        } catch {
            loadError = error.localizedDescription
            return
        }
        stats = try? await DiscogsClient.shared.marketplaceStats(releaseId: releaseId, currency: currency)
        if let record, record.inWishlist, let stats {
            record.lowestPrice = stats.lowestPrice?.value
            record.priceCurrency = stats.lowestPrice?.currency ?? currency
            record.numForSale = stats.numForSale
            record.priceUpdatedAt = .now
        }
        suggestions = (try? await DiscogsClient.shared.priceSuggestions(releaseId: releaseId)) ?? [:]
    }

    private func toggleCollection() async {
        working = true
        defer { working = false }
        do {
            if let record, record.inCollection {
                try await sync.removeFromCollection(record, context: context)
            } else if let summary = summary ?? record.map({ ReleaseSummary($0) }) {
                try await sync.addToCollection(summary, context: context)
                addedTrigger += 1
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
            } else if let summary = summary ?? record.map({ ReleaseSummary($0) }) {
                try await sync.addToWishlist(summary, context: context)
            }
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func playThisRecord() async {
        guard let record else { return }
        if let release, record.tracks.isEmpty { record.tracks = StoredTrack.from(release.tracklist) }
        await listening.manualStart(record: record, trackIndex: 0, context: context)
        router.tab = .listening
    }
}

extension ReleaseSummary {
    init(_ r: Record) {
        self.init(id: r.releaseId, title: r.title, artist: r.artist, year: r.year, thumb: r.thumbURL,
                  cover: r.coverURL, format: r.format, label: r.label, catno: r.catno,
                  genres: r.genres, styles: r.styles, masterId: r.masterId)
    }
}

/// Efface le type d'un style de bouton (pour choisir entre deux styles).
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// Note personnelle, stockée sur l'appareil.
private struct NotesEditor: View {
    @Bindable var record: Record
    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Ma note")
            TextField("État, provenance, souvenirs…", text: $record.note, axis: .vertical)
                .lineLimit(3...10)
                .font(.subheadline)
                .foregroundStyle(Color.encre)
                .onSubmit { try? context.save() }
        }
        .card()
    }
}
