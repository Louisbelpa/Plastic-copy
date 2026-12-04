import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Couleur dominante d'une pochette (moyenne Core Image), ajustée pour rester lisible sous du texte blanc.
enum DominantColor {
    private static let context = CIContext(options: [.workingColorSpace: NSNull()])
    private static var cache: [String: String] = [:]

    static func hex(for urlString: String?) async -> String? {
        guard let urlString, let url = URL(string: urlString) else { return nil }
        if let cached = await MainActor.run(body: { cache[urlString] }) { return cached }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = CIImage(data: data) else { return nil }

        let filter = CIFilter.areaAverage()
        filter.inputImage = image
        filter.extent = image.extent
        guard let output = filter.outputImage else { return nil }

        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(output, toBitmap: &pixel, rowBytes: 4,
                       bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())

        let color = UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
                            blue: CGFloat(pixel[2]) / 255, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let adjusted = UIColor(hue: h, saturation: min(max(s * 1.15, 0.18), 0.85),
                               brightness: min(max(b, 0.30), 0.62), alpha: 1)
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0
        adjusted.getRed(&r, green: &g, blue: &bl, alpha: &a)
        let hex = String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(bl * 255))
        await MainActor.run { cache[urlString] = hex }
        return hex
    }
}
