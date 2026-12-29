import Foundation
import ProviderKit

struct AnswerUsage: Equatable, Codable {
    var input, cached, output, reasoning: Int
    init(_ u: TokenUsage) { (input, cached, output, reasoning) = (u.input, u.cachedInput, u.output, u.reasoning) }
}

/// Model, effort and speed. A nil model means the account's default, a nil tier standard speed.
struct LaneChoice: Codable, Equatable {
    var model: String?
    var effort = "medium"
    var tier: String?
    /// Nothing here may fail because a model was withdrawn: the closest available choice is used instead.
    func resolved(in models: [ProviderModel], without refused: String? = nil) -> LaneChoice {
        let usable = models.filter { $0.id != refused }
        guard let found = usable.first(where: { $0.id == model }) ?? usable.first(where: \.isDefault) ?? usable.first else { return self }
        return LaneChoice(model: found.id, effort: found.efforts.contains { $0.id == effort } || found.efforts.isEmpty ? effort : found.defaultEffort,
                          tier: found.tiers.contains { $0.id == tier } ? tier : nil)
    }
}

/// How one request went.
struct Answer: Equatable, Codable {
    var model = "", effort = ""
    var usage: AnswerUsage?
    var asked = Date.now
    /// Milliseconds from asking: the first letter of the answer, the first stroke that could be drawn, and its end.
    var firstLetter, firstStroke, total: Int?
    /// Letters sent and received.
    var sent = 0, received = 0
    var isLive = false, isDone = false
}
