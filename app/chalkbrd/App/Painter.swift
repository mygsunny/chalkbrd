import CoreGraphics
import Foundation
import ProviderKit

/// Lets ChatGPT's own image tool paint, with the sign-in and the plan that draw everything else. A process of its own: only there may that one tool run.
final class Painter {
    let provider: any GenerationProvider
    var model = "", effort = "low"
    init(_ provider: any GenerationProvider) { self.provider = provider }
    struct Unpainted: LocalizedError { var errorDescription: String? { "ChatGPT did not paint this picture. Try again, or say it in another way." } }

    /// At most so many at the same time: more are not painted any sooner.
    static let most = 4
    private var running = 0, waiting: [CheckedContinuation<Void, Never>] = []
    func paint(_ words: String, _ pictures: [Data]) async throws -> Data {
        if running >= Self.most { await withCheckedContinuation { waiting.append($0) } } else { running += 1 }
        defer { if waiting.isEmpty { running -= 1 } else { waiting.removeFirst().resume() } }
        for turn in 0..<2 {
            try Task.checkCancellation()
            let start = ContinuousClock.now
            var out: Data?
            do {
                let request = GenerationRequest(baseInstructions: PaintedPrompt.painter, input: words, model: model, effort: effort, pictures: pictures)
                for try await event in provider.generate(request) {
                    try Task.checkCancellation()
                    if case .picture(let data) = event { out = data }
                    if case .finished(let r) = event { let id = r.threadID; Task { await provider.release(threadID: id) } }
                }
            } catch let e as ProviderError where turn == 0 && [.network, .busy, .connectionLost, .timedOut, .interrupted, .emptyAnswer].contains(e.kind) && out == nil { continue }
            catch { if out == nil { throw error } }
            Log.line("painted \(out?.count ?? 0) bytes in \((ContinuousClock.now - start) / .milliseconds(1)) ms | \(words.prefix(50))")
            if let out { return out }
        }
        throw Unpainted()
    }
}
