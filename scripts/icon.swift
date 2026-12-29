// swift scripts/icon.swift: draws the app's icon, a chalk line on a dark board, into the asset catalog.
import AppKit
let folder = URL(filePath: CommandLine.arguments[1])
func draw(_ side: Int) -> Data {
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(side) / 1024
    c.scaleBy(x: k, y: k)
    func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }
    let frame = CGRect(x: 100, y: 100, width: 824, height: 824), board = frame.insetBy(dx: 42, dy: 42)
    // The wooden frame, with the shadow all icons have.
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * k), blur: 26 * k, color: color(0, 0, 0, 0.35))
    c.addPath(CGPath(roundedRect: frame, cornerWidth: 186, cornerHeight: 186, transform: nil)); c.setFillColor(color(196, 146, 92)); c.fillPath()
    c.restoreGState()
    c.addPath(CGPath(roundedRect: frame.insetBy(dx: 10, dy: 10), cornerWidth: 178, cornerHeight: 178, transform: nil)); c.setStrokeColor(color(226, 180, 124)); c.setLineWidth(10); c.strokePath()
    c.addPath(CGPath(roundedRect: board, cornerWidth: 146, cornerHeight: 146, transform: nil)); c.saveGState(); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [color(50, 72, 64), color(30, 44, 40)] as CFArray, locations: [0, 1])!, start: CGPoint(x: 0, y: 924), end: CGPoint(x: 0, y: 100), options: [])
    // Where something was wiped off.
    c.setStrokeColor(color(255, 255, 255, 0.045)); c.setLineWidth(70); c.setLineCap(.round)
    for y in [330.0, 560] { c.move(to: CGPoint(x: 210, y: y)); c.addCurve(to: CGPoint(x: 820, y: y + 40), control1: CGPoint(x: 400, y: y + 90), control2: CGPoint(x: 600, y: y - 60)); c.strokePath() }
    c.restoreGState()
    // A chalk line is a row of soft dots with gaps, so that it is grainy at large sizes and clear at small ones.
    func chalk(_ path: CGPath, _ ink: CGColor, _ width: CGFloat) {
        c.addPath(path); c.setStrokeColor(ink); c.setLineWidth(width); c.setLineCap(.round); c.setLineJoin(.round); c.strokePath()
        guard side >= 128 else { return }
        c.saveGState(); c.addPath(path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4)); c.clip()
        let b = path.boundingBox.insetBy(dx: -width, dy: -width)
        srand48(7)
        for _ in 0..<Int(b.width * b.height / 60) { let r = 1.5 + drand48() * 3; c.setFillColor(color(36, 54, 48, 0.55)); c.fillEllipse(in: CGRect(x: b.minX + drand48() * b.width, y: b.minY + drand48() * b.height, width: r, height: r)) }
        c.restoreGState()
    }
    let hill = CGMutablePath(); hill.move(to: CGPoint(x: 200, y: 330)); hill.addCurve(to: CGPoint(x: 640, y: 372), control1: CGPoint(x: 330, y: 470), control2: CGPoint(x: 500, y: 430))
    chalk(hill, color(172, 226, 168), 30)
    let house = CGMutablePath(); house.move(to: CGPoint(x: 330, y: 432)); house.addLine(to: CGPoint(x: 334, y: 600)); house.addLine(to: CGPoint(x: 536, y: 596)); house.addLine(to: CGPoint(x: 540, y: 432))
    chalk(house, color(242, 240, 230), 28)
    let roof = CGMutablePath(); roof.move(to: CGPoint(x: 288, y: 588)); roof.addLine(to: CGPoint(x: 436, y: 722)); roof.addLine(to: CGPoint(x: 584, y: 584))
    chalk(roof, color(246, 164, 156), 30)
    chalk(CGPath(ellipseIn: CGRect(x: 660, y: 650, width: 116, height: 116), transform: nil), color(250, 232, 146), 28)
    // The stick, at the end of the line it has just drawn.
    c.saveGState(); c.translateBy(x: 650, y: 366); c.rotate(by: -0.72)
    c.setShadow(offset: CGSize(width: 8 * k, height: -14 * k), blur: 18 * k, color: color(0, 0, 0, 0.45))
    c.addPath(CGPath(roundedRect: CGRect(x: 0, y: -44, width: 270, height: 88), cornerWidth: 26, cornerHeight: 26, transform: nil)); c.setFillColor(color(158, 202, 246)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.addPath(CGPath(roundedRect: CGRect(x: 16, y: 6, width: 236, height: 24), cornerWidth: 12, cornerHeight: 12, transform: nil)); c.setFillColor(color(214, 234, 252, 0.85)); c.fillPath()
    c.addPath(CGPath(ellipseIn: CGRect(x: 238, y: -42, width: 32, height: 84), transform: nil)); c.setFillColor(color(112, 160, 212)); c.fillPath()
    c.restoreGState()
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] { try! draw(points * scale).write(to: folder.appending(path: "icon-\(points)@\(scale)x.png")) }
