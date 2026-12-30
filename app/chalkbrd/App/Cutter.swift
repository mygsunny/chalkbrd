import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// Takes a painted picture apart on this Mac: who is in front, with single hairs, and small pieces with closed eyes or an open mouth that lie exactly over the face.
nonisolated enum Cutter {
    struct Piece: Sendable { var png: Data, box: CGRect }
    private static let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let context = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, .cacheIntermediates: false])
    static func image(_ data: Data) -> CGImage? { CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
    static func data(_ image: CGImage, _ type: UTType) -> Data? {
        let out = NSMutableData()
        guard let d = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(d, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        return CGImageDestinationFinalize(d) ? out as Data : nil
    }
    private static func fitted(_ i: CGImage, _ size: CGSize) -> CIImage { CIImage(cgImage: i).transformed(by: CGAffineTransform(scaleX: size.width / CGFloat(i.width), y: size.height / CGFloat(i.height))).cropped(to: CGRect(origin: .zero, size: size)) }
    private static func dots(_ i: CIImage, _ r: CGRect) -> [UInt8] {
        var d = [UInt8](repeating: 0, count: Int(r.width * r.height) * 4)
        context.render(i, toBitmap: &d, rowBytes: Int(r.width) * 4, bounds: r, format: .RGBA8, colorSpace: rgb)
        return d
    }
    /// Who is in front, on nothing. Nil when nobody is, or when the place behind them is another one.
    @concurrent static func front(_ full: CGImage, back: CGImage) async -> Data? {
        let size = CGSize(width: full.width, height: full.height), all = CGRect(origin: .zero, size: size), request = VNGenerateForegroundInstanceMaskRequest(), handler = VNImageRequestHandler(cgImage: full)
        guard (try? handler.perform([request])) != nil, let seen = request.results?.first, let buffer = try? seen.generateScaledMaskForImage(forInstances: seen.allInstances, from: handler) else { return nil }
        let mask = CIImage(cvPixelBuffer: buffer), wide = mask.applyingFilter("CIMorphologyMaximum", parameters: ["inputRadius": 34]).cropped(to: all), tight = mask.applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": 5]).cropped(to: all)
        let f = dots(CIImage(cgImage: full), all), b = dots(fitted(back, size), all), m = dots(mask, all), w = dots(wide, all), t = dots(tight, all), count = full.width * full.height
        var out = [UInt8](repeating: 0, count: count * 4), far = 0.0, free = 0.0, own = 0
        for i in 0..<count {
            let k = i * 4, d = max(abs(Int(f[k]) - Int(b[k])), abs(Int(f[k + 1]) - Int(b[k + 1])), abs(Int(f[k + 2]) - Int(b[k + 2])))
            if w[k] < 5 { far += Double(d); free += 1 }
            var a = Double(m[k]) / 255
            if a > 0.5 { own += 1 }
            // Near the edge: what is unlike the place behind belongs to them, and single dark hairs do so also outside.
            if t[k] > 200 { a = 1 } else if w[k] > 20, a < 0.98 {
                let dark = Int(f[k]) + Int(f[k + 1]) + Int(f[k + 2]) < Int(b[k]) + Int(b[k + 1]) + Int(b[k + 2]) - 60
                a = max(a * (d > 14 ? 1 : 0.25), dark ? min(1, Double(d - 40) / 90) : 0)
            }
            a = min(1, max(0, a))
            // The colour of a hair without the sky behind it.
            for c in 0..<3 { let v = a > 0.05 && a < 0.99 ? (Double(f[k + c]) - (1 - a) * Double(b[k + c])) / a : Double(f[k + c]); out[k + c] = UInt8(min(255, max(0, min(255, v) * a))) }
            out[k + 3] = UInt8(a * 255)
        }
        guard own > count / 200, free == 0 || far / free < 46 else { return nil }
        guard let p = CGDataProvider(data: Data(out) as CFData), let cut = CGImage(width: full.width, height: full.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: full.width * 4, space: rgb, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return data(cut, .png)
    }
    enum Part { case eyes, mouth }

    // MARK: Closed eyes and an open mouth, for each face by itself

    /// A head as small numbers, for comparing: three colours for each dot.
    struct Dots { var w: Int, h: Int, v: [UInt8]; func at(_ x: Int, _ y: Int, _ c: Int) -> Int { Int(v[(y * w + x) * 4 + c]) } }
    private static func dots(_ i: CIImage, _ r: CGRect, wide: Int) -> Dots {
        let k = CGFloat(wide) / r.width, h = max(1, Int(r.height * k)), small = i.clampedToExtent().transformed(by: CGAffineTransform(translationX: -r.minX, y: -r.minY).concatenating(CGAffineTransform(scaleX: k, y: k)))
        return Dots(w: wide, h: h, v: dots(small, CGRect(x: 0, y: 0, width: wide, height: h)))
    }
    /// How `b` has to be moved and made larger to lie on `a`, in dots, and how unlike they are then. What is in `spared` has changed on purpose and does not count.
    static func laid(_ a: Dots, _ b: Dots, spared: [CGRect]) -> (dx: Double, dy: Double, k: Double, gap: Double) {
        let cx = Double(a.w) / 2, cy = Double(a.h) / 2
        var spots: [(Int, Int)] = []
        for y in stride(from: 3, to: a.h - 3, by: 3) { for x in stride(from: 3, to: a.w - 3, by: 3) where !spared.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) { spots.append((x, y)) } }
        guard !spots.isEmpty else { return (0, 0, 1, 255) }
        func gap(_ dx: Double, _ dy: Double, _ k: Double) -> Double {
            var sum = 0, n = 0
            for (x, y) in spots {
                let u = Int(((Double(x) - cx - dx) / k + cx).rounded()), v = Int(((Double(y) - cy - dy) / k + cy).rounded())
                guard u >= 0, v >= 0, u < b.w, v < b.h else { continue }
                sum += abs(a.at(x, y, 0) - b.at(u, v, 0)) + abs(a.at(x, y, 1) - b.at(u, v, 1)) + abs(a.at(x, y, 2) - b.at(u, v, 2)); n += 3
            }
            return n * 2 < spots.count * 3 ? 255 : Double(sum) / Double(n)
        }
        var best = (dx: 0.0, dy: 0.0, k: 1.0, gap: gap(0, 0, 1))
        let far = Double(a.w) * 0.09
        for (reach, step, sizes) in [(far, 3.0, [0.96, 0.98, 1, 1.02, 1.04]), (3, 1, [-0.01, 0, 0.01]), (1, 0.5, [-0.005, 0, 0.005])] as [(Double, Double, [Double])] {
            let from = best
            for s in sizes { let k = s > 0.5 ? s : from.k + s
                for dy in stride(from: from.dy - reach, through: from.dy + reach, by: step) { for dx in stride(from: from.dx - reach, through: from.dx + reach, by: step) { let g = gap(dx, dy, k); if g < best.gap { best = (dx, dy, k, g) } } }
            }
        }
        return best
    }
    /// Where the change really is around a place that was only pointed at. Nil when nothing has changed there.
    static func change(_ a: Dots, _ b: Dots, _ way: (dx: Double, dy: Double, k: Double, gap: Double), near r: CGRect) -> CGRect? {
        let cx = Double(a.w) / 2, cy = Double(a.h) / 2, room = r.insetBy(dx: -r.width * 0.45 - 2, dy: -r.height * 0.7 - 2).intersection(CGRect(x: 0, y: 0, width: a.w - 1, height: a.h - 1))
        guard !room.isNull else { return nil }
        var xs: [Int] = [], ys: [Int] = []
        for y in Int(room.minY)...Int(room.maxY) { for x in Int(room.minX)...Int(room.maxX) {
            let u = Int(((Double(x) - cx - way.dx) / way.k + cx).rounded()), v = Int(((Double(y) - cy - way.dy) / way.k + cy).rounded())
            guard u >= 0, v >= 0, u < b.w, v < b.h else { continue }
            if (0..<3).map({ abs(a.at(x, y, $0) - b.at(u, v, $0)) }).max()! > 38 { xs.append(x); ys.append(y) }
        } }
        guard Double(xs.count) > max(4, r.width * r.height * 0.1) else { return nil }
        // Without single dots at the edge.
        xs.sort(); ys.sort()
        let cut = xs.count / 25
        return CGRect(x: xs[cut], y: ys[cut], width: max(1, xs[xs.count - 1 - cut] - xs[cut]), height: max(1, ys[ys.count - 1 - cut] - ys[cut]))
    }
    /// A piece of `other` laid over the same part of this face in `full`, with soft edges. `box` in shares of the picture, from its top left corner. Nil when that head is another one there,
    /// or when nothing has changed: then it is left as it is.
    @concurrent static func patch(_ part: Part, _ who: Being, _ full: CGImage, _ other: CGImage) async -> Piece? {
        let size = CGSize(width: full.width, height: full.height), all = CGRect(origin: .zero, size: size), wanted = part == .eyes ? who.eyes : who.mouth.map { [$0] } ?? []
        guard !wanted.isEmpty else { return nil }
        // From here on from the lower left corner, in dots of the picture.
        func up(_ r: CGRect) -> CGRect { CGRect(x: r.minX * size.width, y: (1 - r.maxY) * size.height, width: r.width * size.width, height: r.height * size.height) }
        let head = up(who.head), room = head.insetBy(dx: -head.width * 0.12, dy: -head.height * 0.12).intersection(all), a = CIImage(cgImage: full), b = fitted(other, size), wide = Int(min(260, max(90, room.width))), k = CGFloat(wide) / room.width
        let x = dots(a, room, wide: wide), y = dots(b, room, wide: wide)
        /// In the small numbers, whose first row is the top one.
        func small(_ r: CGRect) -> CGRect { CGRect(x: (r.minX - room.minX) * k, y: CGFloat(x.h) - (r.maxY - room.minY) * k, width: r.width * k, height: r.height * k) }
        let spared = (who.eyes + (who.mouth.map { [$0] } ?? [])).map { small(up($0)) }.map { $0.insetBy(dx: -$0.width * 0.4 - 1, dy: -$0.height * 0.6 - 1) }, way = laid(x, y, spared: spared)
        guard way.gap < 30 else { return nil }
        var spots: [CGRect] = [], isChanged = false
        for w in wanted.map({ small(up($0)) }) {
            // Where it was pointed at, and where it has really changed.
            if let c = change(x, y, way, near: w) { isChanged = true; spots.append(c.union(w.insetBy(dx: w.width * 0.15, dy: w.height * 0.15))) } else { spots.append(w) }
        }
        guard isChanged else { return nil }
        let turn = CGAffineTransform(translationX: -room.midX, y: -room.midY).concatenating(CGAffineTransform(scaleX: way.k, y: way.k)).concatenating(CGAffineTransform(translationX: room.midX + way.dx / k, y: room.midY - way.dy / k)), laid = b.transformed(by: turn)
        var mask = CIImage(color: .black).cropped(to: all), box = CGRect.null
        for s in spots {
            let r = CGRect(x: room.minX + s.minX / k, y: room.minY + (CGFloat(x.h) - s.maxY) / k, width: s.width / k, height: s.height / k), rx = r.width * 0.5 * 1.42 + 2, ry = max(r.height * 0.5 * 1.5 + 2, rx * 0.34), g = CIFilter.radialGradient()
            (g.center, g.radius0, g.radius1, g.color0, g.color1) = (.zero, Float(rx * 0.7), Float(rx), .white, .black)
            guard let spot = g.outputImage?.transformed(by: CGAffineTransform(scaleX: 1, y: ry / rx).concatenating(CGAffineTransform(translationX: r.midX, y: r.midY))).cropped(to: all) else { return nil }
            mask = spot.applyingFilter("CIMaximumCompositing", parameters: ["inputBackgroundImage": mask])
            box = box.union(CGRect(x: r.midX - rx, y: r.midY - ry, width: rx * 2, height: ry * 2))
        }
        // The mouth of an animal lies close below its eyes: a piece for the one never brings the other along.
        for o in part == .eyes ? who.mouth.map { [$0] } ?? [] : who.eyes {
            let r = up(o), rx = r.width * 0.5 * 1.5 + 3, ry = r.height * 0.5 * 1.7 + 3, g = CIFilter.radialGradient()
            (g.center, g.radius0, g.radius1, g.color0, g.color1) = (.zero, Float(rx * 0.75), Float(rx), .black, .white)
            guard let spared = g.outputImage?.transformed(by: CGAffineTransform(scaleX: 1, y: ry / rx).concatenating(CGAffineTransform(translationX: r.midX, y: r.midY))).cropped(to: all) else { continue }
            mask = spared.applyingFilter("CIMultiplyCompositing", parameters: ["inputBackgroundImage": mask])
        }
        box = box.insetBy(dx: -2, dy: -2).intersection(all).integral
        let piece = laid.applyingFilter("CIBlendWithMask", parameters: ["inputBackgroundImage": CIImage(color: .clear).cropped(to: all), "inputMaskImage": mask]).cropped(to: box)
        guard box.width > 3, box.height > 3, let cut = context.createCGImage(piece, from: box, format: .RGBA8, colorSpace: rgb), let png = data(cut, .png) else { return nil }
        return Piece(png: png, box: CGRect(x: box.minX / size.width, y: 1 - box.maxY / size.height, width: box.width / size.width, height: box.height / size.height))
    }
}
