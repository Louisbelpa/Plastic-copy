import SwiftUI
import SwiftData
import Charts

/// Réglages (ouverts depuis l'avatar de la Collection).
struct SettingsView: View {
    @Environment(SyncService.self) private var sync
    @Environment(\.modelContext) private var context
    @AppStorage("username") private var username = ""
    @AppStorage("currency") private var currency = "EUR"
    @Query private var records: [Record]
    @Query private var plays: [Play]
    @State private var exportFile: ExportFile?
    @State private var exportError: String?
    @State private var confirmSignOut = false
    @State private var spin = false

    private var collection: [Record] { records.filter(\.inCollection) }
    private var wishlist: [Record] { records.filter(\.inWishlist) }

    private var topGenres: [(genre: String, count: Int)] {
        Dictionary(grouping: collection.flatMap(\.genres), by: { $0 })
            .map { (genre: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
            .prefix(6)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                profileCard
                statsCard
                settingsCard
                exportCard
                Button(role: .destructive) { confirmSignOut = true } label: {
                    Text("Se déconnecter").foregroundStyle(Color.cire).frame(maxWidth: .infinity)
                }
                .card()
                Text("Sillon est gratuit et sans publicité. Données fournies par Discogs ; Sillon n'est pas affilié à Discogs. Paroles : LRCLIB. Reconnaissance : ShazamKit.")
                    .font(.caption2)
                    .foregroundStyle(Color.encre3)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding()
        }
        .background(Color.papier.ignoresSafeArea())
        .navigationTitle("Réglages")
        .sheet(item: $exportFile) { ActivityView(items: [$0.url]) }
        .confirmationDialog("Se déconnecter ?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Se déconnecter", role: .destructive) { sync.signOut(context: context) }
        } message: {
            Text("Les données locales (notes, listes et historique d'écoute compris) seront effacées de cet iPhone. Ta collection Discogs n'est pas touchée.")
        }
    }

