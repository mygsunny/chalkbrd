import AppKit
import ImageIO
import UniformTypeIdentifiers
import Vision

/// Photos that are put on a page.
enum Picture {
    static func image(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let size = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any], w = (size?[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 3000, h = (size?[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 3000
        let longest = max(1, min(16000, max(w, h) * min(1, (9e6 / max(1, w * h)).squareRoot())))
        // Turned the way it was taken; where it was taken and with what does not go along, as it is written anew.
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: Int(longest)]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
    /// Small enough to send quickly, large enough to read.
    @concurrent static func jpeg(_ image: CGImage, area: Double = 1.6e6) async -> Data? {
        let k = min(1, (area / Double(image.width * image.height)).squareRoot(), 6000 / Double(max(image.width, image.height))), w = max(1, Int(Double(image.width) * k)), h = max(1, Int(Double(image.height) * k))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(CGColor(gray: 1, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        c.interpolationQuality = .high
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.8]) }
    }
    /// macOS prepares its text reader the first time it is ever used, which takes more than 20 seconds.
    static func warmUp() {
        Task(priority: .utility) {
            let c = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            if let image = c?.makeImage() { _ = await words(in: image) }
        }
    }
    /// The words on it, read on this Mac.
    @concurrent static func words(in image: CGImage) async -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US", "zh-Hans"]
        request.automaticallyDetectsLanguage = true
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return "" }
        return (request.results ?? []).compactMap { $0.topCandidates(1).first }.filter { $0.confidence > 0.3 }.map(\.string).joined(separator: " / ")
    }
    static let kinds: [UTType] = [.image]
}
