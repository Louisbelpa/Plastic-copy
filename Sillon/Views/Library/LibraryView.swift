import SwiftUI
import SwiftData

enum LibraryKind {
    case collection, wishlist
    var title: String { self == .collection ? "Collection" : "Envies" }
}

enum LibraryLayout: String, CaseIterable, Identifiable {
    case grid, list, shelf
    var id: String { rawValue }
    var label: String {
        switch self {
        case .grid: return "Grille"
        case .list: return "Liste"
        case .shelf: return "Étagère"
        }
    }
    var icon: String {
        switch self {
        case .grid: return "square.grid.3x3"
        case .list: return "list.bullet"
        case .shelf: return "rectangle.stack"
        }
    }
}

enum RecordSort: String, CaseIterable, Identifiable {
    case dateAdded, artist, title, year, label
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dateAdded: return "Ajout récent"
        case .artist: return "Artiste"
        case .title: return "Titre"
        case .year: return "Année"
        case .label: return "Label"
        }
    }

    func sorted(_ records: [Record]) -> [Record] {
        switch self {
        case .dateAdded: return records.sorted { $0.dateAdded > $1.dateAdded }
        case .artist: return records.sorted { ($0.artist, $0.year) < ($1.artist, $1.year) }
        case .title: return records.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .year: return records.sorted { ($0.year, $0.artist) < ($1.year, $1.artist) }
        case .label: return records.sorted { ($0.label, $0.catno) < ($1.label, $1.catno) }
        }
    }
}

struct LibraryView: View {
    let kind: LibraryKind
    @Query private var records: [Record]
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context
    @AppStorage("layout") private var layout: LibraryLayout = .grid
    @AppStorage("sort") private var sort: RecordSort = .dateAdded
    @State private var searchText = ""
    @State private var genreFilter: String?
    @State private var formatFilter: String?
    @State private var path = NavigationPath()

    init(kind: LibraryKind) {
        self.kind = kind
        let filter: Predicate<Record> = kind == .collection
            ? #Predicate { $0.inCollection }
            : #Predicate { $0.inWishlist }
        _records = Query(filter: filter)
    }

    private var allGenres: [String] {
        Array(Set(records.flatMap(\.genres))).sorted()
    }

    private static let formatFamilies = ["Vinyl", "CD", "Cassette", "Box Set", "File"]

    private var visible: [Record] {
        var result = records
        if let genreFilter { result = result.filter { $0.genres.contains(genreFilter) } }
        if let formatFilter { result = result.filter { $0.format.localizedCaseInsensitiveContains(formatFilter) } }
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
            content
                .navigationTitle(kind.title)
                .searchable(text: $searchText, prompt: "Titre, artiste, label, n° de catalogue")
                .toolbar { toolbar }
                .refreshable { await sync.syncAll(context: context) }
                .withAppRoutes()
        }
    }

    @ViewBuilder
    private var content: some View {
        let items = visible
        if records.isEmpty {
            if sync.isSyncing {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(sync.progress).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView(
                    kind == .collection ? "Collection vide" : "Aucune envie",
                    systemImage: kind == .collection ? "square.stack" : "heart",
                    description: Text("Ajoute des disques depuis l'onglet Chercher, ou tire vers le bas pour synchroniser avec Discogs.")
                )
            }
        } else if items.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            switch layout {
            case .grid: gridLayout(items)
            case .list: listLayout(items)
            case .shelf: ShelfView(records: items)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(visible.count) disque\(visible.count > 1 ? "s" : "")")
                    .font(.subheadline.weight(.semibold))
                if sync.isSyncing {
                    ProgressView().controlSize(.mini)
                    Text(sync.progress).font(.caption).foregroundStyle(.secondary)
                }
            }
            if kind == .collection, let value = sync.collectionValue {
                Text("Valeur estimée : \(value.minimum) · \(value.median) · \(value.maximum)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = sync.lastError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func gridLayout(_ items: [Record]) -> some View {
        ScrollView {
            header.padding(.horizontal)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 16) {
                ForEach(items) { record in
                    NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                        VStack(alignment: .leading, spacing: 4) {
                            CoverView(url: record.bestImage)
                                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                            Text(record.title).font(.caption.weight(.semibold)).lineLimit(1)
                            Text(record.artist).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
    }

    private func listLayout(_ items: [Record]) -> some View {
        List {
            Section {
                ForEach(items) { record in
                    NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                        RecordRow(image: record.thumbURL ?? record.coverURL,
                                  title: record.title,
                                  subtitle: record.artist,
                                  detail: [record.yearText, record.label, record.catno, record.format]
                                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    }
                }
            } header: {
                header.textCase(nil)
            }
        }
        .listStyle(.plain)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                if let pick = visible.randomElement() { path.append(ReleaseRoute(id: pick.releaseId)) }
            } label: {
                Label("Au hasard", systemImage: "dice")
            }
            .disabled(visible.isEmpty)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Affichage", selection: $layout) {
                    ForEach(LibraryLayout.allCases) { Label($0.label, systemImage: $0.icon).tag($0) }
                }
                Picker("Trier par", selection: $sort) {
                    ForEach(RecordSort.allCases) { Text($0.label).tag($0) }
                }
                Menu("Format") {
                    Picker("Format", selection: $formatFilter) {
                        Text("Tous").tag(String?.none)
                        ForEach(Self.formatFamilies, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }
                Menu("Genre") {
                    Picker("Genre", selection: $genreFilter) {
                        Text("Tous").tag(String?.none)
                        ForEach(allGenres, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }
            } label: {
                Label("Options", systemImage: (genreFilter != nil || formatFilter != nil)
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
        }
    }
}
