import TelexCore

public struct TypingOptions: Equatable {
    /// Accept marks typed after later consonants: "tiengse" as well as "tieengs".
    public var freeMarking = true
    /// "hoà" instead of "hòa".
    public var modernTone = false
    /// Give back the raw keys when a word is not a Vietnamese syllable.
    public var restoreEnglish = true

    public init() {}
}

/// What to do with one key press: edit the text before the caret, then let the key through or not.
public struct KeyOutcome: Equatable {
    public var backspaces = 0
    public var insert = ""
    public var passKey: Bool

    public static let pass = KeyOutcome(passKey: true)
    public static let consume = KeyOutcome(passKey: false)

    public var hasEdit: Bool { backspaces > 0 || !insert.isEmpty }
}

/// The word being typed. Independent of macOS events, so it can be tested on plain text.
public struct TypingSession {
    public enum Key: Equatable {
        case character(Character)
        case delete
        case returnKey
        /// Tab and Escape: end the word without leaving a character that Delete could remove.
        case terminator
        /// Caret movement, shortcuts, clicks: the text before the caret is no longer known.
        case navigation
    }

    private var engine = TelexEngine()

    /// Telex only: `vniMode` of the engine is never enabled.
    public var options: TypingOptions {
        didSet { if options != oldValue { applyOptions() } }
    }

    public init(options: TypingOptions = TypingOptions()) {
        self.options = options
        applyOptions()
    }

    private mutating func applyOptions() {
        engine.reset()
        engine.freeMarking = options.freeMarking
        engine.modernTone = options.modernTone
        engine.liveSpellCheck = true
        engine.eagerEnglishRestore = options.restoreEnglish
        engine.contextualEnglish = options.restoreEnglish
        engine.collisionPrefersVietnamese = true
        engine.teencode = false
    }

    /// Builds the lookup tables so that the first key press is not slowed down.
    public func prewarm() { engine.prewarm() }

    public mutating func reset() {
        engine.reset()
        engine.resetContext()
    }

    public mutating func handle(_ key: Key) -> KeyOutcome {
        switch key {
        case .character(let ch) where ch.isASCII && ch.isLetter:
            return outcome(of: engine.feed(ch), otherwise: .pass)

        case .character(let ch):
            let result = commit(before: ch)
            engine.noteBoundaryCharacter(ch)
            return result

        case .delete:
            if engine.isEmpty {
                // Deleting the space after a word makes that word editable again.
                if engine.reopenLastCommit() == nil { engine.resetContext() }
                return .pass
            }
            let result = outcome(of: engine.backspace(), otherwise: .pass)
            // A plain one-character deletion is best left to the real key.
            return result.backspaces == 1 && result.insert.isEmpty ? .pass : result

        case .returnKey:
            let result = commit(before: "\n")
            reset()
            return result

        case .terminator:
            let result = commit(before: nil)
            engine.forgetLastCommit()
            return result

        case .navigation:
            reset()
            return .pass
        }
    }

    private mutating func commit(before boundary: Character?) -> KeyOutcome {
        var result = outcome(
            of: engine.commitBoundary(autoRestore: options.restoreEnglish, boundary: boundary),
            otherwise: .pass)
        result.passKey = true
        return result
    }

    private func outcome(of action: TelexAction, otherwise: KeyOutcome) -> KeyOutcome {
        guard case let .replace(backspaces, insert) = action else { return otherwise }
        return KeyOutcome(backspaces: backspaces, insert: insert, passKey: false)
    }
}
