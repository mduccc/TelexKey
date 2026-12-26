import XCTest
@testable import TelexKeyKit

final class TypingSessionTests: XCTestCase {
    /// Types keys on a simulated screen. "⌫" is Delete, "\n" Return, "\t" Tab, "→" a caret movement.
    private func type(_ keys: String, _ configure: (inout TypingOptions) -> Void = { _ in }) -> String {
        var options = TypingOptions()
        configure(&options)
        var session = TypingSession(options: options)
        var screen = ""
        for ch in keys {
            let key: TypingSession.Key = switch ch {
            case "⌫": .delete
            case "\n": .returnKey
            case "\t": .terminator
            case "→": .navigation
            default: .character(ch)
            }
            let outcome = session.handle(key)
            screen.removeLast(outcome.backspaces)
            screen += outcome.insert
            guard outcome.passKey, ch != "→" else { continue }
            if ch == "⌫" { _ = screen.popLast() } else { screen.append(ch) }
        }
        return screen
    }

    func testSentence() {
        XCTAssertEqual(type("Tieengs Vieetj raats ddepj, ddungs khoong?"), "Tiếng Việt rất đẹp, đúng không?")
        XCTAssertEqual(type("dduwowngf phoos Nguyeenx Hueej"), "đường phố Nguyễn Huệ")
    }

    func testUppercase() { XCTAssertEqual(type("DDUWOWNGF "), "ĐƯỜNG ") }

    func testDigitsAreNeverMarks() { XCTAssertEqual(type("a1 e6 d9 tieng61 "), "a1 e6 d9 tieng61 ") }

    func testEnglishIsRestored() {
        XCTAssertEqual(type("google windows "), "google windows ")
        XCTAssertEqual(type("google\n"), "google\n")
        XCTAssertEqual(type("google\t"), "google\t")
    }

    func testFreeMarking() {
        XCTAssertEqual(type("trangw "), "trăng ")
        XCTAssertEqual(type("trangw ") { $0.freeMarking = false }, "trangw ")
    }

    func testTonePlacement() {
        XCTAssertEqual(type("hoaf "), "hòa ")
        XCTAssertEqual(type("hoaf ") { $0.modernTone = true }, "hoà ")
    }

    func testDelete() {
        XCTAssertEqual(type("tieengs⌫⌫"), "tiế")
        XCTAssertEqual(type("vieetj ⌫⌫⌫⌫⌫"), "")
    }

    func testDeletingTheSpaceReopensTheWord() { XCTAssertEqual(type("thays ⌫a "), "thấy ") }

    func testCaretMovementStartsANewWord() { XCTAssertEqual(type("a→a"), "aa") }

    func testDoubledToneKeyCancelsTheTone() { XCTAssertEqual(type("ass"), "as") }
}
