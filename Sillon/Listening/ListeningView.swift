import SwiftUI
import SwiftData
import AVKit

/// Onglet Écoute : ce qui tourne sur la platine, la face, les paroles, l'historique.
struct ListeningView: View {
    @Environment(ListeningService.self) private var listening
    @Environment(\.modelContext) private var context
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if listening.nowPlaying != nil {
                        NowPlayingSection(showPicker: $showPicker)
                    } else {
                        idleSection
                    }
                    ListeningStats()
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .background(Color.papier.ignoresSafeArea())
            .navigationTitle("Écoute")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { HistoryView() } label: { Image(systemName: "clock.arrow.circlepath") }
                        .accessibilityLabel("Historique d'écoute")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    AirPlayButton().frame(width: 36, height: 36)
                }
            }
            .sheet(isPresented: $showPicker) { RecordPickerSheet() }
            .withAppRoutes()
        }
    }

    private var idleSection: some View {
        VStack(spacing: 18) {
            ZStack {
                if listening.state == .listening {
                    PulseRings().frame(width: 300, height: 300)
                }
                SpinningRecord(label: "Sillon", speed: listening.state == .listening ? 1.8 : 0)
                    .frame(width: 220, height: 220)
            }
            .frame(height: 300)

            VStack(spacing: 6) {
                Text(listening.state == .listening ? "J'écoute…" : "Qu'est-ce qui tourne ?")
                    .font(.serif(.title)).foregroundStyle(Color.encre)
                Text(listening.state == .listening
                     ? "Rapproche l'iPhone des enceintes, ou branche ta platine en USB."
                     : "Sillon reconnaît le morceau, retrouve le disque dans ta collection, affiche les paroles et te prévient quand il faut retourner la face.")
                    .font(.callout).foregroundStyle(Color.encre2).multilineTextAlignment(.center)
            }
            .padding(.horizontal)

            InputStatus()

            if case .error(let message) = listening.state {
                Label(message, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(Color.cire)
            }

            if listening.state == .listening {
                Button("Arrêter") { listening.stop() }.buttonStyle(OutlineButtonStyle())
            } else {
                Button {
                    Task { await listening.start(context: context) }
                } label: {
                    Label("Écouter", systemImage: "waveform")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            Button {
                showPicker = true
            } label: {
                Label("Je mets un disque de ma collection…", systemImage: "record.circle")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.bleu)
        }
        .padding(.top, 8)
    }
}

// MARK: - En cours

private struct NowPlayingSection: View {
    @Environment(ListeningService.self) private var listening
    @Environment(\.modelContext) private var context
    @Binding var showPicker: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            let date = timeline.date
            let estimated = listening.estimate(at: date)
            let track = estimated.index.flatMap { i in listening.record.map { $0.tracks[i] } }
            VStack(spacing: 18) {
                InputStatus()

                SpinningRecord(artworkURL: listening.record?.bestImage ?? listening.nowPlaying?.artworkURL?.absoluteString,
                               speed: listening.state == .listening || listening.record != nil ? 1.8 : 0)
                    .frame(width: 250, height: 250)

                VStack(spacing: 6) {
                    Text(track?.title ?? listening.nowPlaying?.title ?? "")
                        .font(.serif(size: 26)).foregroundStyle(Color.encre)
                        .multilineTextAlignment(.center)
                        .contentTransition(.opacity)
                    Text(listening.record?.artist ?? listening.nowPlaying?.artist ?? "")
                        .font(.headline).foregroundStyle(Color.bleu)
                    if let record = listening.record {
                        NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                            HStack(spacing: 6) {
                                Text(record.title).font(.subheadline).foregroundStyle(Color.encre2).lineLimit(1)
                                if let track, !track.side.isEmpty {
                                    MetaTag(text: track.side.first?.isLetter == true ? "Face \(track.side)" : "Disque \(track.side)")
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)

                if let track, track.duration > 0 {
                    progress(elapsed: estimated.elapsed, duration: Double(track.duration))
                }

                if listening.record != nil {
                    sideCard(at: date, currentIndex: estimated.index)
                } else {
                    notInCollectionCard
                }

                LyricsCard(lyrics: listening.lyrics, position: estimated.elapsed)

                HStack(spacing: 12) {
                    if listening.record != nil {
                        Button("Pas ce disque") { listening.detachRecord() }.buttonStyle(OutlineButtonStyle())
                    }
                    Button("Arrêter") { listening.stop() }
                        .buttonStyle(PrimaryButtonStyle(color: .encre, foreground: .papier))
                }
            }
        }
    }

    private func progress(elapsed: TimeInterval, duration: Double) -> some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.creux)
                    Capsule().fill(Color.encre).frame(width: geo.size.width * min(1, elapsed / duration))
                }
            }
            .frame(height: 5)
            HStack {
                Text(ReleaseDetailView.duration(Int(min(elapsed, duration))))
                Spacer()
                Text("-" + ReleaseDetailView.duration(Int(max(0, duration - elapsed))))
            }
            .font(.chiffre(11, weight: .medium)).foregroundStyle(Color.encre3)
        }
        .padding(.horizontal, 8)
    }

    private func sideCard(at date: Date, currentIndex: Int?) -> some View {
        let tracks = listening.record?.tracks ?? []
        let side = currentIndex.map { tracks[$0].side } ?? ""
        let remaining = listening.sideRemaining(at: date)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(side.isEmpty ? "Titres" : "Face \(side)").font(.serif(.headline)).foregroundStyle(Color.encre)
                Spacer()
                if let remaining {
                    if remaining.seconds <= 1 {
                        Label(remaining.nextSide.map { "Retourne : face \($0)" } ?? "Disque terminé",
                              systemImage: "arrow.uturn.down.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.jauneTexte)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.jaune, in: Capsule())
                    } else {
                        Text("Fin de face dans \(ReleaseDetailView.duration(Int(remaining.seconds)))")
                            .font(.caption).foregroundStyle(Color.encre2)
                    }
                }
            }
            ForEach(Array(tracks.enumerated()).filter { $0.element.side == side }, id: \.offset) { item in
                let isCurrent = item.offset == currentIndex
                Button {
                    if let record = listening.record {
                        Task { await listening.manualStart(record: record, trackIndex: item.offset, context: context) }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text(item.element.position).font(.code)
                            .foregroundStyle(isCurrent ? Color.bleu : Color.encre3)
                            .frame(width: 30, alignment: .leading)
                        Text(item.element.title)
                            .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? Color.encre : Color.encre2)
                            .lineLimit(1)
                        Spacer()
                        if isCurrent {
                            Image(systemName: "waveform").foregroundStyle(Color.bleu)
                                .symbolEffect(.variableColor.iterative, isActive: true)
                        } else if item.element.duration > 0 {
                            Text(ReleaseDetailView.duration(item.element.duration))
                                .font(.chiffre(12, weight: .medium)).foregroundStyle(Color.encre3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private var notInCollectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pas trouvé dans ta collection").font(.serif(.headline)).foregroundStyle(Color.encre)
            Text("Le morceau est reconnu, mais aucun disque de ta collection ne le contient (ou l'artiste est écrit autrement sur Discogs).")
                .font(.footnote).foregroundStyle(Color.encre2)
            Button("Choisir le disque") { showPicker = true }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.bleu)
            if let url = listening.nowPlaying?.appleMusicURL {
                Link("Ouvrir dans Apple Music", destination: url).font(.subheadline).foregroundStyle(Color.bleu)
            }
        }
        .card()
    }
}

/// Paroles synchronisées : la ligne en cours en encre, défilement automatique.
private struct LyricsCard: View {
    let lyrics: Lyrics?
    let position: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Paroles").font(.serif(.headline)).foregroundStyle(Color.encre)
            if let lyrics, lyrics.isSynced {
                let current = lyrics.currentIndex(at: position)
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(lyrics.lines) { line in
                                Text(line.text)
                                    .font(.serif(.title3, weight: line.id == current ? .bold : .regular))
                                    .foregroundStyle(line.id == current ? Color.encre : Color.encre3)
                                    .id(line.id)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 60)
                    }
                    .frame(height: 240)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                                                 .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .onChange(of: current) { _, new in
                        if let new { withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(new, anchor: .center) } }
                    }
                }
            } else if let plain = lyrics?.plain {
                Text(plain).font(.subheadline).foregroundStyle(Color.encre2).lineLimit(14)
            } else {
                Text("Pas de paroles trouvées pour ce morceau.").font(.footnote).foregroundStyle(Color.encre3)
            }
        }
        .card()
    }
}

