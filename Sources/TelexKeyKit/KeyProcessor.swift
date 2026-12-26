import Carbon.HIToolbox
import CoreGraphics

/// Turns key-down events into edits. Holds no reference to the event tap, so tests can drive it.
public final class KeyProcessor {
    public var session = TypingSession()
    public var shortcut = ToggleShortcut.optionZ
    /// Vietnamese is on, for this app and this keyboard layout.
    public var isActive: () -> Bool = { true }
    public var suggestionClearing: () -> SuggestionClearing = { .notNeeded }
    public var onToggle: () -> Void = {}

    private let keys = SyntheticKeys()

    public init() {}

    /// Returns whether the original event should reach the app. `post` receives the events that go before it.
    public func process(_ event: CGEvent, post: (CGEvent) -> Void) -> Bool {
        if SyntheticKeys.isOwn(event) { return true }

        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        if shortcut.matches(keyCode: keyCode, flags: event.flags) {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                session.reset()
                onToggle()
            }
            return false
        }
        guard isActive() else {
            session.reset()
            return true
        }

        let outcome = session.handle(Self.key(for: event, keyCode: keyCode))
        if outcome.hasEdit {
            keys.events(for: outcome, clearing: suggestionClearing()).forEach(post)
        }
        return outcome.passKey
    }

    static func key(for event: CGEvent, keyCode: Int) -> TypingSession.Key {
        if !event.flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]) { return .navigation }
        switch keyCode {
        case kVK_Delete: return .delete
        case kVK_Return, kVK_ANSI_KeypadEnter: return .returnKey
        case kVK_Tab, kVK_Escape: return .terminator
        default: break
        }

        var length = 0
        var units = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        let text = String(decoding: units.prefix(length), as: UTF16.self)
        // Arrows, Home, F-keys and similar carry control or private-use characters.
        guard text.count == 1, let ch = text.first, let scalar = ch.unicodeScalars.first,
              scalar.value >= 0x20, scalar.value != 0x7F, !(0xF700...0xF8FF).contains(scalar.value)
        else { return .navigation }
        return .character(ch)
    }
}
