import SwiftUI

/// Bac à disques horizontal : la pochette centrale fait face, les autres pivotent en 3D.
struct ShelfView: View {
    let records: [Record]
    @State private var centered: Int?

    private let coverSize: CGFloat = 230

    private var current: Record? {
        records.first(where: { $0.releaseId == centered }) ?? records.first
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 24) {
                Spacer(minLength: 0)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 4) {
                        ForEach(records) { record in
                            NavigationLink(value: ReleaseRoute(id: record.releaseId)) {
                                CoverView(url: record.bestImage, cornerRadius: 4)
                                    .frame(width: coverSize, height: coverSize)
                                    .shadow(color: .black.opacity(0.3), radius: 10, y: 8)
                            }
                            .buttonStyle(.plain)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .rotation3DEffect(.degrees(phase.value * -55),
                                                      axis: (x: 0, y: 1, z: 0),
                                                      perspective: 0.5)
                                    .scaleEffect(1 - abs(phase.value) * 0.22)
                                    .opacity(1 - abs(phase.value) * 0.35)
                            }
                            .id(record.releaseId)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, max(0, (geo.size.width - coverSize) / 2), for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
                .frame(height: coverSize + 30)

                if let current {
                    VStack(spacing: 4) {
                        Text(current.title).font(.title3.bold()).lineLimit(2)
                        Text(current.artist).foregroundStyle(.secondary)
                        Text([current.yearText, current.format].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .animation(.default, value: centered)
                }

                Button {
                    withAnimation(.spring) { centered = records.randomElement()?.releaseId }
                } label: {
                    Label("Piocher au hasard", systemImage: "dice")
                }
                .buttonStyle(.bordered)

                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}
