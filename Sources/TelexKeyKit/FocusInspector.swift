import AppKit
import ApplicationServices
import os

/// Decides whether the focused field may show inline suggestions (address bars and Spotlight).
public final class FocusInspector {
    private static let browsers: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary", "org.chromium.Chromium",
        "com.microsoft.edgemac", "com.brave.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
        "company.thebrowser.Browser", "company.thebrowser.dia", "com.coccoc.Coccoc",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "app.zen-browser.zen",
    ]
    private static let callTimeout: Float = 0.03
    private static let walkLimitNs: UInt64 = 60_000_000

    /// Owners of the ⌘Space search panel: Spotlight, and from macOS 26.4 "Campo", shown as Siri.
    static func isSystemSearch(_ bundleID: String?) -> Bool {
        ["com.apple.Spotlight", "com.apple.campo", "com.apple.CampoRemoteService", "com.apple.Siri"].contains(bundleID)
    }

    /// Whether the search panel is on screen. Its text field lives in a remote view, so the
    /// focused element alone may name another process.
    public static func isSearchPanelVisible() -> Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        return windows.contains { window in
            // Skip ordinary windows, and the menu bar icon, which is narrow.
            guard let layer = window[kCGWindowLayer as String] as? Int, layer > 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let width = bounds["Width"] as? Double, width >= 300,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t else { return false }
            return isSystemSearch(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier)
        }
    }

    private enum Field { case ordinary, addressBar, systemSearch }

    private static let log = Logger(subsystem: "com.latenightcoders.TelexKey", category: "search")

    private var cached: Field?

    public init() {}

    /// Call when the caret may have moved to another field.
    public func invalidate() { cached = nil }

    public func suggestionClearing(frontmostBundleID: String?) -> SuggestionClearing {
        let field = cached ?? inspect(frontmostBundleID)
        cached = field
        switch field {
        case .ordinary: return .notNeeded
        case .addressBar: return .placeholder
        case .systemSearch:
            let caret = readCaret()
            if UserDefaults.standard.bool(forKey: "diagnostics") { logSearchEdit(caret) }
            guard let caret else { return .forwardDelete }
            if caret.selected > 0 { return .extraDelete }
            return caret.after > 0 ? .notNeeded : .forwardDelete
        }
    }

    /// Logs lengths only, never the text, right before an edit and shortly after it.
    private func logSearchEdit(_ caret: Caret?) {
        func describe(_ c: Caret?) -> String { c.map { "before=\($0.before) selected=\($0.selected) after=\($0.after)" } ?? "unreadable" }
        Self.log.notice("edit: \(describe(caret), privacy: .public)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            Self.log.notice("  result: \(describe(self?.readCaret()), privacy: .public)")
        }
    }

    /// Lengths of the text before the selection, in it and after it.
    private typealias Caret = (before: Int, selected: Int, after: Int)

    private func readCaret() -> Caret? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, Self.callTimeout)
        guard let field = element(system, kAXFocusedUIElementAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(field, Self.callTimeout)
        var rangeValue: CFTypeRef?, countValue: CFTypeRef?
        var range = CFRange()
        guard AXUIElementCopyAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, &rangeValue) == .success,
              let rangeValue, CFGetTypeID(rangeValue) == AXValueGetTypeID(),
              AXValueGetValue(rangeValue as! AXValue, .cfRange, &range),
              AXUIElementCopyAttributeValue(field, kAXNumberOfCharactersAttribute as CFString, &countValue) == .success,
              let count = countValue as? Int else { return nil }
        return (range.location, range.length, max(0, count - range.location - range.length))
    }

    private func inspect(_ bundleID: String?) -> Field {
        // Asking our own process would wait on the thread that is asking.
        if bundleID == Bundle.main.bundleIdentifier { return .ordinary }
        if Self.isSearchPanelVisible() { return .systemSearch }
        let isBrowser = bundleID.map(Self.browsers.contains) ?? false

        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, Self.callTimeout)
        guard let focused = element(system, kAXFocusedUIElementAttribute) else { return isBrowser ? .addressBar : .ordinary }

        var pid: pid_t = 0
        AXUIElementGetPid(focused, &pid)
        // The search panel does not become the frontmost app, so look at who owns the field.
        if Self.isSystemSearch(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier) { return .systemSearch }
        guard isBrowser else { return .ordinary }

        // Inside a web page there is an AXWebArea above the field; above an address bar there is none.
        let start = DispatchTime.now().uptimeNanoseconds
        var current: AXUIElement? = focused
        while let node = current, DispatchTime.now().uptimeNanoseconds - start < Self.walkLimitNs {
            AXUIElementSetMessagingTimeout(node, Self.callTimeout)
            var role: CFTypeRef?
            AXUIElementCopyAttributeValue(node, kAXRoleAttribute as CFString, &role)
            if role as? String == "AXWebArea" { return .ordinary }
            current = element(node, kAXParentAttribute)
        }
        return .addressBar
    }

    private func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }
}
