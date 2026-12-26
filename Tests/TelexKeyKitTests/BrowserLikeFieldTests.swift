import AppKit
import Carbon.HIToolbox
import WebKit
import XCTest
@testable import TelexKeyKit

/// Conditions found in browsers: an address bar that completes text inline, and WebKit pages.
@MainActor
final class BrowserLikeFieldTests: XCTestCase {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200),
                                  styleMask: [.titled], backing: .buffered, defer: false)

    private func events(for text: String) -> [CGEvent] {
        text.map { ch in
            let code = ch == "⌫" ? kVK_Delete : ch == " " ? kVK_Space : 0
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)!
            event.flags = []
            if ch != "⌫" { event.keyboardSetUnicodeString(stringLength: 1, unicodeString: Array(String(ch).utf16)) }
            return event
        }
    }

    private func nsEvent(_ event: CGEvent) -> NSEvent? {
        guard let source = NSEvent(cgEvent: event) else { return nil }
        return NSEvent.keyEvent(
            with: source.type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: source.characters ?? "",
            charactersIgnoringModifiers: source.charactersIgnoringModifiers ?? "", isARepeat: false,
            keyCode: source.keyCode)
    }

    // MARK: - Address bar

    /// Types into a text field that appends the rest of a matching suggestion and selects it.
    /// Returns what the user has typed, without the selected suggestion.
    private func typeInAddressBar(_ text: String, clearing: SuggestionClearing, ignoresSpaces: Bool = false) -> String {
        let suggestions = ["tieenphong.vn", "tiêu dùng", "tiếng việt nam", "vietnamnet.vn", "việt nam", "google.com", "Calendar"]
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 400, height: 24))
        window.contentView!.addSubview(field)
        window.makeFirstResponder(field)
        let editor = field.currentEditor() as! NSTextView

        let processor = KeyProcessor()
        processor.suggestionClearing = {
            // As FocusInspector does when the field reports its selection.
            clearing == .extraDelete && editor.selectedRange().length == 0 ? .forwardDelete : clearing
        }
        let deliver: (CGEvent) -> Void = { event in
            guard event.type == .keyDown, let key = self.nsEvent(event) else { return }
            editor.keyDown(with: key)
            guard ![kVK_Delete, kVK_ForwardDelete].contains(Int(key.keyCode)), editor.selectedRange().length == 0 else { return }
            let typed = ignoresSpaces ? editor.string.trimmingCharacters(in: .whitespaces) : editor.string
            if let match = suggestions.first(where: { $0.hasPrefix(typed) && $0 != typed }) {
                let start = editor.string.utf16.count
                editor.insertText(String(match.dropFirst(typed.count)), replacementRange: NSRange(location: start, length: 0))
                editor.setSelectedRange(NSRange(location: start, length: match.utf16.count - typed.utf16.count))
            }
        }
        for event in events(for: text) where processor.process(event, post: deliver) { deliver(event) }
        let result = (editor.string as NSString).substring(to: editor.selectedRange().location)
        field.removeFromSuperview()
        return result
    }

    func testAddressBarWithInlineSuggestions() {
        XCTAssertEqual(typeInAddressBar("tieengs vieetj", clearing: .placeholder), "tiếng việt")
        XCTAssertEqual(typeInAddressBar("vieetj nam", clearing: .placeholder), "việt nam")
        XCTAssertEqual(typeInAddressBar("google.com", clearing: .placeholder), "google.com")
        XCTAssertEqual(typeInAddressBar("Carm own", clearing: .placeholder), "Cảm ơn")
    }

    /// Shows that the field above really reproduces the problem.
    func testInlineSuggestionsBreakTypingWithoutTheGuard() {
        XCTAssertNotEqual(typeInAddressBar("tieengs vieetj", clearing: .notNeeded), "tiếng việt")
        XCTAssertEqual(typeInAddressBar("Carm own", clearing: .notNeeded), "Caảm ơn")
    }

    func testSearchFieldThatIgnoresSpaces() {
        // The bug reported on macOS 27.3: the suggestion returns after the placeholder.
        XCTAssertEqual(typeInAddressBar("Carm own", clearing: .placeholder, ignoresSpaces: true), "Caảm ơn")
        for clearing in [SuggestionClearing.extraDelete, .forwardDelete] {
            for (keys, text) in [("Carm own", "Cảm ơn"), ("Camr own", "Cảm ơn"), ("tieengs vieetj nam", "tiếng việt nam"),
                                 ("google calendar", "google calendar")] {
                XCTAssertEqual(typeInAddressBar(keys, clearing: clearing, ignoresSpaces: true), text, "\(clearing)")
            }
        }
    }

    // MARK: - WebKit

    private func typeInWebKit(_ html: String, _ text: String, clearing: SuggestionClearing) async throws -> String {
        let web = WKWebView(frame: window.contentView!.bounds)
        window.contentView!.addSubview(web)
        defer { web.removeFromSuperview() }
        web.loadHTMLString(html, baseURL: nil)
        while web.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        window.makeFirstResponder(web)
        _ = try await web.evaluateJavaScript("document.getElementById('f').focus(); 1")

        let processor = KeyProcessor()
        processor.suggestionClearing = { clearing }
        let deliver: (CGEvent) -> Void = { event in
            guard let key = self.nsEvent(event) else { return }
            if key.type == .keyDown { web.keyDown(with: key) } else { web.keyUp(with: key) }
        }
        for event in events(for: text) where processor.process(event, post: deliver) { deliver(event) }

        let read = "(e => e.value ?? e.textContent)(document.getElementById('f'))"
        var last = "", stable = 0
        for _ in 0..<100 where stable < 10 {
            try await Task.sleep(for: .milliseconds(30))
            let now = try await web.evaluateJavaScript(read) as? String ?? ""
            stable = now == last && !now.isEmpty ? stable + 1 : 0
            last = now
        }
        return last.replacingOccurrences(of: "\u{A0}", with: " ")
    }

    func testWebKitFields() async throws {
        for html in ["<input id=f>", "<textarea id=f></textarea>", "<div id=f contenteditable></div>"] {
            for clearing in [SuggestionClearing.notNeeded, .placeholder, .forwardDelete] {
                let result = try await typeInWebKit(html, "tieengs vieetj google ddepj⌫", clearing: clearing)
                XCTAssertEqual(result, "tiếng việt google đẹ", "\(html), \(clearing)")
            }
        }
    }
}