    private var profileCard: some View {
        HStack(spacing: 14) {
            Text(String(username.prefix(1)).uppercased())
                .font(.serif(size: 24))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Color.bleu, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(username).font(.headline).foregroundStyle(Color.encre)
                if sync.isSyncing {
                    Text(sync.progress).font(.caption).foregroundStyle(Color.encre2)
                } else if let error = sync.lastError {
                    Text(error).font(.caption).foregroundStyle(Color.cire).lineLimit(2)
                } else if let last = sync.lastSync {
                    Label("Synchronisé \(last.formatted(.relative(presentation: .named)))", systemImage: "circle.fill")
                        .font(.caption).foregroundStyle(Color.possede)
                        .labelStyle(DotLabelStyle())
                }
            }
            Spacer()
            Button {
                Task { await sync.syncAll(context: context) }
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 15, weight: .medium))
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .animation(sync.isSyncing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: spin)
                    .frame(width: 36, height: 36)
                    .background(Color.creux, in: Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.encre)
            .disabled(sync.isSyncing)
            .onChange(of: sync.isSyncing) { _, syncing in spin = syncing }
        }
        .card()
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ton bac en chiffres").font(.serif(.headline)).foregroundStyle(Color.encre)
                Spacer()
                Text("\(collection.count) disques · \(wishlist.count) envies").font(.caption).foregroundStyle(Color.encre2)
            }
            if !topGenres.isEmpty {
                Chart(topGenres, id: \.genre) { item in
                    BarMark(x: .value("Disques", item.count), y: .value("Genre", item.genre))
                        .foregroundStyle(Color.bleu.gradient)
                        .cornerRadius(4)
                        .annotation(position: .trailing) {
                            Text("\(item.count)").font(.chiffre(11)).foregroundStyle(Color.encre)
                        }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks { _ in AxisValueLabel().font(.caption).foregroundStyle(Color.encre2) }
                }
                .frame(height: CGFloat(topGenres.count) * 26)
            }
            if let value = sync.collectionValue {
                ValueGauge(minimum: value.minimum, median: value.median, maximum: value.maximum)
            }
            HStack {
                Label("\(plays.count) titres écoutés avec Sillon", systemImage: "waveform").font(.caption)
                    .foregroundStyle(Color.encre2)
                Spacer()
            }
        }
        .card()
    }

    private var settingsCard: some View {
        VStack(spacing: 0) {
            SettingsRow(symbol: "eurosign", color: Color.possede, title: "Devise des prix") {
                Picker("Devise", selection: $currency) {
                    ForEach(DiscogsText.currencies, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden()
                .tint(Color.encre2)
            }
            Divider().overlay(Color.filet).padding(.leading, 44)
            NavigationLink {
                LastFMSettingsView()
            } label: {
                SettingsRow(symbol: "dot.radiowaves.left.and.right", color: Color.cire, title: "Last.fm") {
                    HStack(spacing: 4) {
                        Text(LastFM.username ?? "Non connecté").foregroundStyle(Color.encre2)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.encre3)
                    }
                }
            }
            .buttonStyle(.plain)
            Divider().overlay(Color.filet).padding(.leading, 44)
            if let url = URL(string: "https://www.discogs.com/user/\(username)") {
                Link(destination: url) {
                    SettingsRow(symbol: "person.crop.square", color: Color.encre, title: "Mon profil Discogs") {
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(Color.encre3)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card(padding: 12)
    }

    private var exportCard: some View {
        VStack(spacing: 0) {
            Button { export(collection, name: "sillon-collection.csv") } label: {
                SettingsRow(symbol: "square.and.arrow.up", color: Color.bleu, title: "Exporter la collection") {
                    Text("CSV").font(.caption).foregroundStyle(Color.encre3)
                }
            }
            .buttonStyle(.plain)
            Divider().overlay(Color.filet).padding(.leading, 44)
            Button { export(wishlist, name: "sillon-envies.csv") } label: {
                SettingsRow(symbol: "heart", color: Color.cire, title: "Exporter les envies") {
                    Text("CSV").font(.caption).foregroundStyle(Color.encre3)
                }
            }
            .buttonStyle(.plain)
            if let exportError {
                Text(exportError).font(.caption).foregroundStyle(Color.cire).padding(.top, 6)
            }
        }
        .card(padding: 12)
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

/// Rangée de réglage : icône carrée colorée, titre, accessoire.
struct SettingsRow<Accessory: View>: View {
    let symbol: String
    let color: Color
    let title: String
    @ViewBuilder let accessory: () -> Accessory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(title).foregroundStyle(Color.encre)
            Spacer()
            accessory()
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

private struct DotLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 6))
            configuration.title
        }
    }
}

/// Connexion Last.fm : clé d'API personnelle + identifiants (le mot de passe n'est pas gardé).
struct LastFMSettingsView: View {
    @State private var apiKey = ""
    @State private var secret = ""
    @State private var user = ""
    @State private var password = ""
    @State private var working = false
    @State private var error: String?
    @State private var connected = LastFM.isConfigured

    var body: some View {
        Form {
            if connected {
                Section {
                    LabeledContent("Compte", value: LastFM.username ?? "")
                    Text("Les morceaux reconnus en mode Écoute sont scrobblés automatiquement (au moins la moitié écoutée, ou 4 minutes).")
                        .font(.footnote).foregroundStyle(Color.encre2)
                    Button("Se déconnecter de Last.fm", role: .destructive) {
                        LastFM.signOut()
                        connected = false
                    }
                }
            } else {
                Section {
                    Text("Crée gratuitement une clé d'API Last.fm (nom d'app libre, URL de rappel vide), puis colle la clé et le secret ici.")
                        .font(.footnote).foregroundStyle(Color.encre2)
                    Link("Créer une clé d'API Last.fm", destination: URL(string: "https://www.last.fm/api/account/create")!)
                }
                Section("Clé d'API") {
                    TextField("API key", text: $apiKey).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Shared secret", text: $secret)
                }
                Section("Compte Last.fm") {
                    TextField("Nom d'utilisateur", text: $user).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Mot de passe", text: $password)
                }
                if let error {
                    Section { Text(error).foregroundStyle(Color.cire).font(.footnote) }
                }
                Section {
                    Button {
                        Task { await connect() }
                    } label: {
                        if working { ProgressView() } else { Text("Se connecter") }
                    }
                    .disabled(apiKey.isEmpty || secret.isEmpty || user.isEmpty || password.isEmpty || working)
                }
            }
        }
        .paperBackground()
        .navigationTitle("Last.fm")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func connect() async {
        working = true
        error = nil
        defer { working = false }
        do {
            try await LastFM.signIn(apiKey: apiKey.trimmingCharacters(in: .whitespaces),
                                    secret: secret.trimmingCharacters(in: .whitespaces),
                                    username: user, password: password)
            password = ""
            connected = true
        } catch {
            self.error = error.localizedDescription
        }
    }
}