/// Entrée audio utilisée, et diffusion de la platine.
private struct InputStatus: View {
    @Environment(ListeningService.self) private var listening

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(listening.state == .listening ? Color.possede : Color.encre3)
                    .frame(width: 8, height: 8)
                Text(listening.state == .listening ? "À l'écoute · \(listening.inputName)" : "Micro ou entrée USB")
                    .font(.caption.weight(.medium)).foregroundStyle(Color.encre2)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Color.carte, in: Capsule())
            .overlay(Capsule().stroke(Color.filet))

            if listening.state == .listening && listening.isExternalInput {
                Toggle(isOn: Binding(get: { listening.passthrough }, set: { listening.setPassthrough($0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Diffuser la platine").font(.subheadline.weight(.semibold)).foregroundStyle(Color.encre)
                        Text("Vers AirPlay ou Bluetooth (bouton en haut à droite).").font(.caption).foregroundStyle(Color.encre2)
                    }
                }
                .tint(Color.bleu)
                .card(padding: 14)
            }
        }
    }
}

private struct PulseRings: View {
    @State private var animate = false
    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Color.bleu.opacity(0.35), lineWidth: 1.5)
                    .scaleEffect(animate ? 1.15 : 0.75)
                    .opacity(animate ? 0 : 1)
                    .animation(.easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(i) * 0.8), value: animate)
            }
        }
        .onAppear { animate = true }
    }
}

