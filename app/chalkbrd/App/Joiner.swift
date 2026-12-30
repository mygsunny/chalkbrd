import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreText
import Foundation

/// Cuts the figures of a character sheet out of its green, and puts scenes together from them and a place. All on this Mac, in a moment.
nonisolated extension Cutter {
    /// One figure of a sheet. `box` in shares of the sheet, from its top left corner.
    struct Cut: @unchecked Sendable { var image: CGImage, box: CGRect }

    /// The figures from left to right. Nil when there are fewer than `count`, as when two touch each other.
    @concurrent static func figures(_ sheet: CGImage, count: Int) async -> [Cut]? {
        let w = sheet.width, h = sheet.height, d = bytes(sheet)
        guard count > 0, w > 40, h > 40 else { return nil }
        // The green as it really is: the middle of what lies at the upper edge and at both sides.
        var edge: [[Int]] = [[], [], []]
        for x in stride(from: 0, to: w, by: 5) { for c in 0..<3 { edge[c].append(Int(d[(4 * w + x) * 4 + c])) } }
        for y in stride(from: 0, to: h * 3 / 4, by: 5) { for x in [3, w - 4] { for c in 0..<3 { edge[c].append(Int(d[(y * w + x) * 4 + c])) } } }
        let g = edge.map { $0.sorted()[$0.count / 2] }
        guard g[1] > g[0] + 50, g[1] > g[2] + 50 else { return nil }
        let full = max(0.2, Double(g[1] - max(g[0], g[2])) / Double(g[1]))
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0..<w * h {
            let k = i * 4, r = Int(d[k]), v = Int(d[k + 1]), b = Int(d[k + 2])
            // How green it is for how light it is, against the background: a shadow on the green is as green, a grass-green shirt is far from it in another way.
            let far = max(abs(r - g[0]), abs(v - g[1]), abs(b - g[2])), green = Double(v - max(r, b)) / Double(max(24, v)) / full
            let a = min(1, max(0, Double(far - 26) / 74), max(1 - min(1, max(0, (green - 0.4) / 0.45)), min(1, max(0, Double(far - 105) / 40))))
            guard a > 0 else { continue }
            var own = [r, v, b].enumerated().map { c, x in min(255, max(0, (Double(x) - (1 - a) * Double(g[c])) / a)) }
            // The green that shines onto an edge.
            if a < 1 { own[1] = min(own[1], (own[0] + own[2]) / 2 + 4) }
            for c in 0..<3 { out[k + c] = UInt8(own[c] * a) }
            out[k + 3] = UInt8(a * 255)
        }
        // It shines a little farther in, too, and through fine hair: there nothing is greener than its other colours are together. Eyes and clothes lie farther in.
        var near = [UInt8](repeating: 0, count: w * h)
        let reach = 5
        for y in 0..<h { var last = -99; for x in 0..<w { if out[(y * w + x) * 4 + 3] < 200 { last = x }; if x - last <= reach { near[y * w + x] = 1 } }
            last = w + 99; for x in stride(from: w - 1, through: 0, by: -1) { if out[(y * w + x) * 4 + 3] < 200 { last = x }; if last - x <= reach { near[y * w + x] = 1 } } }
        for x in 0..<w { var last = -99; for y in 0..<h { if out[(y * w + x) * 4 + 3] < 200 { last = y }; if y - last <= reach { near[y * w + x] = 1 } }
            last = h + 99; for y in stride(from: h - 1, through: 0, by: -1) { if out[(y * w + x) * 4 + 3] < 200 { last = y }; if last - y <= reach { near[y * w + x] = 1 } } }
        for i in 0..<w * h where near[i] == 1 { let k = i * 4, most = (Int(out[k]) + Int(out[k + 2])) / 2 + 4; if Int(out[k + 1]) > most { out[k + 1] = UInt8(min(255, most)) } }
        // What hangs together, in cells of four dots, so that loose hairs belong to their head.
        let n = 4, cw = w / n, ch = h / n
        var cell = [Int](repeating: 0, count: cw * ch), parts: [(box: CGRect, area: Int)] = []
        for y in 0..<ch { for x in 0..<cw { var most = 0; for v in 0..<n { for u in 0..<n { most = max(most, Int(out[((y * n + v) * w + x * n + u) * 4 + 3])) } }; cell[y * cw + x] = most > 90 ? -1 : 0 } }
        for start in cell.indices where cell[start] == -1 {
            let id = parts.count + 1
            var stack = [start], x0 = cw, x1 = 0, y0 = ch, y1 = 0, area = 0
            cell[start] = id
            while let c = stack.popLast() {
                let x = c % cw, y = c / cw
                (x0, x1, y0, y1, area) = (min(x0, x), max(x1, x), min(y0, y), max(y1, y), area + 1)
                for v in max(0, y - 1)...min(ch - 1, y + 1) { for u in max(0, x - 1)...min(cw - 1, x + 1) where cell[v * cw + u] == -1 { cell[v * cw + u] = id; stack.append(v * cw + u) } }
            }
            parts.append((CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1), area))
        }
        // Small loose pieces go to the figure they are nearest to, or are nothing.
        func gap(_ a: CGRect, _ b: CGRect) -> CGFloat { max(0, max(a.minX - b.maxX, b.minX - a.maxX)) + max(0, max(a.minY - b.maxY, b.minY - a.maxY)) }
        let order = parts.indices.sorted { parts[$0].area > parts[$1].area }, main = Array(order.prefix(count)).filter { parts[$0].area > cw * ch / 400 }
        guard main.count == count else { return nil }
        var owner = [Int](repeating: -1, count: parts.count + 1), boxes = main.map { parts[$0].box }
        for (i, m) in main.enumerated() { owner[m + 1] = i }
        for p in order.dropFirst(count) { if let near = main.indices.min(by: { gap(boxes[$0], parts[p].box) < gap(boxes[$1], parts[p].box) }), gap(parts[main[near]].box, parts[p].box) < 14 { owner[p + 1] = near; boxes[near] = boxes[near].union(parts[p].box) } }
        let cuts = boxes.enumerated().compactMap { i, b -> Cut? in
            let r = CGRect(x: b.minX * 4, y: b.minY * 4, width: b.width * 4, height: b.height * 4).insetBy(dx: -4, dy: -4).intersection(CGRect(x: 0, y: 0, width: w, height: h)), rw = Int(r.width), rh = Int(r.height)
            var own = [UInt8](repeating: 0, count: rw * rh * 4)
            for y in 0..<rh { for x in 0..<rw {
                let u = x + Int(r.minX), v = y + Int(r.minY), c = cell[min(ch - 1, v / n) * cw + min(cw - 1, u / n)]
                // The pale edge around a figure lies in cells of nobody.
                guard c == 0 || owner[c] == i else { continue }
                for k in 0..<4 { own[(y * rw + x) * 4 + k] = out[(v * w + u) * 4 + k] }
            } }
            return picture(own, rw, rh).map { Cut(image: $0, box: CGRect(x: r.minX / CGFloat(w), y: r.minY / CGFloat(h), width: r.width / CGFloat(w), height: r.height / CGFloat(h))) }
        }
        return cuts.count == count ? cuts.sorted { $0.box.midX < $1.box.midX } : nil
    }
    /// Kept figures side by side on green once more, as on their first sheet.
    static func onGreen(_ all: [CGImage]) -> (CGImage, [Cut])? {
        let gap = 60, w = all.reduce(gap) { $0 + $1.width + gap }, tall = (all.map(\.height).max() ?? 0) + gap, h = max(tall, w * 5 / 8), wide = max(w, h * 8 / 5)
        guard !all.isEmpty, let c = CGContext(data: nil, width: wide, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(CGColor(srgbRed: 0, green: 200 / 255, blue: 80 / 255, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: wide, height: h))
        var x = gap + (wide - w) / 2, cuts: [Cut] = []
        for i in all {
            c.draw(i, in: CGRect(x: x, y: gap / 2, width: i.width, height: i.height))
            cuts.append(Cut(image: i, box: CGRect(x: Double(x) / Double(wide), y: Double(h - gap / 2 - i.height) / Double(h), width: Double(i.width) / Double(wide), height: Double(i.height) / Double(h))))
            x += i.width + gap
        }
        return c.makeImage().map { ($0, cuts) }
    }
    private static var space: CGColorSpace { CGColorSpace(name: CGColorSpace.sRGB)! }
    private static func bytes(_ i: CGImage) -> [UInt8] {
        var d = [UInt8](repeating: 0, count: i.width * i.height * 4)
        CGContext(data: &d, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        return d
    }
    private static func picture(_ d: [UInt8], _ w: Int, _ h: Int) -> CGImage? {
        CGDataProvider(data: Data(d) as CFData).flatMap { CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }

    /// The light that was said, as far as the picture bears it out: under a blue sky nobody stands in the red of the evening, and in a bright place it is not night.
    static func light(_ said: Stock.Light, in place: CGImage) -> Stock.Light {
        guard said == .evening || said == .night else { return said }
        let w = 60, h = 38
        var d = [UInt8](repeating: 0, count: w * h * 4)
        CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(place, in: CGRect(x: 0, y: 0, width: w, height: h))
        func mean(_ rows: Range<Int>) -> (r: Double, b: Double, light: Double) {
            var r = 0.0, g = 0.0, b = 0.0
            for i in rows.lowerBound * w..<rows.upperBound * w { r += Double(d[i * 4]); g += Double(d[i * 4 + 1]); b += Double(d[i * 4 + 2]) }
            let n = Double(rows.count * w); return (r / n, b / n, (0.3 * r + 0.59 * g + 0.11 * b) / n)
        }
        let all = mean(0..<h), top = mean(0..<h / 3)
        if said == .night { return all.light > 125 ? .plain : .night }
        return all.light > 95 && top.b > top.r + 25 ? .plain : .evening
    }
    /// Mirrored, and in the light of the place.
    static func dressed(_ i: CGImage, isTurned: Bool, _ light: Stock.Light) -> CGImage {
        guard isTurned || light != .plain else { return i }
        let w = i.width, h = i.height, d = bytes(i), t = light.tint, by = [t.r, t.g, t.b]
        var out = [UInt8](repeating: 0, count: d.count)
        // As the colours are kept multiplied by how solid they are, an edge takes the light as evenly as the middle.
        for y in 0..<h { for x in 0..<w { let from = (y * w + (isTurned ? w - 1 - x : x)) * 4, to = (y * w + x) * 4; for c in 0..<3 { out[to + c] = UInt8(Double(d[from + c]) * by[c]) }; out[to + 3] = d[from + 3] } }
        return picture(out, w, h) ?? i
    }
    /// A piece with closed eyes or an open mouth reaches over the edge of the head, where on the sheet the green is: only what lies on the figure stays. `box` in shares of the figure.
    static func trimmed(_ png: Data, box: CGRect, on figure: CGImage) -> Data? {
        guard let piece = image(png) else { return nil }
        let w = piece.width, h = piece.height, d = bytes(piece), f = bytes(figure), fw = figure.width, fh = figure.height
        var out = d, seen = 0, green = 0
        for y in 0..<h { for x in 0..<w {
            let u = Int((box.minX + (Double(x) + 0.5) / Double(w) * box.width) * Double(fw)), v = Int((box.minY + (Double(y) + 0.5) / Double(h) * box.height) * Double(fh)), k = (y * w + x) * 4
            var a = 255
            // A little inside of the edge already, as that is where the green shines onto it.
            for (p, q) in [(0, 0), (2, 0), (-2, 0), (0, 2), (0, -2)] { a = min(a, u + p >= 0 && v + q >= 0 && u + p < fw && v + q < fh ? Int(f[((v + q) * fw + u + p) * 4 + 3]) : 0) }
            for c in 0..<4 { out[k + c] = UInt8(Int(d[k + c]) * a / 255) }
            if out[k + 3] > 120 { seen += 1; if Int(d[k + 1]) > Int(d[k]) + 60, Int(d[k + 1]) > Int(d[k + 2]) + 60 { green += 1 } }
        } }
        // Where a tongue hung out there is now the green behind it: such a mouth stays as it is.
        guard seen > 0, green * 50 < seen else { return nil }
        return picture(out, w, h).flatMap { data($0, .png) }
    }
    /// A thing of a place, cut out of the place itself: the other picture shows only that thing on green, and says no more than which dots belong to it.
    @concurrent static func thing(_ only: CGImage, of place: CGImage) async -> (png: Data, box: CGRect)? {
        let w = place.width, h = place.height
        func scaled(_ i: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
            var d = [UInt8](repeating: 0, count: w * h * 4)
            let c = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue); c?.interpolationQuality = .high
            c?.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            return d
        }
        func isGreen(_ d: [UInt8], _ k: Int) -> Bool { Int(d[k + 1]) > Int(d[k]) + 60 && Int(d[k + 1]) > Int(d[k + 2]) + 60 }
        /// How the thing has to be moved to lie on itself in the place, in shares of the width: first roughly, then to the dot.
        var way = (dx: 0.0, dy: 0.0, k: 1.0), last = 255.0
        for (wide, reach, sizes) in [(240, 7, [0.97, 0.985, 1, 1.015, 1.03]), (960, 4, [-0.005, 0, 0.005])] as [(Int, Int, [Double])] {
            let tall = wide * h / w, a = scaled(place, wide, tall), b = scaled(only, wide, tall), cx = Double(wide) / 2, cy = Double(tall) / 2
            var spots: [(Int, Int)] = []
            let step = wide > 300 ? 5 : 2
            for y in stride(from: step, to: tall - step, by: step) { for x in stride(from: step, to: wide - step, by: step) where ![0, -step * 4, step * 4, -step * 4 * wide, step * 4 * wide].contains(where: { isGreen(b, (y * wide + x) * 4 + $0) }) { spots.append((x, y)) } }
            guard spots.count > 25 else { return nil }
            let from = way
            last = 255
            for s in sizes { let k = s > 0.5 ? s : from.k + s
                for v in -reach...reach { for u in -reach...reach {
                    let dx = from.dx * Double(wide) + Double(u), dy = from.dy * Double(wide) + Double(v)
                    var sum = 0, n = 0
                    for (x, y) in spots {
                        let p = Int((Double(x) - cx) * k + cx + dx), q = Int((Double(y) - cy) * k + cy + dy)
                        guard p >= 0, q >= 0, p < wide, q < tall else { continue }
                        let i = (y * wide + x) * 4, j = (q * wide + p) * 4
                        sum += abs(Int(b[i]) - Int(a[j])) + abs(Int(b[i + 1]) - Int(a[j + 1])) + abs(Int(b[i + 2]) - Int(a[j + 2])); n += 3
                    }
                    let gap = n * 2 < spots.count * 3 ? 255 : Double(sum) / Double(n)
                    if gap < last { last = gap; way = (dx / Double(wide), dy / Double(wide), k) }
                } }
            }
        }
        guard last < 34 else { return nil }
        let b = scaled(only, w, h), p = bytes(place), cx = Double(w) / 2, cy = Double(h) / 2
        var greens: [[Int]] = [[], [], []]
        for i in stride(from: 0, to: w * h, by: 97) where isGreen(b, i * 4) { for c in 0..<3 { greens[c].append(Int(b[i * 4 + c])) } }
        guard greens[0].count > 40 else { return nil }
        let g = greens.map { $0.sorted()[$0.count / 2] }
        // A turquoise counter is not far from this green, and legs shone through it. Only next to the pure green can a dot be half of it: that is the edge.
        var pure = [Bool](repeating: false, count: w * h)
        for i in 0..<w * h { let k = i * 4; pure[i] = max(abs(Int(b[k]) - g[0]), abs(Int(b[k + 1]) - g[1]), abs(Int(b[k + 2]) - g[2])) < 26 }
        // A shadow on the green has less light, but the same tone.
        func isShaded(_ k: Int) -> Bool { Int(b[k + 2]) * 100 < Int(b[k + 1]) * 54 && Int(b[k]) * 100 < Int(b[k + 1]) * 40 }
        func isEdge(_ u: Int, _ v: Int) -> Bool { for q in max(0, v - 2)...min(h - 1, v + 2) { for p in max(0, u - 2)...min(w - 1, u + 2) where pure[q * w + p] { return true } }; return false }
        var solid = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w {
            let u = Int(((Double(x) - cx - way.dx * Double(w)) / way.k + cx).rounded()), v = Int(((Double(y) - cy - way.dy * Double(w)) / way.k + cy).rounded())
            guard u >= 0, v >= 0, u < w, v < h else { continue }
            let k = (v * w + u) * 4, far = max(abs(Int(b[k]) - g[0]), abs(Int(b[k + 1]) - g[1]), abs(Int(b[k + 2]) - g[2]))
            let soft = min(255, max(0, (far - 30) * 4))
            solid[y * w + x] = UInt8(soft < 255 && !isShaded(k) && !isEdge(u, v) ? 255 : soft)
        } }
        var out = [UInt8](repeating: 0, count: w * h * 4), x0 = w, x1 = 0, y0 = h, y1 = 0, count = 0
        for y in 1..<h - 1 { for x in 1..<w - 1 {
            // One dot in from the edge, where the place behind it still shines through.
            let i = y * w + x, a = Int(min(solid[i], solid[i - 1], solid[i + 1], solid[i - w], solid[i + w]))
            guard a > 0 else { continue }
            for c in 0..<3 { out[i * 4 + c] = UInt8(Int(p[i * 4 + c]) * a / 255) }
            out[i * 4 + 3] = UInt8(a)
            if a > 200 { count += 1; (x0, x1, y0, y1) = (min(x0, x), max(x1, x), min(y0, y), max(y1, y)) }
        } }
        // Through the legs of a table the floor is seen, and the feet of who sits there. Between the posts of a counter there is a wall: it is part of it, though it was left out.
        let tall = y1 - y0, low = (y1 - tall / 4, y1 - tall / 25), under = (y1 + h / 100, min(h - 1, y1 + h / 20))
        if tall > h / 25, under.1 > under.0 {
            var gap = [0, 0, 0, 0], floor = [0, 0, 0, 0], tops = [Int](repeating: h, count: w)
            for x in x0...max(x0, x1) {
                if let t = (y0...y1).first(where: { out[($0 * w + x) * 4 + 3] > 200 }) { tops[x] = t }
                guard tops[x] < low.0 else { continue }
                for y in low.0..<low.1 where out[(y * w + x) * 4 + 3] < 20 { for c in 0..<3 { gap[c] += Int(p[(y * w + x) * 4 + c]) }; gap[3] += 1 }
                for y in under.0..<under.1 { for c in 0..<3 { floor[c] += Int(p[(y * w + x) * 4 + c]) }; floor[3] += 1 }
            }
            if gap[3] > (x1 - x0) * tall / 40, floor[3] > 0, (0..<3).map({ abs(gap[$0] / gap[3] - floor[$0] / floor[3]) }).max()! > 34 {
                for x in x0...x1 where tops[x] < low.0 { for y in tops[x]...y1 { let i = (y * w + x) * 4; for c in 0..<3 { out[i + c] = p[i + c] }; out[i + 3] = 255 } }
            }
        }
        guard count > w * h / 200, count < w * h * 7 / 10, let png = picture(out, w, h).flatMap({ data($0, .png) }) else { return nil }
        return (png, CGRect(x: Double(x0) / Double(w), y: Double(y0) / Double(h), width: Double(x1 - x0 + 1) / Double(w), height: Double(y1 - y0 + 1) / Double(h)))
    }
    /// `cover` is the thing that some stand behind, without those who are before it.
    struct Joined: Sendable { var full: Data, back: Data, front: Data, cover: Data?, size: CGSize }
    struct Standing: @unchecked Sendable { var image: CGImage, seat: Stock.Seat, isHalf: Bool }
    static let wide = 1920
    /// The place, everybody before it, and their shadows on the floor. `view`: the part of the place that is seen, in shares of it. `thing`: as large as the place, on nothing.
    @concurrent static func join(_ place: CGImage, view: CGRect, _ all: [Standing], thing: CGImage? = nil) async -> Joined? {
        let w = wide, h = Int((Double(w) * view.height * Double(place.height) / (view.width * Double(place.width))).rounded()), size = CGSize(width: w, height: h), room = CGRect(origin: .zero, size: size), draws = CIContext(options: [.workingColorSpace: space])
        func paper(_ clear: Bool) -> CGContext? { let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: (clear ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue); c?.interpolationQuality = .high; return c }
        guard h > 100, let ground = paper(false), let people = paper(true), let whole = paper(false) else { return nil }
        let k = CGFloat(w) / (view.width * CGFloat(place.width)), all = all.sorted { ($0.seat.isBehind == true ? 0 : 1) < ($1.seat.isBehind == true ? 0 : 1) }
        let lies = CGRect(x: -view.minX * CGFloat(place.width) * k, y: CGFloat(h) - (1 - view.minY) * CGFloat(place.height) * k, width: CGFloat(place.width) * k, height: CGFloat(place.height) * k)
        ground.draw(place, in: lies)
        guard var back = ground.makeImage() else { return nil }
        // Behind somebody seen near a place is out of focus.
        if all.contains(where: \.isHalf), let soft = draws.createCGImage(CIImage(cgImage: back).clampedToExtent().applyingGaussianBlur(sigma: 3.2).cropped(to: room), from: room) { back = soft }
        func spot(_ s: Standing) -> CGRect { let b = s.seat.box; return CGRect(x: b.minX * size.width, y: size.height - b.maxY * size.height, width: b.width * size.width, height: b.height * size.height) }
        /// First all shadows, then all figures.
        func draw(_ some: [Standing], _ to: CGContext) {
            for s in some where !s.isHalf && s.seat.isAloft != true {
                let r = spot(s), i = CIImage(cgImage: s.image), scale = r.width / CGFloat(s.image.width), dark = i.applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0.05), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0.07), "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0.2), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)])
                let strength: CGFloat = s.seat.light == .plain ? 0.42 : s.seat.light == .evening ? 0.36 : 0.26
                // It lies on the floor, away from the light at the upper left, and close to the feet it is darker.
                for (tall, lean, soft, part) in [(0.16, 0.5, 0.012, strength), (0.045, 0.0, 0.006, strength * 0.9)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    let low = dark.transformed(by: CGAffineTransform(a: scale, b: 0, c: lean * scale, d: tall * scale, tx: r.minX, ty: r.minY + r.height * 0.012 - (tall < 0.1 ? r.height * tall * 0.4 : 0))).applyingGaussianBlur(sigma: max(1.5, r.height * soft)).cropped(to: room)
                    if let c = draws.createCGImage(low, from: room) { to.saveGState(); to.setAlpha(part); to.draw(c, in: room); to.restoreGState() }
                }
            }
            for s in some { to.draw(s.image, in: spot(s)) }
        }
        let behind = all.filter { $0.seat.isBehind == true && !$0.isHalf }
        guard let thing, !behind.isEmpty else {
            draw(all, people)
            guard let front = people.makeImage() else { return nil }
            whole.draw(back, in: room); whole.draw(front, in: room)
            guard let full = whole.makeImage(), let f = data(full, .jpeg), let b = data(back, .jpeg), let p = data(front, .png) else { return nil }
            return Joined(full: f, back: b, front: p, cover: nil, size: size)
        }
        guard let near = paper(true), let table = paper(true) else { return nil }
        draw(behind, people)
        draw(all.filter { $0.seat.isBehind != true || $0.isHalf }, near)
        guard let far = people.makeImage(), let fore = near.makeImage() else { return nil }
        table.draw(thing, in: lies)
        // Who is before the thing is not covered by it.
        table.setBlendMode(.destinationOut); table.draw(fore, in: room)
        people.draw(fore, in: room)
        guard let front = people.makeImage(), let cover = table.makeImage() else { return nil }
        for i in [back, far] { whole.draw(i, in: room) }
        whole.draw(thing, in: lies); whole.draw(fore, in: room)
        guard let full = whole.makeImage(), let f = data(full, .jpeg), let b = data(back, .jpeg), let p = data(front, .png), let c = data(cover, .png) else { return nil }
        return Joined(full: f, back: b, front: p, cover: c, size: size)
    }
    /// The figures side by side on gray, each with its id over it, for the AI.
    static func strip(_ all: [(id: String, image: CGImage)]) -> CGImage? {
        let high: CGFloat = 420, sizes = all.map { let k = high / CGFloat(max(1, $0.image.height)); return CGSize(width: min(560, CGFloat($0.image.width) * k), height: high) }, wide = sizes.reduce(20) { $0 + $1.width + 20 }
        guard let c = CGContext(data: nil, width: Int(wide), height: Int(high) + 50, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(CGColor(gray: 0.85, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: wide, height: high + 50)); c.interpolationQuality = .high
        var x: CGFloat = 20
        for (n, one) in all.enumerated() {
            let k = min(sizes[n].width / CGFloat(one.image.width), high / CGFloat(one.image.height))
            c.draw(one.image, in: CGRect(x: x, y: 4, width: CGFloat(one.image.width) * k, height: CGFloat(one.image.height) * k))
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: one.id, attributes: [.init(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica-Bold" as CFString, 26, nil)]))
            c.textPosition = CGPoint(x: x, y: high + 14); CTLineDraw(line, c)
            x += sizes[n].width + 20
        }
        return c.makeImage()
    }
}
