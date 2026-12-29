import CoreGraphics
import SwiftUI

/// The board of the blackboard style: dark gray slate on which chalk was wiped off again and again, never quite. The cloth went over it in wide strokes that
/// lie over each other; what was written shows through here and there as a ghost. Always the same one, so that nothing flickers, and quiet enough to read on.
enum Slate {
    static let wide = 1600, high = 1000
    private static var known: CGImage?
    static var image: CGImage? { if known == nil { known = made() }; return known }
    /// How much chalk is left at each place, from 0 to 1. The slate itself is `Shade.board`.
    nonisolated static func dust(_ w: Int, _ h: Int) -> [Float] {
        func hash(_ x: Int, _ y: Int, _ s: Int) -> Float { var h = UInt64(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xffff) / 65535 }
        func smooth(_ u: Float, _ v: Float, _ s: Int) -> Float {
            let i = Int(u.rounded(.down)), j = Int(v.rounded(.down)), a = u - Float(i), b = v - Float(j), p = a * a * (3 - 2 * a), q = b * b * (3 - 2 * b)
            return (hash(i, j, s) * (1 - p) + hash(i + 1, j, s) * p) * (1 - q) + (hash(i, j + 1, s) * (1 - p) + hash(i + 1, j + 1, s) * p) * q
        }
        let k = Float(w) / 1600
        var out = [Float](repeating: 0, count: w * h)
        // Clouds of dust that settled.
        for y in 0..<h { for x in 0..<w { let u = Float(x) / k, v = Float(y) / k; out[y * w + x] = 0.055 + 0.11 * max(0, smooth(u / 330, v / 230, 1) * 0.65 + smooth(u / 120, v / 90, 2) * 0.35 - 0.36) } }
        var n = 0
        func chance() -> Float { n += 1; return hash(n, n &* 7, 91) }
        /// One stroke of the cloth or of chalk along a bow, as `at(along 0...1, across -1...1, points from its beginning)` says.
        func stroke(from a: CGPoint, turn: Float, long: Float, bow: Float, half: Float, _ at: (Float, Float, Float) -> Float, _ put: (inout Float, Float) -> Void) {
            let c = cos(turn), s = sin(turn), ax = Float(a.x) * k, ay = Float(a.y) * k, l = long * k, r = half * k, reach = abs(bow) * k + r + 2
            let xs = [ax, ax + l * c], ys = [ay, ay + l * s]
            for y in max(0, Int(ys.min()! - reach))..<max(0, min(h, Int(ys.max()! + reach))) where max(0, Int(ys.min()! - reach)) < min(h, Int(ys.max()! + reach)) {
                let from = max(0, Int(xs.min()! - reach)), to = min(w, Int(xs.max()! + reach))
                guard from < to else { continue }
                for x in from..<to {
                    let dx = Float(x) - ax, dy = Float(y) - ay, along = (dx * c + dy * s) / l
                    guard along > 0, along < 1 else { continue }
                    let across = (dy * c - dx * s - bow * k * sin(along * .pi)) / r
                    guard abs(across) < 1 else { continue }
                    let v = at(along, across, along * long)
                    if v > 0 { put(&out[y * w + x], v) }
                }
            }
        }
        // What was written, before it was wiped: loops and short lines, broken by the slate.
        for i in 0..<26 {
            let at = CGPoint(x: Double(chance()) * 1500, y: 90 + Double(chance()) * 820), long = 50 + chance() * 190, turn = (chance() - 0.5) * 1.1, bow = (chance() - 0.5) * 90, strong = 0.05 + chance() * 0.09
            stroke(from: at, turn: turn, long: long, bow: bow, half: 3.4, { a, c, d in strong * (1 - c * c) * min(1, a * 9, (1 - a) * 9) * max(0, smooth(d / 7, c * 2 + 40, 30 + i) * 1.6 - 0.35) }) { $0 += $1 }
        }
        // The cloth: every stroke takes some away and leaves some, in fine lines along its way.
        for i in 0..<46 {
            let turn = (chance() - 0.5) * (i % 5 == 0 ? 1.9 : 0.62) + (chance() < 0.5 ? 0 : .pi), long = 330 + chance() * 620, half = 26 + chance() * 44
            let at = CGPoint(x: Double(chance()) * 1900 - 150, y: Double(chance()) * 1100 - 50), strong = 0.03 + chance() * 0.085, bow = (chance() - 0.5) * 150, takes = i % 3 == 0
            stroke(from: at, turn: turn, long: long, bow: bow, half: half, { a, c, d in
                let lines = smooth(c * half / 2.6 + 60, d / 260, 200 + i) * 0.6 + smooth(c * half / 9 + 60, d / 420, 300 + i) * 0.4, edge = abs(c) > 0.8 ? 1 - (abs(c) - 0.8) / 0.2 : 1
                return edge * min(1, a * 6, (1 - a) * 3) * (takes ? 0.32 + lines * 0.3 : max(0, lines * 1.5 - 0.3) * strong + (abs(c) > 0.72 && abs(c) < 0.9 ? strong * 0.45 : 0))
            }) { if takes { $0 *= 1 - $1 } else { $0 += $1 } }
        }
        // The tooth of the slate holds it unevenly.
        for y in 0..<h { for x in 0..<w { out[y * w + x] = min(0.34, max(0, out[y * w + x] * (0.8 + 0.4 * hash(x, y, 7)))) } }
        return out
    }
    private static func made() -> CGImage? {
        let start = ContinuousClock.now
        defer { Log.line("slate in \((ContinuousClock.now - start) / .milliseconds(1)) ms") }
        let d = dust(wide, high), slate = Shade.board, chalk = Shade(226, 228, 230)
        var bytes = [UInt8](repeating: 255, count: wide * high * 4)
        for i in d.indices { let a = Double(d[i]); (bytes[i * 4], bytes[i * 4 + 1], bytes[i * 4 + 2]) = (UInt8(slate.r + (chalk.r - slate.r) * a), UInt8(slate.g + (chalk.g - slate.g) * a), UInt8(slate.b + (chalk.b - slate.b) * a)) }
        return CGDataProvider(data: Data(bytes) as CFData).flatMap { CGImage(width: wide, height: high, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: wide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }
}
