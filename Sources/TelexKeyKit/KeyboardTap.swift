import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// The system-wide event tap. Runs on the main run loop.
public final class KeyboardTap {
    public let processor = KeyProcessor()
    /// Supplied by the app: is Vietnamese on for this bundle identifier?
    public var isEnabled: (String?) -> Bool = { _ in true }
    public private(set) var isRunning = false

    private let focus = FocusInspector()
    private var port: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var frontmostBundleID: String?
    private var usesPlainLayout = true
    private var lastKeyDown: CGEventTimestamp = 0

    public init() {
        processor.isActive = { [unowned self] in usesPlainLayout && isEnabled(frontmostBundleID) }
        processor.suggestionClearing = { [unowned self] in
            focus.suggestionClearing(frontmostBundleID: frontmostBundleID)
        }

        frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.frontmostBundleID = app?.bundleIdentifier
            self?.forgetText()
        }

        refreshLayout()
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main
        ) { [weak self] _ in self?.refreshLayout() }
    }

    /// Fails (returns false) without the Accessibility permission.
    @discardableResult
    public func start() -> Bool {
        if isRunning { return true }
        let types: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard AccessibilityTrust.isGranted, let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { proxy, type, event, context in
                let tap = Unmanaged<KeyboardTap>.fromOpaque(context!).takeUnretainedValue()
                return tap.receive(proxy, type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }

        self.port = port
        runLoopSource = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        isRunning = true
        return true
    }

    public func stop() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CFMachPortInvalidate(port)
        self.port = nil
        runLoopSource = nil
        isRunning = false
        forgetText()
    }

    public func forgetText() {
        processor.session.reset()
        focus.invalidate()
    }

    private func receive(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .keyDown:
            // Focus can also move without a key or click that we see, but not in the middle of fast typing.
            if event.timestamp &- lastKeyDown > 700_000_000 { focus.invalidate() }
            lastKeyDown = event.timestamp
            // tapPostEvent places our events before the original one, so order is preserved.
            let pass = processor.process(event) { $0.tapPostEvent(proxy) }
            if Self.mayChangeField(event) { focus.invalidate() }
            return pass
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            forgetText()
            // Re-enabling after the permission was withdrawn could block the keyboard.
            if AccessibilityTrust.isGranted, let port { CGEvent.tapEnable(tap: port, enable: true) } else { stop() }
            return true
        default:
            forgetText()
            return true
        }
    }

    private static func mayChangeField(_ event: CGEvent) -> Bool {
        if !event.flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]) { return true }
        return [kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab, kVK_Escape]
            .contains(Int(event.getIntegerValueField(.keyboardEventKeycode)))
    }

    /// Other input methods (Pinyin, Kotoeri, Apple's own Telex) compose text themselves.
    private func refreshLayout() {
        forgetText()
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyInputSourceType) else {
            usesPlainLayout = true
            return
        }
        let type = Unmanaged<CFString>.fromOpaque(property).takeUnretainedValue()
        usesPlainLayout = CFEqual(type, kTISTypeKeyboardLayout)
    }
}
