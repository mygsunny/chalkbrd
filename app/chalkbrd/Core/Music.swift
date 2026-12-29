import Foundation

/// Music for a story, composed and played by the app itself: a tune on a music box over soft chords. A board always gets the same.
/// All of it stays in one scale, so that one mood can follow another anywhere: a storm is the same scale around its sixth note, which sounds minor.
nonisolated enum Music {
    enum Mood: String, CaseIterable {
        case calm, playful, night, storm
        /// Seconds of a bar of four beats.
        var bar: Double { switch self { case .calm: 240 / 76; case .playful: 240 / 106; case .night: 240 / 62; case .storm: 240 / 92 } }
        /// Eight chords for each of the three parts of the tune, as steps of the scale. The fourth asks, the last one answers.
        fileprivate var chords: [[Int]] {
            switch self {
            case .calm: [[0, 5, 3, 4, 0, 5, 4, 0], [3, 4, 2, 5, 3, 1, 4, 0], [5, 2, 3, 4, 1, 3, 4, 0]]
            case .playful: [[0, 3, 0, 4, 0, 3, 4, 0], [5, 3, 0, 4, 5, 1, 4, 0], [3, 0, 1, 4, 3, 5, 4, 0]]
            case .night: [[0, 3, 0, 4, 5, 3, 4, 0], [3, 0, 1, 4, 3, 5, 4, 0], [5, 3, 0, 4, 1, 3, 4, 0]]
            case .storm: [[5, 3, 5, 2, 5, 3, 2, 5], [3, 4, 5, 2, 1, 5, 2, 5], [5, 4, 3, 2, 1, 3, 2, 5]]
            }
        }
        /// How long the notes of a bar are, in eighths: bars that go, and bars that rest.
        fileprivate var going: [[Int]] {
            switch self {
            case .calm: [[2, 2, 2, 2], [3, 1, 2, 2], [4, 2, 2], [2, 1, 1, 4]]
            case .playful: [[2, 1, 1, 2, 2], [1, 1, 2, 1, 1, 2], [3, 1, 2, 2], [2, 2, 1, 1, 2]]
            case .night: [[4, 2, 2], [6, 2], [2, 2, 4], [3, 1, 4]]
            case .storm: [[3, 3, 2], [4, 3, 1], [3, 1, 4], [2, 2, 2, 2]]
            }
        }
        fileprivate var resting: [[Int]] { self == .playful ? [[2, 2, 4], [2, 1, 1, 4], [3, 1, 4]] : [[4, 4], [6, 2], [2, 6]] }
        /// What goes on below the tune, each bar in one of these ways: at which eighth which note of the chord.
        fileprivate var below: [[(Int, Int)]] {
            switch self {
            case .calm: [[(0, 0), (2, 2), (4, 1), (6, 2)], [(0, 0), (1, 1), (2, 2), (4, 3), (6, 2)], [(1, 1), (3, 2), (5, 3), (7, 2)]]
            case .playful: [[(2, 1), (2, 2), (6, 1), (6, 2)], [(1, 1), (3, 2), (5, 1), (7, 2)], [(2, 1), (3, 2), (6, 2), (7, 3)]]
            case .night: [[(2, 1), (5, 2)], [(1, 2), (4, 3)], [(3, 1), (6, 3)]]
            case .storm: [[(0, 0), (1, 1), (2, 2), (3, 1), (4, 0), (5, 1), (6, 2), (7, 1)], [(0, 0), (2, 1), (3, 2), (4, 0), (6, 1), (7, 2)], [(0, 2), (1, 1), (2, 0), (4, 2), (5, 1), (6, 0)]]
            }
        }
    }
    struct Note: Equatable {
        enum Voice: String { case tune, below, pad, bass }
        var at: Double, lasts: Double, pitch: Int, loud: Double, voice: Voice
        var tone: Double { 440 * pow(2, Double(pitch - 69) / 12) }
    }
    struct Score { var notes: [Note] = [], bars: [(at: Double, mood: Mood, chord: Int)] = [], tonic = 60 }
    /// Chance that comes out the same for the same board.
    struct Dice {
        var state: UInt64
        init(_ text: String) { state = text.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 } }
        mutating func roll() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var h = state
            h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9; h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB; h ^= h >> 31
            return Double(h >> 11) / Double(1 << 53)
        }
        mutating func one<T>(_ all: [T]) -> T { all[min(all.count - 1, Int(roll() * Double(all.count)))] }
    }
    static let scale = [0, 2, 4, 5, 7, 9, 11]
    static func pitch(_ step: Int, _ tonic: Int) -> Int { let o = Int((Double(step) / 7).rounded(.down)); return tonic + 12 * o + scale[step - 7 * o] }

    // MARK: Composing

    /// The parts of the tune in their order. One that comes back is varied.
    private static let form = [0, 0, 1, 0, 2, 1, 0, 2]
    /// `scenes`: how long each is seen, and its mood. The music turns with the first bar that begins in a scene, or just before it.
    static func compose(_ scenes: [(lasts: Double, mood: Mood)], seed: String) -> Score {
        var dice = Dice(seed), out = Score()
        out.tonic = dice.one([58, 60, 62, 63, 65])
        let total = scenes.reduce(0) { $0 + $1.lasts }, tonic = out.tonic
        // Three thoughts of a few steps up and down: all moods sing the same ones, in their own time.
        let ways = (0..<3).map { _ in (0..<9).map { _ in dice.one([-2, -1, -1, -1, 1, 1, 1, 2]) } }, starts = [dice.one([2, 4]), dice.one([6, 7]), dice.one([4, 5])]
        let rhythms = Dictionary(uniqueKeysWithValues: Mood.allCases.map { m in (m, (0..<3).map { _ in [dice.one(m.going), dice.one(m.resting)] }) })
        var k = 0, t = 0.15, last: Mood?, lead = 0, before = [Int](), n = 0, heard: [[(at: Int, long: Int, step: Int)]] = []
        func mood(at t: Double) -> Mood { var end = 0.0; for s in scenes { end += s.lasts; if t < end { return s.mood } }; return scenes.last?.mood ?? .calm }
        func add(_ at: Double, _ lasts: Double, _ step: Int, _ loud: Double, _ voice: Note.Voice, up: Int) { out.notes.append(Note(at: at, lasts: lasts, pitch: pitch(step, tonic) + up, loud: loud, voice: voice)) }
        while true {
            let m = mood(at: t + 0.7), bar = m.bar, eighth = bar / 8, isLast = t + bar > total - 2.4
            // A new mood begins with a new half of its tune, not in the middle of a thought.
            if m != last { k = (k + 3) / 4 * 4 }
            last = m
            let period = k / 8, i = k % 8, part = form[period % form.count], isNext = t + 2 * bar > total - 2.4, isIntro = n == 0
            let chord = isLast ? 0 : isNext ? 4 : isIntro ? (m == .storm ? 5 : 0) : m.chords[part][i], tones = [chord, chord + 2, chord + 4, chord + 7]
            out.bars.append((t, m, chord))
            // The chord, in the place that is nearest to the one before, so that it glides.
            let pads = (0..<3).map { v in [chord, chord + 2, chord + 4].map { $0 - (v > 0 && $0 == chord + 4 ? 7 : 0) - (v > 1 && $0 == chord + 2 ? 7 : 0) } }.min { a, b in far(a, before) < far(b, before) }!
            before = pads
            let soft = m == .playful ? 0.62 : m == .night ? 0.9 : 1
            for p in pads { add(max(0, t - 0.12), isLast ? 3.2 : bar, p, 0.15 * soft, .pad, up: 0) }
            var root = pitch(chord, tonic) - 12
            while root > 52 { root -= 12 }
            out.notes.append(Note(at: t, lasts: isLast ? 3 : bar * 0.9, pitch: root, loud: 0.3, voice: .bass))
            if m == .playful, !isLast { let fifth = root + pitch(chord + 4, tonic) - pitch(chord, tonic); out.notes.append(Note(at: t + bar / 2, lasts: bar * 0.4, pitch: fifth > 55 ? fifth - 12 : fifth, loud: 0.22, voice: .bass)) }
            // It ends at home, spread out like the last turn of a music box.
            if isLast { for (j, s) in [0, 2, 4, 7, 9].enumerated() { add(t + 0.11 * Double(j), 3, s, 0.42 - 0.04 * Double(j), .tune, up: 12) }; break }
            for (e, v) in m.below[(k * 2 + period) % 3] { add(t + Double(e) * eighth + dice.roll() * 0.008, eighth * 2, tones[v], (e % 4 == 0 ? 0.2 : 0.15) * (0.9 + dice.roll() * 0.2), .below, up: 0) }
            n += 1
            t += bar
            if isIntro { continue }
            k += 1

            // The tune: a thought, the same one over other chords, once more from another place, and an answer.
            let answers = i == 7, asks = i == 3, way = ways[part], up = m == .storm ? 0 : 12
            var rhythm = answers ? [8] : asks ? [2, 6] : rhythms[m]![part][i % 2]
            // What has been heard before comes back a little richer.
            if period > 1, !answers, !asks, dice.roll() < 0.45, let j = rhythm.firstIndex(where: { $0 == 4 || $0 == 2 && m == .playful }) { let l = rhythm[j]; rhythm.replaceSubrange(j...j, with: [l / 2, l / 2]) }
            let first = i % 2 == 0 ? starts[part] + (i == 2 ? dice.one([-1, 1]) : i == 4 ? dice.one([-2, 2]) : 0) + (period > 2 ? dice.one([-1, 0, 1]) : 0) : nil, from = [0, 0, 3, 0, 1, 0, 5, 0][i] + (i % 2 == 0 ? 0 : rhythms[m]![part][0].count), strays = dice.roll()
            func sung(_ shift: Int) -> [(at: Int, long: Int, step: Int)] {
                var e = 0, now = lead, out: [(at: Int, long: Int, step: Int)] = []
                for (j, l) in rhythm.enumerated() {
                    let move = way[(from + j) % way.count]
                    var s = j == 0 ? (first ?? lead + move) + shift : now + move
                    if answers || isNext && j == rhythm.count - 1 && l > 3 { s = nearest(s, [chord]) } else if e % 4 == 0 || l > 2 { s = nearest(s, [chord, chord + 2, chord + 4]) } else if period > 1, strays < 0.3 { s += strays < 0.15 ? -1 : 1 }
                    if s == now, j > 0, e % 4 != 0, l < 3 { s += move > 0 ? 1 : -1 }
                    // At the end of its range the tune turns back, and it never leaps far.
                    if s > 8 || s < -2 { s = nearest(min(7, max(-1, now - move)), e % 4 == 0 ? [chord, chord + 2, chord + 4] : Array(0..<7)) }
                    out.append((e, l, s))
                    now = s; e += l
                }
                return out
            }
            // The same bar does not come again so soon.
            let kept = answers ? sung(0) : [0, 1, -1, 2, -2, 3, 4].lazy.map(sung).first { b in !heard.contains { $0.elementsEqual(b) { $0 == $1 } } } ?? sung(0)
            heard = heard.suffix(5) + [kept]
            lead = kept.last!.step
            for (e, l, s) in kept {
                add(t - bar + Double(e) * eighth + dice.roll() * 0.01, Double(l) * eighth, s, (e == 0 ? 0.5 : e == 4 ? 0.45 : 0.39) * (0.93 + dice.roll() * 0.14), .tune, up: up)
                // A long note is answered from above, very softly.
                if l > 3, period % 2 == 1 || answers, m != .storm { add(t - bar + Double(e + 3) * eighth, eighth * 2, nearest(s + 4, [chord, chord + 2, chord + 4]), 0.13, .tune, up: up) }
            }
        }
        out.notes.sort { ($0.at, $0.pitch) < ($1.at, $1.pitch) }
        return out
    }
    private static func far(_ a: [Int], _ b: [Int]) -> Int { b.isEmpty ? abs(a.reduce(0, +) - 6) : zip(a.sorted(), b.sorted()).reduce(0) { $0 + abs($1.0 - $1.1) } + abs(a.reduce(0, +) - 6) / 3 }
    /// The note of a chord that is nearest to a step, in any octave.
    private static func nearest(_ s: Int, _ chord: [Int]) -> Int { (0...4).flatMap { d in [s - d, s + d] }.first { x in chord.contains { (($0 - x) % 7 + 7) % 7 == 0 } } ?? s }

    // MARK: Playing

    /// The score as sound, evenly loud: `loud` is the mean of it.
    static func play(_ score: Score, lasts: Double, rate: Double, loud: Double = 0.045) -> [Float] {
        let count = Int(lasts * rate)
        guard count > 0 else { return [] }
        var dry = [Double](repeating: 0, count: count)
        for n in score.notes {
            let f = n.tone
            switch n.voice {
            case .tune, .below:
                // A tongue of steel: it is plucked and dies away, its high sounds first.
                let long = 0.85 * pow(523 / f, 0.45) * (n.voice == .below ? 0.7 : 1)
                for (times, part, fades) in [(1.0, 1.0, 1.0), (2, 0.2, 0.55), (3, 0.09, 0.35), (5.4, 0.03, 0.12)] where f * times < 6500 { ring(&dry, n.at, f * times, n.loud * part, rise: 0.004, falls: long * fades, rate) }
            case .bass: for (times, part) in [(1.0, 1.0), (2, 0.4), (3, 0.12)] { ring(&dry, n.at, f * times, n.loud * part, rise: 0.03, falls: min(1.1, n.lasts * 0.5), rate) }
            case .pad: for (times, part) in [(0.9985, 0.5), (1.0015, 0.5), (2, 0.16), (3, 0.04)] { hum(&dry, n, f * times, n.loud * part, rate) }
            }
        }
        room(&dry, rate)
        // Loud enough and no louder; it comes and goes softly.
        let mean = sqrt(dry.reduce(0) { $0 + $1 * $1 } / Double(count)), most = dry.reduce(0) { max($0, abs($1)) }, k = min(loud / max(mean, 1e-9), 0.3 / max(most, 1e-9)), rises = min(1.2, lasts / 4) * rate, falls = min(1.8, lasts / 4) * rate
        return dry.enumerated().map { i, x in Float(x * k * ease(Double(i) / rises) * ease(Double(count - 1 - i) / falls)) }
    }
    static func ease(_ p: Double) -> Double { let p = min(1, max(0, p)); return p * p * (3 - 2 * p) }
    /// One pure tone that is struck and dies away. The wave is turned on from sample to sample, which is much faster than a sine for each.
    private static func ring(_ out: inout [Double], _ at: Double, _ f: Double, _ loud: Double, rise: Double, falls: Double, _ rate: Double) {
        let from = Int(at * rate), long = Int((rise + falls * 5.5) * rate), n = min(long, out.count - from), up = Int(rise * rate), end = Int(0.03 * rate)
        guard from >= 0, n > 0 else { return }
        let c = cos(2 * .pi * f / rate), s = sin(2 * .pi * f / rate), q = exp(-1 / (falls * rate))
        var x = 0.0, y = 1.0, level = loud
        out.withUnsafeMutableBufferPointer { o in
            for i in 0..<n {
                var v = x * level
                if i < up { v *= ease(Double(i) / Double(up)) } else { level *= q }
                if long - i < end { v *= Double(long - i) / Double(end) }
                o[from + i] += v
                (x, y) = (x * c + y * s, y * c - x * s)
            }
        }
    }
    /// One that swells and goes, into the next.
    private static func hum(_ out: inout [Double], _ note: Note, _ f: Double, _ loud: Double, _ rate: Double) {
        let from = Int(note.at * rate), rise = min(0.9, note.lasts * 0.4), long = Int((note.lasts + 0.9) * rate), n = min(long, out.count - from)
        guard from >= 0, n > 0 else { return }
        let c = cos(2 * .pi * f / rate), s = sin(2 * .pi * f / rate), up = rise * rate, down = 1.1 * rate
        var x = 0.0, y = 1.0
        out.withUnsafeMutableBufferPointer { o in
            for i in 0..<n {
                o[from + i] += x * loud * ease(Double(i) / up) * ease(Double(long - i) / down)
                (x, y) = (x * c + y * s, y * c - x * s)
            }
        }
    }
    /// A small room around it: four echoes that grow dull, and two that blur them.
    private static func room(_ dry: inout [Double], _ rate: Double) {
        var wet = [Double](repeating: 0, count: dry.count)
        for far in [0.0297, 0.0371, 0.0411, 0.0437] {
            var line = [Double](repeating: 0, count: Int(far * rate)), at = 0, dull = 0.0
            for i in dry.indices { let y = line[at]; dull = y * 0.6 + dull * 0.4; line[at] = dry[i] + dull * 0.8; wet[i] += y * 0.25; at = at + 1 == line.count ? 0 : at + 1 }
        }
        for far in [0.005, 0.0017] {
            var line = [Double](repeating: 0, count: Int(far * rate)), at = 0
            for i in wet.indices { let y = line[at], x = wet[i] + y * 0.7; line[at] = x; wet[i] = y - x * 0.7; at = at + 1 == line.count ? 0 : at + 1 }
        }
        for i in dry.indices { dry[i] += wet[i] * 0.3 }
    }

    // MARK: Under the voice

    static let duck = pow(10, -12.0 / 20)
    /// How loud the music is at every moment: a quarter while somebody speaks. It goes down before the first word and comes back when no other sentence follows soon.
    static func space(for spoken: [(from: Double, to: Double)], count: Int, rate: Double) -> [Float] {
        var spans: [(from: Double, to: Double)] = [], out = [Float](repeating: 1, count: count)
        for s in spoken.sorted(by: { $0.from < $1.from }) { if let l = spans.last, s.from - l.to < 1.6 { spans[spans.count - 1].to = max(l.to, s.to) } else { spans.append(s) } }
        let down = 0.35, up = 0.9
        for s in spans {
            for i in max(0, Int((s.from - down) * rate))..<max(0, min(count, Int((s.to + up) * rate))) where i < count {
                let t = Double(i) / rate, part = t < s.from ? ease((t - s.from + down) / down) : t > s.to ? 1 - ease((t - s.to) / up) : 1
                out[i] = Float(pow(duck, part))
            }
        }
        return out
    }
    static func level(_ x: [Float]) -> Double { x.isEmpty ? 0 : sqrt(x.reduce(0.0) { $0 + Double($1 * $1) } / Double(x.count)) }
    /// How loud the music is on its own: well below these sentences, whoever says them.
    static func loud(below voice: [[Float]]) -> Double {
        let levels = voice.map(level).filter { $0 > 0 }
        return levels.isEmpty ? 0.045 : min(0.05, max(0.018, levels.reduce(0, +) / Double(levels.count) * 0.4))
    }
    static func under(_ voice: [Float], spoken: [(from: Double, to: Double)], _ scenes: [(lasts: Double, mood: Mood)], seed: String, loud: Double, rate: Double) -> [Float] {
        mix(voice, play(compose(scenes, seed: seed), lasts: Double(voice.count) / rate, rate: rate, loud: loud), space(for: spoken, count: voice.count, rate: rate))
    }
    /// Voice and music in one, below the edge where it would crackle.
    static func mix(_ voice: [Float], _ music: [Float], _ room: [Float]) -> [Float] {
        voice.indices.map { i in
            let x = voice[i] + (i < music.count ? music[i] * room[i] : 0), a = abs(x)
            return a <= 0.9 ? x : (x < 0 ? -1 : 1) * (0.9 + 0.09 * tanh((a - 0.9) / 0.09))
        }
    }
}
