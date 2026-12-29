import Testing

struct StyleWordsTests {
    @Test func clean() {
        #expect(Words.clean("  a cat \n", 20) == "a cat")
        #expect(Words.clean("one\r\n\ttwo\u{0}three", 40) == "one two three")
        #expect(Words.clean("left\u{202E}right\u{200B}end", 40) == "left right end", "Signs that turn the writing around go")
        #expect(Words.clean(nil, 9) == "" && Words.clean(12, 9) == "" && Words.clean("\u{200B}\n", 9) == "")
        #expect(Words.clean("画一只猫", 4) == "画一只猫")
        #expect(Words.clean("画一只黑猫", 4) == "画一只…")
        #expect(Words.clean("12345", 5) == "12345" && Words.clean("123456", 5) == "1234…")
    }
    @Test func cleanKeepsPicturesWhole() { #expect(Words.clean("👨‍👩‍👧 at home ❤️", 40) == "👨‍👩‍👧 at home ❤️") }
}
