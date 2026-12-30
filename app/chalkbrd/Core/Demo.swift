import Foundation

extension BoardPage {
    /// Drawn in this very app: a kid that was made of a chalk figure, a flying dragon and a dog, all of which can be taken hold of. `Resources/Guide/demo.json`.
    static let demo: BoardPage? = Bundle.main.url(forResource: "demo", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(BoardPage.self, from: $0) }
}
