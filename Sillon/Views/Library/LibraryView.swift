import SwiftUI
import SwiftData

enum LibraryKind {
    case collection, wishlist
    var title: String { self == .collection ? "Collection" : "Envies" }
}

enum LibraryLayout: String, CaseIterable, Identifiable {
    case grid, list, crate
    var id: String { rawValue }
    var label: String {
        switch self {
        case .grid: return "Grille"
        case .list: return "Liste"
        case .crate: return "Bac"
        }
    }
    var icon: String {
        switch self {
        case .grid: return "square.grid.2x2.fill"
        case .list: return "list.bullet"
        case .crate: return "tray.full.fill"
        }
    }
}

enum RecordSort: String, CaseIterable, Identifiable {
    case dateAdded, artist, title, year, label, price
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dateAdded: return "Ajout récent"
        case .artist: return "Artiste"
        case .title: return "Titre"
        case .year: return "Année"
        case .label: return "Label"
        case .price: return "Prix"
        }
    }

    func sorted(_ records: [Record]) -> [Record] {
        switch self {
        case .dateAdded: return records.sorted { $0.dateAdded > $1.dateAdded }
        case .artist: return records.sorted { (Self.artistKey($0.artist), $0.year) < (Self.artistKey($1.artist), $1.year) }
        case .title: return records.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .year: return records.sorted { ($0.year, $0.artist) < ($1.year, $1.artist) }
        case .label: return records.sorted { ($0.label, $0.catno) < ($1.label, $1.catno) }
        case .price: return records.sorted { ($0.lowestPrice ?? .infinity) < ($1.lowestPrice ?? .infinity) }
        }
    }

    /// « The Beatles » est rangé à B, sans accents.
    static func artistKey(_ artist: String) -> String {
        var a = artist.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        for prefix in ["the ", "les ", "le ", "la "] where a.hasPrefix(prefix) { a.removeFirst(prefix.count) }
        return a
    }

    /// Intercalaire du bac : lettre ou année.
    func dividerKey(_ record: Record) -> String {
        switch self {
        case .year: return record.year > 0 ? String(record.year) : "?"
        case .title: return String(record.title.prefix(1)).uppercased()
        case .label: return String(record.label.prefix(1)).uppercased()
        default:
            let first = Self.artistKey(record.artist).first.map { String($0).uppercased() } ?? "#"
            return first.first?.isLetter == true ? first : "#"
        }
    }
}

enum WishFilter: Hashable { case all, forSale, under20 }

struct LibraryView: View {
    let kind: LibraryKind
    @Query private var records: [Record]
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context
    @AppStorage("layout") private var layout: LibraryLayout = .grid
    @AppStorage("sort") private var collectionSort: RecordSort = .dateAdded
    @AppStorage("wishSort") private var wishSort: RecordSort = .price
    @AppStorage("gridColumns") private var gridColumns = 3
    @AppStorage("currency") private var currency = "EUR"
    @State private var searchText = ""
    @State private var genreFilter: String?
    @State private var formatFilter: String?
    @State private var wishFilter: WishFilter = .all
    @State private var path = NavigationPath()
    @State private var listTarget: Record?
    @State private var diceTrigger = 0
    @State private var actionError: String?

    init(kind: LibraryKind) {
        self.kind = kind
        let filter: Predicate<Record> = kind == .collection
            ? #Predicate { $0.inCollection }
            : #Predicate { $0.inWishlist }
        _records = Query(filter: filter)
    }

    private var sort: RecordSort { kind == .collection ? collectionSort : wishSort }
    private var sortBinding: Binding<RecordSort> { kind == .collection ? $collectionSort : $wishSort }

    private static let formatFamilies: [(label: String, match: String)] = [
        ("Vinyles", "vinyl"), ("CD", "cd"), ("K7", "cassette"), ("Coffrets", "box set")
    ]

    private func count(format match: String) -> Int {
        records.filter { $0.format.lowercased().contains(match) }.count
    }

