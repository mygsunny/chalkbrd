import Foundation
@testable import ProviderKit
import Testing

/// Answers that break off, are given up or are written again: what stays on the board.
@Suite(.serialized) struct LessonRepairTests {
    private let provider = FakeProvider1(), voice = FakeVoice1()
    private let center: BoardCenter
    init() {
        center = BoardCenter(provider: provider, narrator: Narrator(voice: voice))
        center.models = { FakeProvider1.models }
        center.speaks = { false }
    }
    private func wait(_ what: Comment, _ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        try #require(condition(), what)
    }
    private static func step(_ name: String, _ lines: Int, page: Int = 1) -> String {
        #"{"page":\#(page),"title":"","name":"\#(name)","say":"","draw":[\#((0..<lines).map { #"{"k":"l","p":[100,\#(100 + $0 * 30),600,\#(100 + $0 * 30)],"f":"o","c":"gray"}"# }.joined(separator: ","))]}"#
    }
    private static func whole(_ steps: [String]) -> String { #"{"act":"draw","to":0,"marks":[\#(steps.joined(separator: ","))],"title":"T","topic":""}"# }
    /// The beginning of an answer: whole steps, and one of which two lines are there and a third is begun.
    private static func half(_ steps: [String]) -> String { #"{"act":"draw","to":0,"marks":["# + (steps + [String(step("half", 3).dropLast(20))]).joined(separator: ",") }
    /// One answer after the other: its text, and what it ends with if not well.
    private func answers(_ all: [(String, ProviderError?)]) {
        provider.script = { [provider] request, out in
            let (text, problem) = all[min(provider.requests.count, all.count) - 1]
            if !text.isEmpty { out.yield(.delta(text)) }
            if let problem { return out.finish(throwing: problem) }
            out.yield(.finished(GenerationResult(text: "", threadID: "t", model: request.model, usage: nil)))
            out.finish()
        }
    }
    private var names: [String] { center.board.pages.flatMap(\.steps).map(\.name) }
    private var isDone: Bool { center.work == .idle && center.pending.isEmpty }

    @Test func undoWithNothingToUndoIsSaidAndNotAsked() {
        center.ask("undo")
        #expect(center.notice == "There is nothing to undo.")
        center.ask("redo")
        #expect(center.notice == "There is nothing to redo." && provider.requests.isEmpty)
    }
    /// Whole steps stay, half a one goes, and it says so.
    @Test func anAnswerThatBreaksOffKeepsItsWholeSteps() async throws {
        answers([(Self.half([Self.step("hill", 2)]), ProviderError(.connectionLost))])
        center.ask("draw a hill")
        try await wait("done") { provider.requests.count == 1 && isDone }
        #expect(names == ["hill"] && center.problem != nil && center.board.said.map(\.text) == ["draw a hill"])
        // And that can be taken back.
        center.undo()
        #expect(center.board.isEmpty && center.canRedo)
        center.redo()
        #expect(names == ["hill"])
    }
    @Test func aSentenceThatNeverBeganIsAskedAgain() async throws {
        answers([("", ProviderError(.connectionLost)), (Self.whole([Self.step("hill", 2)]), nil)])
        center.ask("draw a hill")
        try await wait("asked again") { provider.requests.count == 2 && isDone }
        #expect(names == ["hill"] && center.problem == nil && !center.isLost && center.board.said.map(\.text) == ["draw a hill"])
    }
    /// Only half of the first step was there, and that goes: nothing is left of the answer, so the sentence must not be lost.
    @Test func aSentenceOfWhichNothingIsLeftIsAskedAgain() async throws {
        answers([(Self.half([]), ProviderError(.connectionLost)), (Self.whole([Self.step("hill", 2)]), nil)])
        center.ask("draw a hill")
        try await wait("first") { provider.requests.count >= 1 && center.work == .idle }
        try? await Task.sleep(for: .seconds(1.3))
        #expect(provider.requests.count == 2 && names == ["hill"], "asked \(provider.requests.count) times, on the board: \(names)")
    }
    @Test func anAnswerWrittenAgainBeginsAnew() async throws {
        let first = Self.half([Self.step("hill", 2)]), second = Self.whole([Self.step("tree", 1), Self.step("bird", 1)])
        provider.script = { request, out in
            for e in [GenerationEvent.delta(first), .textReset, .delta(second)] { out.yield(e) }
            out.yield(.finished(GenerationResult(text: "", threadID: "t", model: request.model, usage: nil)))
            out.finish()
        }
        center.ask("draw a hill")
        try await wait("done") { provider.requests.count == 1 && isDone }
        #expect(names == ["tree", "bird"] && center.board.pages.count == 1 && center.board.said.count == 1)
        #expect(Set(center.board.pages.flatMap(\.steps).map(\.id)).count == 2)
    }
    /// What somebody did by hand while the answer came in is not part of the answer.
    @Test func anAnswerWrittenAgainLeavesWhatWasDoneByHand() async throws {
        let first = Self.half([]), second = Self.whole([Self.step("tree", 1)])
        provider.script = { request, out in
            out.yield(.delta(first))
            try? await Task.sleep(for: .milliseconds(200))
            out.yield(.textReset); out.yield(.delta(second))
            out.yield(.finished(GenerationResult(text: "", threadID: "t", model: request.model, usage: nil)))
            out.finish()
        }
        center.ask("draw a hill")
        try await wait("writing") { center.work == .writing }
        center.setStyle(.crayon)
        center.rename("My story")
        try await wait("done") { isDone }
        #expect(names == ["tree"] && center.board.style == .crayon && center.board.title == "My story", "\(center.board.style) \(center.board.title)")
    }
    @Test func aWithdrawnModelIsReplacedOnce() async throws {
        center.choice = { LaneChoice(model: "gpt-6-luna") }
        let text = Self.whole([Self.step("hill", 2)])
        provider.script = { request, out in
            if request.model == "gpt-6-luna" { return out.finish(throwing: ProviderError(.modelUnavailable)) }
            out.yield(.delta(text)); out.finish()
        }
        center.ask("draw a hill")
        try await wait("done") { provider.requests.count == 2 && isDone }
        #expect(provider.requests.map(\.model) == ["gpt-6-luna", "sol"] && names == ["hill"] && center.problem == nil)
    }
    @Test func atTheLimitWhatWasSaidIsKeptAndDrawnLater() async throws {
        answers([("", ProviderError(.usageLimit)), (Self.whole([Self.step("hill", 2)]), nil), (Self.whole([Self.step("tree", 1)]), nil)])
        center.ask("draw a hill")
        try await wait("limit") { center.isLimited }
        center.ask("and a tree")
        #expect(provider.requests.count == 1 && center.pending.map(\.words) == ["draw a hill", "and a tree"] && center.canTryAgain)
        center.tryAgain()
        try await wait("both") { provider.requests.count == 3 && isDone }
        #expect(names == ["hill", "tree"] && center.board.said.map(\.text) == ["draw a hill", "and a tree"])
    }
    @Test func anAnswerThatStandsStillEnds() async throws {
        center.standstill = (.milliseconds(300), .milliseconds(100))
        let text = Self.half([Self.step("hill", 2)])
        provider.script = { _, out in out.yield(.delta(text)); try? await Task.sleep(for: .seconds(20)); out.finish() }
        center.ask("draw a hill")
        try await wait("ended") { center.problem != nil && isDone }
        #expect(names == ["hill"] && provider.requests.count == 1)
    }
    /// Undone while it is still written: what comes late does not come back.
    @Test func undoStopsAnAnswerThatIsStillComing() async throws {
        let first = Self.half([Self.step("hill", 2)])
        provider.script = { _, out in out.yield(.delta(first)); try? await Task.sleep(for: .milliseconds(150)); out.yield(.delta(Self.step("late", 1))); out.finish() }
        center.ask("draw a hill")
        try await wait("writing") { names.contains("half") }
        center.undo()
        #expect(center.board.isEmpty && center.work == .idle)
        try await Task.sleep(for: .milliseconds(300))
        #expect(center.board.isEmpty && center.arrivals.isEmpty && center.board.said.allSatisfy(\.isBack))
    }
    @Test func choicesFallBackToWhatExists() {
        let models = FakeProvider1.models
        #expect(LaneChoice(model: "gone", effort: "ultra", tier: "x").resolved(in: models) == LaneChoice(model: "sol", effort: "high"))
        #expect(LaneChoice(model: "gpt-6-luna", tier: "fast").resolved(in: models) == LaneChoice(model: "gpt-6-luna", tier: "fast"))
        #expect(LaneChoice().resolved(in: models).model == "sol" && LaneChoice(model: "kept").resolved(in: []) == LaneChoice(model: "kept"))
    }
}
