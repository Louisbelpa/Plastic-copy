import SwiftUI
import SwiftData

struct ListsView: View {
    @Query(sort: \RecordList.createdAt, order: .reverse) private var lists: [RecordList]
    @Environment(\.modelContext) private var context
    @State private var showNew = false
    @State private var newName = ""
    @State private var toDelete: RecordList?

    var body: some View {
        NavigationStack {
            ScrollView {
                if lists.isEmpty {
                    EmptyStateView(title: "Aucune liste", systemImage: "list.bullet.rectangle",
                                   message: "Regroupe tes disques comme tu veux : « Dimanche matin », « Pressages originaux », « À prêter »…")
                        .padding(.top, 80)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    ForEach(lists) { list in
                        NavigationLink(value: list) {
                            ListCard(list: list)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Supprimer la liste", systemImage: "trash", role: .destructive) { toDelete = list }
                        }
                    }
                }
                .padding(.horizontal)
                Button {
                    showNew = true
                } label: {
                    Label("Nouvelle liste", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.bleu)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.filet, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                }
                .padding()
            }
            .background(Color.papier.ignoresSafeArea())
            .navigationTitle("Listes")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CircleIconButton(systemName: "plus", filled: true) { showNew = true }
                }
            }
            .alert("Nouvelle liste", isPresented: $showNew) {
                TextField("Nom", text: $newName)
                Button("Annuler", role: .cancel) { newName = "" }
                Button("Créer") {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { context.insert(RecordList(name: name)); try? context.save() }
                    newName = ""
                }
            }
            .confirmationDialog("Supprimer « \(toDelete?.name ?? "") » ?", isPresented: Binding(
                get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { if let toDelete { delete(toDelete) } }
            } message: {
                Text("Les disques restent dans ta collection.")
            }
            .navigationDestination(for: RecordList.self) { ListDetailView(list: $0) }
            .withAppRoutes()
        }
    }

    private func delete(_ list: RecordList) {
        let records = list.records
        list.records.removeAll()
        context.delete(list)
        for record in records where record.isOrphan { context.delete(record) }
        try? context.save()
    }
}

/// Carte de liste : trois pochettes en éventail.
struct ListCard: View {
    let list: RecordList

    var body: some View {
        let covers = Array(list.records.prefix(3))
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                if covers.isEmpty {
                    CoverView(url: nil, title: list.name, artist: list.name)
                        .frame(width: 80, height: 80)
                }
                ForEach(Array(covers.enumerated()), id: \.offset) { item in
                    let index = item.offset
                    let record = item.element
                    let angle: Double = covers.count == 1 ? 0 : [-9.0, 9.0, 0][index]
                    let shift: CGFloat = covers.count == 1 ? 0 : [-26, 26, 0][index]
                    ShadowedCover(url: record.thumbURL ?? record.coverURL, title: record.title, artist: record.artist)
                        .frame(width: 84, height: 84)
                        .rotationEffect(.degrees(angle), anchor: .bottom)
                        .offset(x: shift)
                        .zIndex(index == 2 ? 3 : Double(index))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 104)
            VStack(alignment: .leading, spacing: 2) {
                Text(list.name).font(.serif(.headline)).foregroundStyle(Color.encre).lineLimit(2)
                Text("\(list.records.count) disque\(list.records.count > 1 ? "s" : "")")
                    .font(.caption).foregroundStyle(Color.encre2)
            }
        }
        .card(padding: 14)
    }
}

struct ListDetailView: View {
    @Bindable var list: RecordList
    @Environment(\.modelContext) private var context
    @State private var showPicker = false
    @State private var randomPick: Record?

    private var sorted: [Record] {
        list.records.sorted { ($0.artist, $0.year) < ($1.artist, $1.year) }
    }

    var body: some View {
        List {
            Section {
                TextField("Nom", text: $list.name).font(.headline)
                TextField("Description", text: $list.details, axis: .vertical).lineLimit(1...4)
            }
            Section {
                ForEach(sorted) { record in
                    NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                        RecordRow(image: record.thumbURL ?? record.coverURL, title: record.title,
                                  subtitle: record.artist, detail: record.yearText)
                    }
                }
                .onDelete { offsets in
                    let toRemove = offsets.map { sorted[$0] }
                    list.records.removeAll { r in toRemove.contains { $0.releaseId == r.releaseId } }
                    for record in toRemove where record.isOrphan { context.delete(record) }
                    try? context.save()
                }
                Button { showPicker = true } label: { Label("Ajouter des disques", systemImage: "plus") }
            } header: {
                Text("\(list.records.count) disque\(list.records.count > 1 ? "s" : "")")
            }
        }
        .paperBackground()
        .navigationTitle(list.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let pick = randomPick {
                    NavigationLink(value: ReleaseRoute(id: pick.releaseId)) {
                        Label("Au hasard", systemImage: "dice")
                    }
                    .simultaneousGesture(TapGesture().onEnded { randomPick = list.records.randomElement() })
                }
            }
        }
        .onAppear { randomPick = list.records.randomElement() }
        .sheet(isPresented: $showPicker) { AddRecordsSheet(list: list) }
    }
}

/// Choix multiple de disques (collection + envies) à mettre dans une liste.
struct AddRecordsSheet: View {
    let list: RecordList
    @Query(sort: \Record.artist) private var records: [Record]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var search = ""
    @State private var selected = Set<Int>()

    private var candidates: [Record] {
        let inList = Set(list.records.map(\.releaseId))
        return records.filter { r in
            !inList.contains(r.releaseId) && (r.inCollection || r.inWishlist) &&
            (search.isEmpty || r.title.localizedCaseInsensitiveContains(search) || r.artist.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationStack {
            List(candidates) { record in
                Button {
                    if selected.contains(record.releaseId) { selected.remove(record.releaseId) } else { selected.insert(record.releaseId) }
                } label: {
                    HStack {
                        RecordRow(image: record.thumbURL, title: record.title, subtitle: record.artist,
                                  detail: record.inCollection ? record.yearText : "Envie")
                        Spacer()
                        Image(systemName: selected.contains(record.releaseId) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected.contains(record.releaseId) ? Color.bleu : Color.encre3)
                    }
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .paperBackground()
            .searchable(text: $search)
            .navigationTitle("Ajouter à « \(list.name) »")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter (\(selected.count))") {
                        list.records += records.filter { selected.contains($0.releaseId) }
                        try? context.save()
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
    }
}

/// Feuille « Ranger dans… » depuis la fiche d'un disque.
struct ListMembershipSheet: View {
    @Bindable var record: Record
    @Query(sort: \RecordList.name) private var lists: [RecordList]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(lists) { list in
                        let member = list.records.contains { $0.releaseId == record.releaseId }
                        Button {
                            if member {
                                list.records.removeAll { $0.releaseId == record.releaseId }
                            } else {
                                list.records.append(record)
                            }
                            try? context.save()
                        } label: {
                            HStack {
                                Text(list.name).foregroundStyle(Color.encre)
                                Spacer()
                                if member { Image(systemName: "checkmark").foregroundStyle(Color.bleu) }
                            }
                        }
                    }
                }
                Section("Nouvelle liste") {
                    HStack {
                        TextField("Nom", text: $newName)
                        Button("Créer") {
                            let name = newName.trimmingCharacters(in: .whitespaces)
                            guard !name.isEmpty else { return }
                            let list = RecordList(name: name)
                            context.insert(list)
                            list.records.append(record)
                            try? context.save()
                            newName = ""
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .paperBackground()
            .navigationTitle("Ranger dans…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
