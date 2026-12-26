import ApplicationServices

public enum AccessibilityTrust {
    /// Whether this process may observe and control every app, which a system-wide event tap requires.
    /// From macOS 27.3, `AXIsProcessTrusted` is also true when only some apps were chosen.
    public static var isGranted: Bool { check(prompt: false) }

    /// Shows the system prompt if the permission is missing.
    public static func request() { _ = check(prompt: true) }

    private static func check(prompt: Bool) -> Bool {
        var options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = kAXTrustedCheckTargetAllApplications as String
        }
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
}
