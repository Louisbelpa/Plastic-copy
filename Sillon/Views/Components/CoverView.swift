import SwiftUI

/// Pochette carrée avec un disque stylisé en attendant le chargement.
struct CoverView: View {
    let url: String?
    var cornerRadius: CGFloat = 6

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let url, !url.isEmpty, let imageURL = URL(string: url) {
                    AsyncImage(url: imageURL, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFill()
                        } else {
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(Color.black.opacity(0.85)).frame(width: size * 0.8)
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 1).frame(width: size * 0.6)
                Circle().fill(Color.accentColor).frame(width: size * 0.28)
                Circle().fill(Color(.secondarySystemBackground)).frame(width: size * 0.05)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Ligne compacte : vignette + titre + artiste + infos.
struct RecordRow: View {
    let image: String?
    let title: String
    let subtitle: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            CoverView(url: image, cornerRadius: 4)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                }
            }
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}
