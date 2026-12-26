import Combine
import Foundation

public final class AppSettings: ObservableObject {
    private let defaults: UserDefaults

    @Published public var vietnamese: Bool { didSet { defaults.set(vietnamese, forKey: "vietnamese") } }
    @Published public var shortcut: ToggleShortcut { didSet { defaults.set(shortcut.rawValue, forKey: "shortcut") } }
    @Published public var excludedApps: Set<String> {
        didSet { defaults.set(excludedApps.sorted(), forKey: "excludedApps") }
    }
    @Published public var typing: TypingOptions {
        didSet {
            defaults.set(typing.freeMarking, forKey: "freeMarking")
            defaults.set(typing.modernTone, forKey: "modernTone")
            defaults.set(typing.restoreEnglish, forKey: "restoreEnglish")
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func flag(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }

        vietnamese = flag("vietnamese", true)
        shortcut = defaults.string(forKey: "shortcut").flatMap(ToggleShortcut.init) ?? .optionZ
        excludedApps = Set(defaults.stringArray(forKey: "excludedApps") ?? [])
        var options = TypingOptions()
        options.freeMarking = flag("freeMarking", options.freeMarking)
        options.modernTone = flag("modernTone", options.modernTone)
        options.restoreEnglish = flag("restoreEnglish", options.restoreEnglish)
        typing = options
    }

    /// True once, for a release build that runs from an Applications folder. Later launches keep the
    /// user's choice. A copy opened from the DMG must not count: its login item would break on eject.
    public func shouldTurnOnOpenAtLogin(isRelease: Bool, bundlePath: String) -> Bool {
        let folder = (bundlePath as NSString).deletingLastPathComponent
        guard isRelease, folder == "/Applications" || folder == NSHomeDirectory() + "/Applications",
              !defaults.bool(forKey: "openAtLoginDefaultApplied") else { return false }
        defaults.set(true, forKey: "openAtLoginDefaultApplied")
        return true
    }

    public func isEnabled(for bundleID: String?) -> Bool {
        vietnamese && !(bundleID.map(excludedApps.contains) ?? false)
    }

    public func toggleExclusion(of bundleID: String) {
        if excludedApps.remove(bundleID) == nil { excludedApps.insert(bundleID) }
    }
}
