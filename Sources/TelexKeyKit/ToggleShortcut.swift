import Carbon.HIToolbox
import CoreGraphics

public enum ToggleShortcut: String, CaseIterable, Identifiable {
    case optionZ, controlShiftSpace, controlShiftV, none

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .optionZ: "⌥Z"
        case .controlShiftSpace: "⌃⇧Space"
        case .controlShiftV: "⌃⇧V"
        case .none: "None"
        }
    }

    static let modifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]

    public func matches(keyCode: Int, flags: CGEventFlags) -> Bool {
        let held = flags.intersection(Self.modifiers)
        switch self {
        case .optionZ: return keyCode == kVK_ANSI_Z && held == .maskAlternate
        case .controlShiftSpace: return keyCode == kVK_Space && held == [.maskControl, .maskShift]
        case .controlShiftV: return keyCode == kVK_ANSI_V && held == [.maskControl, .maskShift]
        case .none: return false
        }
    }
}
