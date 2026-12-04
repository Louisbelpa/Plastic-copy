import SwiftUI

/// Toutes les éditions (pressages) d'un album « master ».
struct VersionsView: View {
    let masterId: Int
    @State private var versions: [DiscogsMasterVersion] = []
    @State private var page = 1
    @State private var pages = 1
    @State private var loading = false
    @State private var error: String?
    @State private var filter = ""

    private var visible: [DiscogsMasterVersion] {
        let q = filter.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return versions }
        return versions.filter { v in
            [v.title, v.format, v.label, v.catno, v.country, v.released]
                .compactMap { $0 }
                .contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    var body: some View {
        List {
            if let error {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
            }
            ForEach(visible) { v in
                NavigationLink(value: ReleaseRoute(id: v.id)) {
                    RecordRow(image: v.thumb,
                              title: v.label ?? v.title,
                              subtitle: v.format ?? "",
                              detail: [v.country, v.released].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "),
                              catno: v.catno ?? "")
                }
            }
            if page <= pages && filter.isEmpty {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .task(id: page) { await loadMore() }
            }
        }
        .listStyle(.plain)
        .paperBackground()
        .navigationTitle("Éditions")
        .searchable(text: $filter, prompt: "N° de catalogue, pays, format…")
    }

    private func loadMore() async {
        guard !loading, page <= pages else { return }
        loading = true
        defer { loading = false }
        do {
            let response = try await DiscogsClient.shared.masterVersions(masterId: masterId, page: page)
            versions += response.versions
            pages = response.pagination.pages
            page += 1
        } catch {
            self.error = error.localizedDescription
            pages = 0
        }
    }
}
