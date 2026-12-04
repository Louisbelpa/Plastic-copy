import SwiftUI

/// Bac de disquaire : on feuillette verticalement, la pochette courante est debout,
/// celles de derrière dépassent, intercalaires bleus quand la lettre (ou l'année) change.
struct CrateView: View {
    let records: [Record]
    let sort: RecordSort
    @State private var centered: Int?
    @State private var diceTrigger = 0

    private let coverSize: CGFloat = 250

    private var current: Record? {
        records.first(where: { $0.releaseId == centered }) ?? records.first
    }

    /// Index de la première pochette de chaque intercalaire.
    private var dividers: [(key: String, id: Int)] {
        var result: [(key: String, id: Int)] = []
        var last: String?
        for record in records {
            let key = sort.dividerKey(record)
            if key != last { result.append((key: key, id: record.releaseId)); last = key }
        }
        return result
    }

    var body: some View {
        let dividerIds = Dictionary(uniqueKeysWithValues: dividers.map { ($0.id, $0.key) })
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: -(coverSize - 64)) {
                        ForEach(records) { record in
                            crateCard(record, divider: dividerIds[record.releaseId])
                                .id(record.releaseId)
                                .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                    content
                                        // Devant (en dessous) : couchées vers nous et effacées.
                                        // Derrière (au-dessus) : légèrement basculées et assombries.
                                        .rotation3DEffect(.degrees(phase.value > 0 ? -70 * phase.value : -12 * phase.value),
                                                          axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                                        .opacity(phase.value > 0 ? 1 - min(1, phase.value * 1.8) : 1)
                                        .brightness(phase.value < 0 ? 0.08 * phase.value : 0)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.top, max(0, geo.size.height * 0.36 - coverSize / 2), for: .scrollContent)
                .contentMargins(.bottom, geo.size.height * 0.64, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .top)
                .sensoryFeedback(.selection, trigger: centered)

                crateFront(height: geo.size.height * 0.42)
            }
            .overlay(alignment: .trailing) { alphabetIndex.padding(.bottom, geo.size.height * 0.42) }
        }
    }

    private func crateCard(_ record: Record, divider: String?) -> some View {
        NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
            ShadowedCover(url: record.bestImage, title: record.title, artist: record.artist, cornerRadius: 3)
                .frame(width: coverSize, height: coverSize)
                .overlay(alignment: .topLeading) {
                    if let divider {
                        Text(divider)
                            .font(.serif(size: 18))
                            .foregroundStyle(.white)
                            .frame(minWidth: 30, minHeight: 34)
                            .padding(.horizontal, 4)
                            .background(Color.bleu, in: UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6))
                            .offset(x: 14, y: -30)
                    }
                }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.top, divider != nil ? 30 : 0)
    }

    /// Rebord avant du bac, avec les infos du disque courant.
    private func crateFront(height: CGFloat) -> some View {
        VStack(spacing: 10) {
            Capsule().fill(Color.filet).frame(width: 64, height: 6).padding(.top, 10)
            if let current {
                VStack(spacing: 4) {
                    Text(current.title).font(.serif(.title2, weight: .semibold)).foregroundStyle(Color.encre)
                        .lineLimit(1)
                    Text(current.artist).foregroundStyle(Color.encre2).lineLimit(1)
                    HStack(spacing: 6) {
                        if current.year > 0 { MetaTag(text: String(current.year)) }
                        if let format = FormatBadge.short(current.format) { MetaTag(text: format) }
                        if !current.catno.isEmpty, current.catno.lowercased() != "none" { CatalogTicket(text: current.catno) }
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .animation(.snappy, value: centered)

                HStack(spacing: 12) {
                    Button {
                        diceTrigger += 1
                        withAnimation(.spring(duration: 0.6)) { centered = records.randomElement()?.releaseId }
                    } label: {
                        Label("Piocher", systemImage: "dice").symbolEffect(.bounce, value: diceTrigger)
                    }
                    .buttonStyle(OutlineButtonStyle())
                    NavigationLink(value: ReleaseRoute(id: current.releaseId)) {
                        Text("Ouvrir la fiche")
                    }
                    .buttonStyle(PrimaryButtonStyle(color: .encre, foreground: .papier))
                }
                .padding(.horizontal, 20)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(Color.creux)
                .shadow(color: .black.opacity(0.18), radius: 14, y: -6)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var alphabetIndex: some View {
        VStack(spacing: 1) {
            ForEach(dividers.prefix(28), id: \.id) { divider in
                Button {
                    withAnimation(.snappy) { centered = divider.id }
                } label: {
                    Text(divider.key.count > 2 ? String(divider.key.suffix(2)) : divider.key)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(current.map { sort.dividerKey($0) } == divider.key ? Color.papier : Color.bleu)
                        .frame(width: 18, height: 14)
                        .background(current.map { sort.dividerKey($0) } == divider.key ? Color.bleu : Color.clear, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.trailing, 6)
    }
}