    private var topGenres: [(String, Int)] {
        Dictionary(grouping: records.flatMap(\.genres), by: { $0 })
            .map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }
            .prefix(6)
            .map { $0 }
    }

    private var visible: [Record] {
        var result = records
        if let genreFilter { result = result.filter { $0.genres.contains(genreFilter) } }
        if let formatFilter { result = result.filter { $0.format.lowercased().contains(formatFilter) } }
        if kind == .wishlist {
            switch wishFilter {
            case .all: break
            case .forSale: result = result.filter { ($0.numForSale ?? 0) > 0 }
            case .under20: result = result.filter { ($0.lowestPrice ?? .infinity) < 20 }
            }
        }
        let q = searchText.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(q) || $0.artist.localizedCaseInsensitiveContains(q)
                || $0.label.localizedCaseInsensitiveContains(q) || $0.catno.localizedCaseInsensitiveContains(q)
                || $0.styles.contains(where: { $0.localizedCaseInsensitiveContains(q) })
            }
        }
        return sort.sorted(result)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if records.isEmpty {
                    emptyState
                } else if kind == .collection && layout == .crate {
                    CrateView(records: visible, sort: sort)
                        .safeAreaInset(edge: .top) { filterBar.padding(.bottom, 4) }
                } else if kind == .wishlist {
                    wishlistBody
                } else if layout == .list {
                    collectionList
                } else {
                    collectionGrid
                }
            }
            .background(Color.papier.ignoresSafeArea())
            .navigationTitle(kind.title)
            .searchable(text: $searchText, prompt: "Titre, artiste, label, n° de cat.")
            .toolbar { toolbar }
            .refreshable { await sync.syncAll(context: context) }
            .sheet(item: $listTarget) { ListMembershipSheet(record: $0) }
            .alert("Erreur", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(actionError ?? "") }
            .withAppRoutes()
            .navigationDestination(for: SettingsRoute.self) { _ in SettingsView() }
        }
    }

    // MARK: - En-têtes

    @ViewBuilder
    private var emptyState: some View {
        if sync.isSyncing {
            VStack(spacing: 12) {
                ProgressView()
                Text(sync.progress).font(.footnote).foregroundStyle(Color.encre2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EmptyStateView(
                title: kind == .collection ? "Le bac est vide" : "Aucune envie",
                systemImage: kind == .collection ? "record.circle" : "heart",
                message: "Ajoute des disques depuis l'onglet Chercher, ou tire vers le bas pour synchroniser avec Discogs."
            )
        }
    }

    private var counterCard: some View {
        let vinyls = count(format: "vinyl"), cds = count(format: "cd"), tapes = count(format: "cassette")
        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(records.count)")
                        .font(.serif(size: 44))
                        .contentTransition(.numericText(value: Double(records.count)))
                    Text(records.count > 1 ? "disques" : "disque").font(.subheadline).foregroundStyle(Color.encre2)
                }
                Text([vinyls > 0 ? "\(vinyls) vinyles" : nil, cds > 0 ? "\(cds) CD" : nil, tapes > 0 ? "\(tapes) K7" : nil]
                        .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Color.encre2)
                if sync.isSyncing {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(sync.progress).font(.caption2).foregroundStyle(Color.encre3)
                    }
                } else if let error = sync.lastError {
                    Text(error).font(.caption2).foregroundStyle(Color.cire).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if let value = sync.collectionValue {
                ValueGauge(minimum: value.minimum, median: value.median, maximum: value.maximum)
                    .frame(maxWidth: 160)
            }
        }
        .foregroundStyle(Color.encre)
        .card()
        .overlay {
            GroovePattern(opacity: 0.06, center: .trailing)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private var wishSummary: some View {
        let forSale = records.filter { ($0.numForSale ?? 0) > 0 }
        let cheapest = records.compactMap(\.lowestPrice).min()
        return HStack(spacing: 4) {
            Text("\(records.count) disques")
            Text("·")
            Text("\(forSale.count) en vente").fontWeight(.semibold).foregroundStyle(Color.encre)
            if let cheapest {
                Text("· dès \(cheapest.formatted(.currency(code: currency).precision(.fractionLength(0))))")
            }
            if sync.isRefreshingPrices { ProgressView().controlSize(.mini).padding(.leading, 4) }
        }
        .font(.subheadline)
        .foregroundStyle(Color.encre2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if kind == .collection {
                    HStack(spacing: 2) {
                        ForEach(LibraryLayout.allCases) { option in
                            Button {
                                withAnimation(.snappy) { layout = option }
                            } label: {
                                Image(systemName: option.icon)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(layout == option ? Color.papier : Color.encre2)
                                    .frame(width: 34, height: 30)
                                    .background(layout == option ? Color.encre : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.label)
                        }
                    }
                    .padding(2)
                    .background(Color.carte, in: Capsule())
                    .overlay(Capsule().stroke(Color.filet))
                } else {
                    Pill(text: "Tout", selected: wishFilter == .all) { withAnimation(.snappy) { wishFilter = .all } }
                    Pill(text: "En vente", count: records.filter { ($0.numForSale ?? 0) > 0 }.count,
                         selected: wishFilter == .forSale) { withAnimation(.snappy) { wishFilter = .forSale } }
                    Pill(text: "Moins de 20 \(currencySymbol)", selected: wishFilter == .under20) {
                        withAnimation(.snappy) { wishFilter = .under20 }
                    }
                }
                if kind == .collection {
                    Pill(text: "Tout", selected: formatFilter == nil && genreFilter == nil) {
                        withAnimation(.snappy) { formatFilter = nil; genreFilter = nil }
                    }
                }
                ForEach(Self.formatFamilies, id: \.match) { family in
                    let n = count(format: family.match)
                    if n > 0 {
                        Pill(text: family.label, count: n, selected: formatFilter == family.match) {
                            withAnimation(.snappy) { formatFilter = formatFilter == family.match ? nil : family.match }
                        }
                    }
                }
                ForEach(topGenres, id: \.0) { item in
                    Pill(text: item.0, count: item.1, selected: genreFilter == item.0) {
                        withAnimation(.snappy) { genreFilter = genreFilter == item.0 ? nil : item.0 }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 2)
        }
    }

    private var currencySymbol: String {
        let symbol = (0.0).formatted(.currency(code: currency))
            .filter { !$0.isNumber && $0 != "," && $0 != "." && !$0.isWhitespace }
        return symbol.isEmpty ? currency : symbol
    }

    // MARK: - Collection

    private var collectionGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: gridColumns)
        return ScrollView {
            VStack(spacing: 14) {
                counterCard.padding(.horizontal)
                filterBar
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(visible) { record in
                        NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                            GridCell(record: record)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { contextMenu(for: record) }
                        .scrollTransition(.animated) { content, phase in
                            content.opacity(phase.isIdentity ? 1 : 0.6).scaleEffect(phase.isIdentity ? 1 : 0.96)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 90)
            }
        }
        .simultaneousGesture(
            MagnifyGesture().onEnded { value in
                withAnimation(.snappy) {
                    gridColumns = value.magnification > 1 ? max(2, gridColumns - 1) : min(4, gridColumns + 1)
                }
            }
        )
        .overlay(alignment: .bottomTrailing) { pickButton }
    }

    private var collectionList: some View {
        List {
            Section {
                counterCard.listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 16))
                filterBar.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            .listRowSeparator(.hidden)
            Section {
                ForEach(visible) { record in
                    NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                        RecordRow(image: record.thumbURL ?? record.coverURL, title: record.title, subtitle: record.artist,
                                  detail: [record.yearText, FormatBadge.short(record.format) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "),
                                  catno: record.catno)
                    }
                    .contextMenu { contextMenu(for: record) }
                    .listRowBackground(Color.carte)
                    .listRowSeparatorTint(Color.filet)
                }
            }
        }
        .listStyle(.plain)
        .paperBackground()
        .overlay(alignment: .bottomTrailing) { pickButton }
    }

    private var pickButton: some View {
        Button {
            diceTrigger += 1
            if let pick = visible.randomElement() { path.append(ReleaseRoute(id: pick.releaseId)) }
        } label: {
            Label("Piocher", systemImage: "dice")
                .font(.subheadline.weight(.semibold))
                .symbolEffect(.bounce, value: diceTrigger)
                .foregroundStyle(Color.papier)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.encre, in: Capsule())
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        }
        .padding(20)
        .sensoryFeedback(.impact(weight: .medium), trigger: diceTrigger)
        .disabled(visible.isEmpty)
    }

    @ViewBuilder
    private func contextMenu(for record: Record) -> some View {
        Button { listTarget = record } label: { Label("Ranger dans une liste", systemImage: "text.badge.plus") }
        if let url = URL(string: "https://www.discogs.com/release/\(record.releaseId)") {
            Link(destination: url) { Label("Ouvrir sur Discogs", systemImage: "arrow.up.right.square") }
            ShareLink(item: url) { Label("Partager", systemImage: "square.and.arrow.up") }
        }
    }

    // MARK: - Envies

    private var wishlistBody: some View {
        List {
            Section {
                wishSummary.listRowBackground(Color.clear)
                filterBar.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            .listRowSeparator(.hidden)
            ForEach(visible) { record in
                NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                    WishRow(record: record, currency: currency)
                }
                .listRowBackground(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.carte).padding(.vertical, 4)
                )
                .listRowSeparator(.hidden)
                .swipeActions(edge: .leading) {
                    Button {
                        Task { await foundIt(record) }
                    } label: {
                        Label("Je l'ai trouvé !", systemImage: "checkmark.seal")
                    }
                    .tint(Color.possede)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        Task { await removeWish(record) }
                    } label: {
                        Label("Retirer", systemImage: "heart.slash")
                    }
                }
            }
        }
        .listStyle(.plain)
        .paperBackground()
    }

    private func foundIt(_ record: Record) async {
        do {
            try await sync.addToCollection(ReleaseSummary(record), context: context)
            try await sync.removeFromWishlist(record, context: context)
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func removeWish(_ record: Record) async {
        do { try await sync.removeFromWishlist(record, context: context) } catch { actionError = error.localizedDescription }
    }

    // MARK: - Barre d'outils

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if kind == .collection {
                NavigationLink(value: SettingsRoute()) {
                    Image(systemName: "person.crop.circle").font(.system(size: 17, weight: .medium))
                }
                .accessibilityLabel("Réglages")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Trier par", selection: sortBinding) {
                    ForEach(RecordSort.allCases.filter { kind == .wishlist || $0 != .price }) { Text($0.label).tag($0) }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 15, weight: .medium))
            }
            .accessibilityLabel("Trier")
        }
    }
}