/// Bouton système de choix de sortie audio (AirPlay, Bluetooth).
struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = UIColor(named: "Encre")
        view.activeTintColor = UIColor(named: "BleuPressage")
        return view
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

// MARK: - Choix manuel du disque

private struct RecordPickerSheet: View {
    @Query(filter: #Predicate<Record> { $0.inCollection }, sort: \Record.artist) private var records: [Record]
    @Environment(ListeningService.self) private var listening
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var filtered: [Record] {
        search.isEmpty ? records : records.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.artist.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { record in
                NavigationLink {
                    TrackPicker(record: record) { index in
                        Task {
                            await listening.manualStart(record: record, trackIndex: index, context: context)
                            dismiss()
                        }
                    }
                } label: {
                    RecordRow(image: record.thumbURL, title: record.title, subtitle: record.artist, detail: record.yearText)
                }
                .listRowBackground(Color.carte)
            }
            .listStyle(.plain)
            .paperBackground()
            .searchable(text: $search, prompt: "Titre ou artiste")
            .navigationTitle("Quel disque ?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
        }
    }
}

private struct TrackPicker: View {
    let record: Record
    let onPick: (Int) -> Void
    @State private var tracks: [StoredTrack] = []
    @State private var loading = false

    var body: some View {
        List {
            if loading { ProgressView() }
            ForEach(Array(tracks.enumerated()), id: \.offset) { item in
                Button { onPick(item.offset) } label: {
                    HStack {
                        Text(item.element.position).font(.code).foregroundStyle(Color.encre3).frame(width: 34, alignment: .leading)
                        Text(item.element.title).foregroundStyle(Color.encre)
                        Spacer()
                        if item.element.duration > 0 {
                            Text(ReleaseDetailView.duration(item.element.duration)).font(.chiffre(12)).foregroundStyle(Color.encre3)
                        }
                    }
                }
                .listRowBackground(Color.carte)
            }
        }
        .listStyle(.plain)
        .paperBackground()
        .navigationTitle("Je commence par…")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            tracks = record.tracks
            guard tracks.isEmpty else { return }
            loading = true
            let currency = UserDefaults.standard.string(forKey: "currency") ?? "EUR"
            if let release = try? await DiscogsClient.shared.release(id: record.releaseId, currency: currency) {
                record.tracks = StoredTrack.from(release.tracklist)
                tracks = record.tracks
            }
            loading = false
        }
    }
}

