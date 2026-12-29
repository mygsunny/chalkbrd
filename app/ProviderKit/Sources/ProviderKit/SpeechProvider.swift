import Foundation

/// A backend whose live voice can read text aloud. The sound goes straight to the caller's own WebRTC peer; here are only the call's two
/// descriptions and the words.
public protocol SpeechProvider: Sendable {
    /// Nothing happens before `open`. `instructions` is who the voice is and what it does with the text it gets.
    func speech(instructions: String) -> any SpeechSession
}

public protocol SpeechSession: AnyObject, Sendable {
    /// What is heard, in order. Ends after `failed` or `closed`.
    var events: AsyncStream<SpeechEvent> { get }
    /// Takes the peer's offer (SDP) and returns the answer. Can be called once.
    func open(_ offer: String) async throws -> String
    func send(_ text: String) async throws
    func close() async
}

public enum SpeechEvent: Sendable, Equatable {
    /// A few more letters of what the voice is saying right now.
    case heard(String)
    /// All of what it said in one go. Comes a second or two after the last word.
    case said(String)
    case failed(ProviderError)
    case closed
}
