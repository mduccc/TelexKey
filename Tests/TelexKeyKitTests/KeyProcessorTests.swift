import AppKit
import Carbon.HIToolbox
import XCTest
@testable import TelexKeyKit

/// Sends real key events through the processor into a real text view, without an event tap.
@MainActor
final class KeyProcessorTests: XCTestCase {
    private let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 100),
                                  styleMask: [.titled], backing: .buffered, defer: true)
    private let processor = KeyProcessor()

    override func setUp() async throws {
        window.contentView?.addSubview(view)
        window.makeFirstResponder(view)
    }

    private func event(_ code: Int, _ text: String? = nil, _ flags: CGEventFlags = []) -> CGEvent {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)!
        event.flags = flags
        if let text { event.keyboardSetUnicodeString(stringLength: text.utf16.count, unicodeString: Array(text.utf16)) }
        return event
    }

    private func deliver(_ event: CGEvent) {
        guard event.type == .keyDown, let source = NSEvent(cgEvent: event) else { return }
        // NSTextView ignores Delete unless the event belongs to a window, as events from the system do.
        let key = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: source.modifierFlags, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: source.characters ?? "",
            charactersIgnoringModifiers: source.charactersIgnoringModifiers ?? "", isARepeat: false,
            keyCode: source.keyCode)!
        view.keyDown(with: key)
    }

    private func press(_ event: CGEvent) {
        if processor.process(event, post: deliver) { deliver(event) }
    }

    private func type(_ text: String) {
        for ch in text { press(event(ch == " " ? kVK_Space : 0, String(ch))) }
    }

    func testTypingIntoATextView() {
        type("Tieengs Vieetj google ")
        XCTAssertEqual(view.string, "Tiếng Việt google ")
        press(event(kVK_Delete))
        XCTAssertEqual(view.string, "Tiếng Việt google")
    }

    func testSuggestionGuardLeavesNoPlaceholder() {
        processor.suggestionClearing = { .placeholder }
        type("tieengs vieetj ")
        XCTAssertEqual(view.string, "tiếng việt ")
    }

    func testSuggestionGuardReplacesASelectedSuggestion() {
        processor.suggestionClearing = { .placeholder }
        type("viee")
        XCTAssertEqual(view.string, "viê")
        // The field completes the word and selects the completed part.
        view.insertText("tnam", replacementRange: NSRange(location: 3, length: 0))
        view.setSelectedRange(NSRange(location: 3, length: 4))
        type("j")
        XCTAssertEqual(view.string, "việ")
    }

    func testInactivePassesEverything() {
        processor.isActive = { false }
        type("tieengs ")
        XCTAssertEqual(view.string, "tieengs ")
    }

    func testShortcutTogglesAndIsNotTyped() {
        var toggles = 0
        processor.onToggle = { toggles += 1 }
        press(event(kVK_ANSI_Z, "Ω", .maskAlternate))
        XCTAssertEqual(toggles, 1)
        XCTAssertEqual(view.string, "")
        press(event(kVK_ANSI_Z, "z"))
        XCTAssertEqual(toggles, 1)
        XCTAssertEqual(view.string, "z")
    }

    func testKeyClassification() {
        func key(_ e: CGEvent) -> TypingSession.Key {
            KeyProcessor.key(for: e, keyCode: Int(e.getIntegerValueField(.keyboardEventKeycode)))
        }
        XCTAssertEqual(key(event(kVK_LeftArrow)), .navigation)
        XCTAssertEqual(key(event(kVK_F5)), .navigation)
        XCTAssertEqual(key(event(kVK_ANSI_C, "c", .maskCommand)), .navigation)
        XCTAssertEqual(key(event(kVK_ANSI_A, "A", .maskShift)), .character("A"))
    }

    func testOwnEventsAreIgnored() {
        let own = SyntheticKeys().events(for: KeyOutcome(insert: "s", passKey: false), clearing: .notNeeded)[0]
        type("a")
        press(own)
        XCTAssertEqual(view.string, "as")
    }
}