// MARK: - Statistiques et historique

private struct ListeningStats: View {
    @Query(sort: \Play.date, order: .reverse) private var plays: [Play]
    @Query(filter: #Predicate<Record> { $0.inCollection }) private var owned: [Record]

    private var weekPlays: [Play] {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: .now) ?? .now
        return plays.filter { $0.date >= start }
    }

    private var topRecords: [(id: Int, count: Int)] {
        Dictionary(grouping: plays.compactMap(\.releaseId), by: { $0 })
            .map { (id: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
            .prefix(4)
            .map { $0 }
    }

    /// Disques jamais passés avec Sillon : de quoi ressortir des oubliés.
    private var forgotten: [Record] {
        let played = Set(plays.compactMap(\.releaseId))
        return Array(owned.filter { !played.contains($0.releaseId) }.shuffled().prefix(6))
    }

    var body: some View {
        VStack(spacing: 18) {
            if !plays.isEmpty {
                HStack(spacing: 0) {
                    statBlock("\(weekPlays.count)", "titres cette semaine")
                    Rectangle().fill(Color.filet).frame(width: 1, height: 40)
                    statBlock("\(Set(weekPlays.compactMap(\.releaseId)).count)", "disques passés")
                    Rectangle().fill(Color.filet).frame(width: 1, height: 40)
                    statBlock("\(plays.count)", "au total")
                }
                .card(padding: 14)
            }

            if !topRecords.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Les plus écoutés")
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(topRecords, id: \.id) { item in
                            if let record = owned.first(where: { $0.releaseId == item.id }) {
                                NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ShadowedCover(url: record.bestImage, title: record.title, artist: record.artist)
                                        Text(record.title).font(.caption.weight(.semibold)).foregroundStyle(Color.encre).lineLimit(1)
                                        Text("\(item.count) titres").font(.caption2).foregroundStyle(Color.encre3)
                                    }
                                }
                                .buttonStyle(.plain)
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }

            if !forgotten.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "À ressortir du bac")
                    Text("Jamais passés depuis que Sillon écoute.").font(.caption).foregroundStyle(Color.encre2)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                        ForEach(forgotten) { record in
                            NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                                GridCell(record: record)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func statBlock(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.chiffre(22)).foregroundStyle(Color.encre)
            Text(caption).font(.caption2).foregroundStyle(Color.encre2).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

struct HistoryView: View {
    @Query(sort: \Play.date, order: .reverse) private var plays: [Play]
    @Environment(\.modelContext) private var context

    private var days: [(day: Date, plays: [Play])] {
        Dictionary(grouping: plays, by: { Calendar.current.startOfDay(for: $0.date) })
            .map { (day: $0.key, plays: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        List {
            if plays.isEmpty {
                Text("Rien pour l'instant. Lance l'écoute pendant que tes disques tournent.")
                    .font(.footnote).foregroundStyle(Color.encre2)
                    .listRowBackground(Color.clear)
            }
            ForEach(days, id: \.day) { group in
                Section {
                    ForEach(group.plays) { play in
                        HStack(spacing: 12) {
                            CoverView(url: play.artworkURL, title: play.album, artist: play.artist)
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(play.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.encre).lineLimit(1)
                                Text([play.artist, play.album].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(Color.encre2).lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(play.date.formatted(date: .omitted, time: .shortened))
                                    .font(.chiffre(12, weight: .medium)).foregroundStyle(Color.encre3)
                                if play.scrobbled {
                                    Image(systemName: "dot.radiowaves.left.and.right").font(.caption2).foregroundStyle(Color.cire)
                                }
                            }
                        }
                        .listRowBackground(Color.carte)
                    }
                    .onDelete { offsets in
                        offsets.map { group.plays[$0] }.forEach { context.delete($0) }
                        try? context.save()
                    }
                } header: {
                    Text(group.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(.serif(.subheadline, weight: .semibold)).foregroundStyle(Color.encre2).textCase(nil)
                }
            }
        }
        .paperBackground()
        .navigationTitle("Historique")
        .navigationBarTitleDisplayMode(.inline)
    }
}
