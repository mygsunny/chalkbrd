import Foundation

extension BoardPage {
    /// People and animals drawn in these steps whose face lacks something, by their number on the page. Who was carried here is known already.
    func incomplete(_ new: Set<Int>) -> [(number: Int, name: String, lacks: String)] {
        steps.enumerated().compactMap { i, s in
            guard new.contains(s.id), s.on == nil, hidden?.contains(.step(s.id)) != true, s.sketch.contains(where: { $0.limb?.kind == .head }) || Set(s.sketch.compactMap(\.limb)).count(where: { [.leg, .arm].contains($0.kind) }) > 1 else { return nil }
            // What was added to them counts as well.
            let all = steps.filter { root($0) == s.id }.flatMap(\.sketch), eyes = all.contains { $0.face?.kind == .eyes }, mouth = all.contains { $0.face?.kind == .mouth }
            guard !eyes || !mouth else { return nil }
            return (i + 1, s.name, !eyes && !mouth ? "eyes and mouth" : !eyes ? "eyes" : "mouth")
        }
    }
}
