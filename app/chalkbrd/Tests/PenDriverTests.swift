import SwiftUI
import Testing

/// The chalk goes along each line while it is drawn, also when several are drawn at once and the pen passes from one to another.
@Suite struct PenDriverTests {
    @Test func theChalkStaysWithEveryLineToItsEnd() {
        let d = PenDriver()
        var now = 10.0, tips: [Int: [(part: PenDriver.Part, at: CGPoint, drawn: Double)]] = [:]
        d.clock = { now }
        d.onTip = { tips[$0, default: []].append(($1, $2, $3)) }
        for n in 1...3 { d.place(n, CGRect(x: 100 * Double(n), y: 50, width: 80, height: 80), scale: 2) { CGPoint(x: 40 * $0, y: 5) } }
        d.now(1, beside: [2])
        d.begin(1, delay: 0.1, seconds: 0.4, isEven: false, ink: .blue, tone: .black)
        d.begin(2, delay: 0.2, seconds: 0.3, isEven: false, ink: .red, tone: .black)
        // The pen passes on while the second one still waits for its stick: that one is not at its end because of it.
        for k in 0..<80 {
            now = 10 + Double(k) / 120
            if k == 12 { d.now(3, beside: [1, 2]); d.begin(3, delay: 0, seconds: 0.3, isEven: true, ink: .green, tone: .black) }
            d.step()
        }
        for (n, all) in tips {
            #expect(all.first?.drawn == 0 && all.last?.drawn == 1 && all.allSatisfy { $0.part != .none }, "\(n)")
            // Step by step and never back, without a leap.
            #expect(zip(all, all.dropFirst()).allSatisfy { $1.drawn >= $0.drawn && $1.drawn - $0.drawn < 0.12 }, "\(n)")
            #expect(all.last?.at == CGPoint(x: 100 * Double(n) + 80, y: 60))
        }
        #expect(tips.count == 3 && tips[2]!.filter { $0.drawn == 0 }.count > 20)
    }
}
