import UIKit
import Vision

/// Une ligne de texte lue sur la photo.
struct OCRLine: Identifiable, Hashable {
    let id = UUID()
    let text: String
    /// Hauteur relative du texte (0–1) : les gros caractères sont souvent l'artiste ou le titre.
    let height: CGFloat
    /// Cadre du texte, normalisé (0–1), origine en bas à gauche (convention Vision).
    let box: CGRect
    /// Mentions légales, vitesse, « Stereo »… : peu utiles pour la recherche.
    let isNoise: Bool
}

struct OCRAnalysis {
    /// Lignes triées de la plus grande à la plus petite.
    let lines: [OCRLine]
    let catalogNumbers: [String]
    let barcode: String?
    /// Lignes proposées par défaut pour la recherche.
    let suggestedLines: [String]
}

enum TextRecognizerError: LocalizedError {
    case invalidImage
    var errorDescription: String? { "Image illisible." }
}

/// Lecture du texte sur l'appareil avec le framework Vision : gratuit, illimité, hors ligne.
enum TextRecognizer {
    static func recognize(_ image: UIImage) async throws -> [(text: String, height: CGFloat, box: CGRect)] {
        guard let cgImage = image.cgImage else { throw TextRecognizerError.invalidImage }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.recognitionLanguages = ["fr-FR", "en-US", "de-DE", "es-ES", "it-IT"]
                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
                do {
                    try handler.perform([request])
                    let lines = (request.results ?? []).compactMap { observation -> (text: String, height: CGFloat, box: CGRect)? in
                        guard let candidate = observation.topCandidates(1).first, candidate.confidence >= 0.3 else { return nil }
                        return (candidate.string, observation.boundingBox.height, observation.boundingBox)
                    }
                    continuation.resume(returning: lines)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    static func analyze(_ image: UIImage) async throws -> OCRAnalysis {
        OCRParser.analyze(try await recognize(image))
    }
}

/// Extraction des indices utiles (n° de catalogue, code-barres, titre probable) à partir du texte brut.
enum OCRParser {
    // Ex. « PCS 7027 », « SHVL 804 », « ST-2653 », « CBS 82103 ».
    private static let catalogPattern = try! NSRegularExpression(
        pattern: #"(?<![A-Z0-9])([A-Z]{1,6}[ .\-]?\d{2,7}(?:[ \-]\d{1,5})?)(?![A-Z0-9])"#)
    // Pressages français EMI / Pathé : « 2C 064-04173 ».
    private static let emiPattern = try! NSRegularExpression(
        pattern: #"(?<![A-Z0-9])(\d[A-Z] ?\d{3}[ \-]\d{4,6})(?![A-Z0-9])"#)

    private static let blockedPrefixes: Set<String> = [
        "LC", "RPM", "SIDE", "FACE", "NO", "NR", "VOL", "TRACK", "PAGE", "ISBN", "ISRC", "EAN", "UPC",
        "CD", "LP", "EP", "OP", "STEREO", "MONO", "TEL", "FAX", "BIEM", "SACEM", "GEMA", "TOURS", "PRESS"
    ]

    private static let noiseWords = [
        "stereo", "stéréo", "mono", "rpm", "tours", "made in", "printed in", "fabriqué", "imprimé",
        "all rights", "tous droits", "manufactured", "distributed", "distribué", "marketed", "www.",
        "http", ".com", "sacem", "biem", "gema", "jasrac", "stemra", "long play", "high fidelity",
        "℗", "©", "(p)", "(c)", "copyright", "unauthori", "side ", "face ", "33 1/3", "45 t"
    ]

    static func analyze(_ raw: [(text: String, height: CGFloat, box: CGRect)]) -> OCRAnalysis {
        var seen = Set<String>()
        var catalogNumbers: [String] = []
        var barcode: String?
        var lines: [OCRLine] = []

        for item in raw {
            let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = text.lowercased()
            guard !text.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)

            if barcode == nil { barcode = detectBarcode(in: text) }
            let numbers = detectCatalogNumbers(in: text)
            for number in numbers where !catalogNumbers.contains(number) { catalogNumbers.append(number) }

            let onlyCatalog = numbers.contains { $0.caseInsensitiveCompare(text) == .orderedSame }
            lines.append(OCRLine(text: text, height: item.height, box: item.box, isNoise: onlyCatalog || isNoise(text)))
        }

        lines.sort { $0.height > $1.height }
        let suggested = lines
            .filter { !$0.isNoise && $0.text.count <= 40 }
            .prefix(2)
            .map(\.text)

        return OCRAnalysis(lines: lines, catalogNumbers: catalogNumbers, barcode: barcode, suggestedLines: suggested)
    }

    static func detectCatalogNumbers(in text: String) -> [String] {
        let upper = text.uppercased()
        let range = NSRange(upper.startIndex..., in: upper)
        var results: [String] = []

        for match in emiPattern.matches(in: upper, range: range) {
            if let r = Range(match.range(at: 1), in: upper) { results.append(String(upper[r])) }
        }
        for match in catalogPattern.matches(in: upper, range: range) {
            guard let r = Range(match.range(at: 1), in: upper) else { continue }
            let candidate = String(upper[r])
            let prefix = String(candidate.prefix(while: { $0.isLetter }))
            let digits = candidate.filter { $0.isASCII && $0.isNumber }
            if blockedPrefixes.contains(prefix) { continue }
            // « FRANCE 1973 », « RECORDS 2004 » : un mot suivi d'une année n'est pas un n° de catalogue.
            if prefix.count >= 4, digits.count == 4, digits.hasPrefix("19") || digits.hasPrefix("20") { continue }
            if !results.contains(candidate) { results.append(candidate) }
        }
        return results
    }

    static func detectBarcode(in text: String) -> String? {
        let compact = text.replacingOccurrences(of: " ", with: "")
        guard (12...13).contains(compact.count), compact.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return compact
    }

    static func isNoise(_ text: String) -> Bool {
        let lower = text.lowercased()
        if text.count < 2 || !text.contains(where: \.isLetter) { return true }
        return noiseWords.contains { lower.contains($0) }
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
