import SwiftUI
import SwiftData

struct SearchView: View {
    @State private var query = ""
    @State private var results: [DiscogsSearchResult] = []
    @State private var searching = false
    @State private var error: String?
    @State private var lastBarcode: String?
    @State private var lastCatno: String?
    @State private var source = "recherche"
    @State private var showScanner = false
    @State private var showPhotoScan = false
    @State private var path = NavigationPath()
    @AppStorage("recentQueries") private var recentQueriesRaw = ""
    @Query private var known: [Record]
    @Query(sort: \RecentFind.date, order: .reverse) private var finds: [RecentFind]
    @Environment(\.modelContext) private var context

    private var ownedIds: Set<Int> { Set(known.filter(\.inCollection).map(\.releaseId)) }
    private var wantedIds: Set<Int> { Set(known.filter(\.inWishlist).map(\.releaseId)) }
    private var recentQueries: [String] { recentQueriesRaw.split(separator: "\n").map(String.init) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if results.isEmpty && !searching {
                        tiles
                        tipCard
                        if !finds.isEmpty { recentFinds }
                        if !recentQueries.isEmpty { recentSearches }
                    }
                    statusBanner
                    if searching {
                        ProgressView().frame(maxWidth: .infinity).padding(30)
                    }
                    if !results.isEmpty { resultsList }
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .background(Color.papier.ignoresSafeArea())
            .navigationTitle("Chercher")
            .searchable(text: $query, prompt: "Artiste, album, n° de catalogue…")
            .onSubmit(of: .search) {
                source = "recherche"
                remember(query)
                Task { await runSearch(text: query) }
            }
            .onChange(of: query) { _, new in
                if new.isEmpty { results = []; error = nil; lastBarcode = nil; lastCatno = nil }
            }
            .sheet(isPresented: $showScanner) {
                BarcodeScannerSheet { code in
                    source = "scan"
                    Task { await runSearch(barcode: code) }
                }
            }
            .sheet(isPresented: $showPhotoScan) {
                PhotoScanSheet(
                    onSearch: { request in
                        source = "photo"
                        query = request.text
                        Task { await runSearch(text: request.text, catno: request.catno) }
                    },
                    onBarcode: { code in
                        source = "scan"
                        Task { await runSearch(barcode: code) }
                    }
                )
            }
            .withAppRoutes()
        }
    }

    // MARK: - Accueil

    private var tiles: some View {
        HStack(spacing: 12) {
            SearchTile(title: "Scanner un code-barres", subtitle: "L'édition exacte, en un geste",
                       symbol: "barcode.viewfinder", background: .bleu, foreground: .white) { showScanner = true }
            SearchTile(title: "Lire une photo", subtitle: "Pochette, dos ou étiquette",
                       symbol: "text.viewfinder", background: .jaune, foreground: .jauneTexte) { showPhotoScan = true }
        }
        .padding(.top, 4)
    }

    private var tipCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb").foregroundStyle(Color.bleu)
            VStack(alignment: .leading, spacing: 6) {
                Text("Tape un n° de catalogue comme")
                    .font(.footnote).foregroundStyle(Color.encre2)
                HStack(spacing: 6) {
                    CatalogTicket(text: "PCS 7027")
                    Text("ou une inscription de la matrice.").font(.footnote).foregroundStyle(Color.encre2)
                }
            }
        }
        .card(padding: 14)
    }

    private var recentFinds: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Trouvés récemment", trailing: "Effacer") {
                for find in finds { context.delete(find) }
                try? context.save()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(finds.prefix(15)) { find in
                        NavigationLink(value: ReleaseRoute(id: find.releaseId)) {
                            VStack(alignment: .leading, spacing: 4) {
                                ShadowedCover(url: find.thumbURL, title: find.title, artist: find.artist)
                                    .frame(width: 96, height: 96)
                                Text(find.title).font(.caption.weight(.semibold)).foregroundStyle(Color.encre).lineLimit(1)
                                Text("\(find.date.formatted(.relative(presentation: .named))) · \(find.source)")
                                    .font(.caption2).foregroundStyle(Color.encre3).lineLimit(1)
                            }
                            .frame(width: 96)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var recentSearches: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Recherches", trailing: "Effacer") { recentQueriesRaw = "" }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(recentQueries.prefix(8), id: \.self) { q in
                    Button {
                        query = q
                        source = "recherche"
                        Task { await runSearch(text: q) }
                    } label: {
                        HStack {
                            Image(systemName: "clock.arrow.circlepath").foregroundStyle(Color.encre3)
                            Text(q).foregroundStyle(Color.encre)
                            Spacer()
                        }
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Color.filet)
                }
            }
        }
    }

    // MARK: - Résultats

    @ViewBuilder
    private var statusBanner: some View {
        if let lastBarcode {
            Label("Code-barres \(lastBarcode)", systemImage: "barcode").font(.footnote).foregroundStyle(Color.encre2)
        }
        if let lastCatno {
            HStack(spacing: 6) {
                Text("N° de catalogue").font(.footnote).foregroundStyle(Color.encre2)
                CatalogTicket(text: lastCatno)
            }
        }
        if let error {
            Label(error, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(Color.encre2)
        }
    }

    private var resultsList: some View {
        VStack(spacing: 0) {
            ForEach(results) { result in
                Button {
                    open(result)
                } label: {
                    HStack {
                        let parts = result.splitTitle
                        RecordRow(image: result.thumb, title: parts.title, subtitle: parts.artist,
                                  detail: detailLine(result), catno: result.catno ?? "")
                        if ownedIds.contains(result.id) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.encre)
                        } else if wantedIds.contains(result.id) {
                            Image(systemName: "heart.fill").foregroundStyle(Color.cire)
                        }
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider().overlay(Color.filet)
            }
        }
        .card(padding: 12)
    }

    private func detailLine(_ r: DiscogsSearchResult) -> String {
        [r.year, r.country, r.format?.prefix(2).joined(separator: ", ")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private func open(_ result: DiscogsSearchResult) {
        let parts = result.splitTitle
        let id = result.id
        let existing = try? context.fetch(FetchDescriptor<RecentFind>(predicate: #Predicate { $0.releaseId == id })).first
        if let existing {
            existing.date = .now
            existing.source = source
        } else {
            context.insert(RecentFind(releaseId: result.id, title: parts.title, artist: parts.artist,
                                      thumbURL: result.coverImage ?? result.thumb, source: source))
        }
        try? context.save()
        path.append(ReleaseRoute(id: result.id))
    }

    private func remember(_ q: String) {
        let clean = q.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        recentQueriesRaw = ([clean] + recentQueries.filter { $0 != clean }).prefix(10).joined(separator: "\n")
    }

    private func runSearch(text: String? = nil, barcode: String? = nil, catno: String? = nil) async {
        searching = true
        error = nil
        results = []
        lastBarcode = barcode
        lastCatno = catno
        defer { searching = false }
        let api = DiscogsClient.shared
        let text = text?.trimmingCharacters(in: .whitespaces) ?? ""
        do {
            var response: DiscogsSearchResponse
            if let barcode {
                response = try await api.search(barcode: barcode)
                // Un UPC-A est souvent lu comme EAN-13 avec un 0 en tête : on réessaie sans.
                if response.results.isEmpty, barcode.count == 13, barcode.hasPrefix("0") {
                    response = try await api.search(barcode: String(barcode.dropFirst()))
                }
            } else if let catno, !catno.isEmpty {
                // Du plus précis au plus large : n° + texte, n° seul, n° en texte libre, texte seul.
                response = try await api.search(query: text.isEmpty ? nil : text, catno: catno)
                if response.results.isEmpty, !text.isEmpty {
                    response = try await api.search(catno: catno)
                }
                if response.results.isEmpty {
                    response = try await api.search(query: catno)
                }
                if response.results.isEmpty, !text.isEmpty {
                    lastCatno = nil
                    response = try await api.search(query: text)
                }
            } else {
                response = try await api.search(query: text)
            }
            results = response.results
            if results.isEmpty {
                error = barcode != nil ? "Aucune édition trouvée pour ce code-barres." : "Aucun résultat."
            } else if (barcode != nil || lastCatno != nil), results.count == 1 {
                open(results[0])
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Grande tuile d'entrée (scan, photo), sillons en filigrane.
struct SearchTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let background: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: symbol).font(.system(size: 40, weight: .regular))
                Spacer(minLength: 12)
                Text(title).font(.serif(.title3)).multilineTextAlignment(.leading)
                Text(subtitle).font(.caption).opacity(0.8).multilineTextAlignment(.leading)
            }
            .foregroundStyle(foreground)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
            .background {
                ZStack {
                    background
                    GroovePattern(color: foreground, opacity: 0.12, spacing: 7, center: .bottomTrailing)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
        .buttonStyle(TileButtonStyle())
    }
}

private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}
