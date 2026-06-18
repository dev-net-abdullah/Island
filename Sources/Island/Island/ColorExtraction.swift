import AppKit
import SwiftUI

enum ColorExtraction {
    static func accentColor(from image: NSImage?) -> Color {
        guard let image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return Color(red: 0.4, green: 0.6, blue: 1.0)
        }

        let width = 16
        let height = 16
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return Color(red: 0.4, green: 0.6, blue: 1.0)
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var totalR: Double = 0
        var totalG: Double = 0
        var totalB: Double = 0
        var count: Double = 0

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255.0
            let g = Double(pixels[i + 1]) / 255.0
            let b = Double(pixels[i + 2]) / 255.0
            let brightness = (r + g + b) / 3.0
            guard brightness > 0.15, brightness < 0.92 else { continue }
            totalR += r
            totalG += g
            totalB += b
            count += 1
        }

        guard count > 0 else {
            return Color(red: 0.4, green: 0.6, blue: 1.0)
        }

        return Color(
            red: min(1, totalR / count * 1.2),
            green: min(1, totalG / count * 1.2),
            blue: min(1, totalB / count * 1.2)
        )
    }
}
