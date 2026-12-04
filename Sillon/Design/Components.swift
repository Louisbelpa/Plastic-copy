import SwiftUI

// MARK: - Ticket catalogue : étiquette jaune à œillet, en SF Mono

struct CatalogTicket: View {
    let text: String
    var large = false

    var body: some View {
        HStack(spacing: large ? 8 : 5) {
            Circle()
                .stroke(Color.jauneTexte.opacity(0.55), lineWidth: 1)
                .frame(width: large ? 8 : 5, height: large ? 8 : 5)
            Text(text)
                .font(large ? .system(size: 22, weight: .semibold, design: .monospaced) : .code)
                .lineLimit(1)
        }
        .foregroundStyle(Color.jauneTexte)
        .padding(.horizontal, large ? 14 : 7)
        .padding(.vertical, large ? 8 : 3)
        .background(large ? Color.jaune : Color.jauneTeinte,
                    in: RoundedRectangle(cornerRadius: large ? 8 : 4, style: .continuous))
    }
}

// MARK: - Motif sillons : cercles concentriques en filigrane

struct GroovePattern: View {
    var color: Color = .encre
    var opacity: Double = 0.09
    var spacing: CGFloat = 6
    var center: UnitPoint = .center

    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width * center.x, y: size.height * center.y)
            let maxRadius = hypot(max(c.x, size.width - c.x), max(c.y, size.height - c.y))
            var r = spacing
            while r < maxRadius {
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(color.opacity(opacity)), lineWidth: 1)
                r += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Carte

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.carte, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: Color.encre.opacity(0.06), radius: 12, y: 6)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }

    /// Fond papier pour un écran (List / Form compris).
    func paperBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Color.papier.ignoresSafeArea())
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.serif(.title3, weight: .semibold)).foregroundStyle(Color.encre)
            Spacer()
            if let trailing, let action {
                Button(trailing, action: action).font(.subheadline).foregroundStyle(Color.bleu)
            }
        }
    }
}

// MARK: - Boutons

struct CircleIconButton: View {
    let systemName: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(filled ? Color.papier : Color.encre)
                .frame(width: 36, height: 36)
                .background(filled ? Color.bleu : Color.carte, in: Circle())
                .shadow(color: Color.encre.opacity(filled ? 0 : 0.08), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .bleu
    var foreground: Color = .white
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(color, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.encre)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Color.carte, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.filet, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

// MARK: - Pastilles

struct Pill: View {
    let text: String
    var count: Int?
    var selected = false
    var monospaced = false
    var dimmed = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if selected && !monospaced { Image(systemName: "checkmark").font(.caption2.weight(.bold)) }
                Text(text)
                    .font(monospaced ? .code : .subheadline.weight(selected ? .semibold : .regular))
                    .lineLimit(2)
                if let count {
                    Text("\(count)").font(.caption.monospacedDigit())
                        .foregroundStyle(selected ? Color.papier.opacity(0.7) : Color.encre3)
                }
            }
            .foregroundStyle(selected ? Color.papier : (dimmed ? Color.encre3 : Color.encre))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(selected ? Color.encre : Color.carte, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Color.filet, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct MetaTag: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.encre2)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.creux, in: Capsule())
    }
}

/// Badge de format posé sur une pochette (LP, 2LP, 7", CD, K7).
struct FormatBadge: View {
    let format: String
    var body: some View {
        if let label = FormatBadge.short(format) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .padding(5)
        }
    }

    static func short(_ format: String) -> String? {
        let f = format.lowercased()
        if f.contains("box set") { return "Box" }
        if f.contains("cassette") { return "K7" }
        if f.contains("cd") { return "CD" }
        if f.contains("7\"") { return "7\"" }
        if f.contains("10\"") { return "10\"" }
        if f.contains("vinyl") || f.contains("lp") {
            if let n = Int(f.prefix(while: \.isNumber)), n > 1 { return "\(n)LP" }
            return "LP"
        }
        return nil
    }
}

// MARK: - Jauge de valeur (basse / médiane / haute)

struct ValueGauge: View {
    let minimum: String
    let median: String
    let maximum: String

    private var position: Double {
        guard let lo = Self.amount(minimum), let mid = Self.amount(median), let hi = Self.amount(maximum), hi > lo else { return 0.5 }
        return min(max((mid - lo) / (hi - lo), 0.05), 0.95)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Valeur estimée").font(.caption).foregroundStyle(Color.encre2)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: [Color.jaune.opacity(0.25), Color.jaune], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.encre)
                        .frame(width: 3, height: 16)
                        .offset(x: geo.size.width * position - 1.5)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 16)
            HStack {
                Text(minimum).foregroundStyle(Color.encre2)
                Spacer()
                Text(median).font(.chiffre(13)).foregroundStyle(Color.encre)
                Spacer()
                Text(maximum).foregroundStyle(Color.encre2)
            }
            .font(.chiffre(11, weight: .medium))
        }
    }

    /// « €1,234.56 », « 1 234,56 € » → 1234.56
    static func amount(_ text: String) -> Double? {
        let kept = text.filter { $0.isNumber || $0 == "." || $0 == "," }
        guard !kept.isEmpty else { return nil }
        var normalized = kept
        if let last = kept.lastIndex(where: { $0 == "." || $0 == "," }),
           kept.distance(from: last, to: kept.endIndex) == 3 {
            let intPart = kept[..<last].filter(\.isNumber)
            let decimals = kept[kept.index(after: last)...]
            normalized = "\(intPart).\(decimals)"
        } else {
            normalized = kept.filter(\.isNumber)
        }
        return Double(normalized)
    }
}

// MARK: - États vides

struct EmptyStateView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                GroovePattern(opacity: 0.12)
                    .frame(width: 140, height: 140)
                    .clipShape(Circle())
                Image(systemName: systemImage)
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(Color.bleu)
            }
            Text(title).font(.serif(.title2)).foregroundStyle(Color.encre)
            Text(message)
                .font(.callout)
                .foregroundStyle(Color.encre2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
