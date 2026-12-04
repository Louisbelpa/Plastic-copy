import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context
    @AppStorage("username") private var username = ""
    @AppStorage("currency") private var currency = "EUR"
    @Query private var records: [Record]
    @Query private var lists: [RecordList]
    @State private var exportFile: ExportFile?
    @State private var exportError: String?
    @State private var confirmSignOut = false

    private var collection: [Record] { records.filter(\.inCollection) }
    private var wishlist: [Record] { records.filter(\.inWishlist) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Compte Discogs") {
                    LabeledContent("Utilisateur", value: username)
                    if let url = URL(string: "https://www.discogs.com/user/\(username)") {
                        Link("Voir mon profil Discogs", destination: url)
                    }
                }

                Section {
                    Button {
                        Task { await sync.syncAll(context: context) }
                    } label: {
                        HStack {
                            Label("Synchroniser maintenant", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if sync.isSyncing { ProgressView() }
                        }
                    }
                    .disabled(sync.isSyncing)
                    if sync.isSyncing {
                        Text(sync.progress).font(.caption).foregroundStyle(.secondary)
                    } else if let last = sync.lastSync {
                        LabeledContent("Dernière synchro", value: last.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let error = sync.lastError {
                        Text(error).font(.caption).foregroundStyle(.red)
                    }
                } header: {
                    Text("Synchronisation")
                } footer: {
                    Text("Collection et envies sont synchronisées dans les deux sens. Les notes et listes restent sur l'iPhone.")
                }

                Section("Statistiques") {
                    LabeledContent("Collection", value: "\(collection.count) disques")
                    LabeledContent("Envies", value: "\(wishlist.count) disques")
                    LabeledContent("Listes", value: "\(lists.count)")
                    if let value = sync.collectionValue {
                        LabeledContent("Valeur basse", value: value.minimum)
                        LabeledContent("Valeur médiane", value: value.median)
                        LabeledContent("Valeur haute", value: value.maximum)
                    }
                    let topGenres = Dictionary(grouping: collection.flatMap(\.genres), by: { $0 })
                        .mapValues(\.count).sorted { $0.value > $1.value }.prefix(5)
                    ForEach(Array(topGenres), id: \.key) { item in
                        LabeledContent(item.key, value: "\(item.value)")
                            .font(.subheadline)
                    }
                }

                Section {
                    Picker("Devise des prix", selection: $currency) {
                        ForEach(DiscogsText.currencies, id: \.self) { Text($0).tag($0) }
                    }
                } footer: {
                    Text("La valeur totale de la collection utilise la devise réglée sur ton compte Discogs.")
                }

                Section("Export") {
                    Button { export(collection, name: "sillon-collection.csv") } label: {
                        Label("Exporter la collection (CSV)", systemImage: "square.and.arrow.up")
                    }
                    Button { export(wishlist, name: "sillon-envies.csv") } label: {
                        Label("Exporter les envies (CSV)", systemImage: "square.and.arrow.up")
                    }
                    if let exportError { Text(exportError).font(.caption).foregroundStyle(.red) }
                }

                Section {
                    Button("Se déconnecter", role: .destructive) { confirmSignOut = true }
                } footer: {
                    Text("Sillon est gratuit et sans publicité. Données fournies par Discogs ; Sillon n'est pas affilié à Discogs.")
                }
            }
            .navigationTitle("Réglages")
            .sheet(item: $exportFile) { ActivityView(items: [$0.url]) }
            .confirmationDialog("Se déconnecter ?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) { sync.signOut(context: context) }
            } message: {
                Text("Les données locales (notes et listes comprises) seront effacées de cet iPhone. Ta collection Discogs n'est pas touchée.")
            }
        }
    }

    private func export(_ items: [Record], name: String) {
        do {
            exportFile = ExportFile(url: try CSVExporter.export(items, fileName: name))
            exportError = nil
        } catch {
            exportError = error.localizedDescription
        }
    }
}