struct SettingsRoute: Hashable {}

/// Cellule de la grille : pochette, badge de format, titre et artiste.
struct GridCell: View {
    let record: Record

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ShadowedCover(url: record.bestImage, title: record.title, artist: record.artist)
                .overlay(alignment: .bottomTrailing) { FormatBadge(format: record.format) }
            Text(record.title).font(.footnote.weight(.semibold)).foregroundStyle(Color.encre).lineLimit(1)
            Text(record.artist).font(.caption2).foregroundStyle(Color.encre2).lineLimit(1)
        }
    }
}

/// Rangée d'envie : le prix est l'information principale.
struct WishRow: View {
    let record: Record
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            CoverView(url: record.thumbURL ?? record.coverURL, title: record.title, artist: record.artist)
                .frame(width: 60, height: 60)
                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if record.priceDropped {
                        Circle().fill(Color.bleu).frame(width: 7, height: 7)
                            .accessibilityLabel("Prix en baisse")
                    }
                    Text(record.title).font(.headline).foregroundStyle(Color.encre).lineLimit(1)
                }
                Text(record.artist).font(.subheadline).foregroundStyle(Color.encre2).lineLimit(1)
                if !record.catno.isEmpty, record.catno.lowercased() != "none" { CatalogTicket(text: record.catno) }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 4) {
                if let price = record.lowestPrice {
                    Text("dès \(price.formatted(.currency(code: record.priceCurrency ?? currency).precision(.fractionLength(0))))")
                        .font(.chiffre(14))
                        .foregroundStyle(Color.jauneTexte)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.jaune, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text("\(record.numForSale ?? 0) offre\((record.numForSale ?? 0) > 1 ? "s" : "")")
                        .font(.caption2).foregroundStyle(Color.encre3)
                } else if record.priceUpdatedAt != nil {
                    Text("—").font(.chiffre(14)).foregroundStyle(Color.encre3)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Color.creux, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text("aucune offre").font(.caption2).foregroundStyle(Color.encre3)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
        }
        .padding(.vertical, 6)
    }
}
