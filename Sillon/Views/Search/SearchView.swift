import SwiftUI
import SwiftData

struct SearchView: View {
    @State private var query = ""
    @State private var results: [DiscogsSearchResult] = []
    @State private var searching = false
    @State private var error: String?
    @State private var lastBarcode: String?
    @State private var showScanner = false
    @State private var showPhotoScan = false
    @State private var lastCatno: String?
    @State private var path = NavigationPath()
    @Query private var known: [Record]

    private var ownedIds: Set<Int> { Set(known.filter(\.inCollection).map(\.releaseId)) }
    private var wantedIds: Set<Int> { Set(known.filter(\.inWishlist).map(\.releaseId)) }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if results.isEmpty && !searching {
                    Section {
                        Button {
                            showScanner = true
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.system(size: 36))
                                    .foregroundStyle(Color.accentColor)
                                VStack(alignment: .leading) {
                                    Text("Scanner un code-barres").font(.headline)
                                    Text("Trouve l'édition exacte en un instant, sans limite.")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        Button {
                            showPhotoScan = true
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: "text.viewfinder")
                                    .font(.system(size: 36))
                                    .foregroundStyle(Color.accentColor)
                                VStack(alignment: .leading) {
                                    Text("Photographier pochette ou étiquette").font(.headline)
                                    Text("Lit le texte et le n° de catalogue, directement sur l'iPhone.")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                    Section {
                        Text("Astuce : cherche aussi par numéro de catalogue (ex. « PCS 7027 ») ou par inscription de la matrice.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if let lastBarcode {
                    Section { Label("Code-barres \(lastBarcode)", systemImage: "barcode").font(.footnote) }
                }
                if let lastCatno {
                    Section { Label("N° de catalogue \(lastCatno)", systemImage: "number").font(.footnote) }
                }
                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary) }
                }
                if searching {
                    HStack { Spacer(); ProgressView(); Spacer() }
                }
                ForEach(results) { result in
                    NavigationLink(value: ReleaseRoute(id: result.id)) {
                        HStack {
                            let parts = result.splitTitle
                            RecordRow(image: result.thumb,
                                      title: parts.title,
                                      subtitle: parts.artist,
                                      detail: detailLine(result))
                            Spacer()
                            if ownedIds.contains(result.id) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            } else if wantedIds.contains(result.id) {
                                Image(systemName: "heart.fill").foregroundStyle(.pink)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Chercher")
            .searchable(text: $query, prompt: "Artiste, album, n° de catalogue…")
            .onSubmit(of: .search) { Task { await runSearch(text: query) } }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showScanner = true } label: { Label("Code-barres", systemImage: "barcode.viewfinder") }
                        Button { showPhotoScan = true } label: { Label("Photo (pochette ou étiquette)", systemImage: "text.viewfinder") }
                    } label: {
                        Label("Scanner", systemImage: "camera.viewfinder")
                    }
                }
            }
            .sheet(isPresented: $showScanner) {
                BarcodeScannerSheet { code in
                    Task { await runSearch(barcode: code) }
                }
            }
            .sheet(isPresented: $showPhotoScan) {
                PhotoScanSheet(
                    onSearch: { request in
                        query = request.text
                        Task { await runSearch(text: request.text, catno: request.catno) }
                    },
                    onBarcode: { code in
                        Task { await runSearch(barcode: code) }
                    }
                )
            }
            .withAppRoutes()
        }
    }

    private func detailLine(_ r: DiscogsSearchResult) -> String {
        [r.year, r.country, r.catno, r.format?.prefix(3).joined(separator: ", ")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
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
                path.append(ReleaseRoute(id: results[0].id))
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
