import SwiftUI
import UIKit

// MARK: - Palette « Encre & Sillon » (Assets.xcassets, variantes claire / sombre)

extension Color {
    static let papier = Color("Papier")
    static let carte = Color("Carte")
    static let creux = Color("Creux")
    static let filet = Color("Filet")
    static let encre = Color("Encre")
    static let encre2 = Color("Encre2")
    static let encre3 = Color("Encre3")
    static let bleu = Color("BleuPressage")
    static let bleuTeinte = Color("BleuTeinte")
    static let jaune = Color("JauneEtiquette")
    static let jauneTexte = Color("JauneTexte")
    static let jauneTeinte = Color("JauneTeinte")
    static let possede = Color("Possede")
    static let cire = Color("Cire")

    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&value)
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

// MARK: - Typographie

extension Font {
    /// New York : titres.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, design: .serif, weight: weight)
    }
    static func serif(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
    /// SF Pro Rounded à chasse fixe : prix, compteurs, statistiques.
    static func chiffre(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }
    /// SF Mono : uniquement les codes (n° de catalogue, matrice, code-barres).
    static let code = Font.system(.footnote, design: .monospaced, weight: .medium)
}

enum Theme {
    /// Barres de navigation : grands titres en serif, fond papier.
    static func applyAppearance() {
        let ink = UIColor(named: "Encre") ?? .label
        let paper = UIColor(named: "Papier") ?? .systemBackground

        func serif(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
            return UIFont(descriptor: descriptor, size: size)
        }

        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()
        scrollEdge.largeTitleTextAttributes = [.font: serif(34, .bold), .foregroundColor: ink]
        scrollEdge.titleTextAttributes = [.font: serif(17, .semibold), .foregroundColor: ink]

        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()
        standard.backgroundColor = paper.withAlphaComponent(0.92)
        standard.shadowColor = UIColor(named: "Filet")
        standard.largeTitleTextAttributes = scrollEdge.largeTitleTextAttributes
        standard.titleTextAttributes = scrollEdge.titleTextAttributes

        UINavigationBar.appearance().standardAppearance = standard
        UINavigationBar.appearance().compactAppearance = standard
        UINavigationBar.appearance().scrollEdgeAppearance = scrollEdge
    }
}
