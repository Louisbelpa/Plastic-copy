import SwiftUI

/// Pochette carrée : image Discogs, lustre « carton plastifié », remplaçant aux initiales.
struct CoverView: View {
    let url: String?
    var cornerRadius: CGFloat = 4
    /// Sert au remplaçant (initiales et couleur stable).
    var title: String = ""
    var artist: String = ""
    var gloss = true

    var body: some View {
        Color.creux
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
            .overlay {
                if gloss {
                    LinearGradient(colors: [.white.opacity(0.18), .white.opacity(0)],
                                   startPoint: .topLeading, endPoint: .center)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Self.color(for: title + artist)
                GroovePattern(color: .white, opacity: 0.12, spacing: max(3, side / 40), center: .bottomTrailing)
                Text(Self.initials(artist.isEmpty ? title : artist))
                    .font(.serif(size: side * 0.3, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
                    .minimumScaleFactor(0.5)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    static func initials(_ name: String) -> String {
        let words = name.split(separator: " ").filter { $0.first?.isLetter == true }
        let letters = words.prefix(2).compactMap(\.first).map { String($0).uppercased() }
        return letters.isEmpty ? "♪" : letters.joined()
    }

    private static let placeholderColors: [Color] = [
        Color(hex: "2B44C4"), Color(hex: "C8414B"), Color(hex: "2F7D57"), Color(hex: "B7791F"),
        Color(hex: "5B4B8A"), Color(hex: "1F6F8B"), Color(hex: "8C4A2F"), Color(hex: "3A3A3A")
    ]

    static func color(for seed: String) -> Color {
        var hash: UInt64 = 5381
        for byte in seed.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        return placeholderColors[Int(hash % UInt64(placeholderColors.count))]
    }
}

/// Pochette avec double ombre (contact + portée).
struct ShadowedCover: View {
    let url: String?
    var title = ""
    var artist = ""
    var cornerRadius: CGFloat = 4
    var tint: Color = .black

    var body: some View {
        CoverView(url: url, cornerRadius: cornerRadius, title: title, artist: artist)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
            .shadow(color: tint.opacity(0.30), radius: 10, y: 6)
    }
}

/// Ligne compacte : vignette + titre + artiste + infos + ticket catalogue.
struct RecordRow: View {
    let image: String?
    let title: String
    let subtitle: String
    let detail: String
    var catno: String = ""

    var body: some View {
        HStack(spacing: 12) {
            CoverView(url: image, cornerRadius: 4, title: title, artist: subtitle)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).foregroundStyle(Color.encre).lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.encre2).lineLimit(1)
                }
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(Color.encre3).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if !catno.isEmpty, catno.lowercased() != "none" {
                CatalogTicket(text: catno)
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
