import AppKit
import TelexKeyKit

final class Permission: ObservableObject {
    @Published private(set) var granted = AccessibilityTrust.isGranted

    /// The section's name in System Settings depends on the macOS version.
    static var sectionName: String {
        if #available(macOS 27.3, *) { return "System & App Protection Override" }
        if #available(macOS 27, *) { return "Device Control and Data Access" }
        return "Accessibility"
    }

    func refresh() {
        let now = AccessibilityTrust.isGranted
        if now != granted { granted = now }
    }

    /// Shows the system prompt if the permission is missing.
    func request() {
        AccessibilityTrust.request()
    }

    func openSystemSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}
