import Carbon.HIToolbox
import CoreGraphics

/// An inline suggestion is selected after the caret, so the first Delete would remove only the
/// suggestion and leave one character too many. These are the ways to remove it beforehand.
public enum SuggestionClearing {
    case notNeeded
    /// Type a placeholder over the suggestion, then delete it with one extra Delete. For address bars;
    /// harmless when there is no suggestion. (Technique used by OpenKey and VietTelex.)
    case placeholder
    /// The field reports a selected suggestion: one extra Delete removes it.
    case extraDelete
    /// Delete the suggestion itself, if there is one. For ⌘Space search, which ignores spaces and would offer the
    /// suggestion again after a placeholder. Only correct when no typed text follows the caret.
    case forwardDelete
}

/// Creates the key events that rewrite the text before the caret.
public struct SyntheticKeys {
    /// Marks our own events, so that they are never processed as typing.
    static let stamp: Int64 = 0x54_4C_58_4B

    private let source = CGEventSource(stateID: .privateState)

    public init() {}

    public static func isOwn(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == stamp
    }

    public func events(for outcome: KeyOutcome, clearing suggestion: SuggestionClearing) -> [CGEvent] {
        var events: [CGEvent] = []
        var deletions = outcome.backspaces
        if deletions > 0, !outcome.insert.isEmpty {
            switch suggestion {
            case .notNeeded: break
            case .placeholder:
                events += press(text: "\u{202F}")
                deletions += 1
            case .extraDelete:
                deletions += 1
            case .forwardDelete:
                events += press(key: CGKeyCode(kVK_ForwardDelete))
            }
        }
        for _ in 0..<deletions { events += press(key: CGKeyCode(kVK_Delete)) }
        // One event per character: Chromium may reorder longer strings against the next key.
        for ch in outcome.insert { events += press(text: String(ch)) }
        return events
    }

    private func press(key: CGKeyCode = 0, text: String? = nil) -> [CGEvent] {
        [true, false].compactMap { down in
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { return nil }
            event.flags = []
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.setIntegerValueField(.eventSourceUserData, value: Self.stamp)
            return event
        }
    }
}
