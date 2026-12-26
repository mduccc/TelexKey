import AppKit
import Combine
import ServiceManagement
import SwiftUI
import TelexKeyKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private let permission = Permission()
    private let tap = KeyboardTap()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var subscriptions: Set<AnyCancellable> = []
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        tap.isEnabled = { [settings] in settings.isEnabled(for: $0) }
        tap.processor.onToggle = { [settings] in settings.vietnamese.toggle() }
        settings.$typing.sink { [tap] in tap.processor.session.options = $0 }.store(in: &subscriptions)
        settings.$shortcut.sink { [tap] in tap.processor.shortcut = $0 }.store(in: &subscriptions)
        settings.$vietnamese.sink { [weak self] on in self?.showState(vietnamese: on) }.store(in: &subscriptions)
        tap.processor.session.prewarm()

        // scripts/build-dmg.sh sets this key; development builds stay off.
        let isRelease = Bundle.main.object(forInfoDictionaryKey: "TelexKeyRelease") as? Bool ?? false
        if settings.shouldTurnOnOpenAtLogin(isRelease: isRelease, bundlePath: Bundle.main.bundlePath) {
            try? SMAppService.mainApp.register()
        }

        permission.request()
        syncPermission()
        // macOS sends no notification when the permission is granted or withdrawn.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.syncPermission()
        }
        if !permission.granted { openSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    private func syncPermission() {
        permission.refresh()
        if permission.granted { tap.start() } else { tap.stop() }
        showState(vietnamese: settings.vietnamese)
    }

    private func showState(vietnamese: Bool) {
        let title = !tap.isRunning ? "⚠︎" : vietnamese ? "VI" : "EN"
        if statusItem.button?.title != title { statusItem.button?.title = title }
        statusItem.button?.setAccessibilityLabel(
            !tap.isRunning ? "TelexKey: permission required" : vietnamese ? "TelexKey: Vietnamese" : "TelexKey: English")
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !permission.granted {
            add("Grant Permission…", #selector(grantPermission), to: menu)
            menu.addItem(.separator())
        }
        let suffix = settings.shortcut == .none ? "" : "  (\(settings.shortcut.title))"
        add("Vietnamese" + suffix, #selector(toggleVietnamese), to: menu).state = settings.vietnamese ? .on : .off

        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
           id != Bundle.main.bundleIdentifier {
            let item = add("Turn Off in \(app.localizedName ?? id)", #selector(toggleCurrentApp), to: menu)
            item.representedObject = id
            item.state = settings.excludedApps.contains(id) ? .on : .off
        }
        menu.addItem(.separator())
        add("Settings…", #selector(openSettings), to: menu)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit TelexKey", action: #selector(NSApplication.terminate), keyEquivalent: ""))
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func toggleVietnamese() { settings.vietnamese.toggle() }

    @objc private func toggleCurrentApp(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { settings.toggleExclusion(of: id) }
    }

    @objc private func grantPermission() { permission.openSystemSettings() }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(settings: settings, permission: permission)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "TelexKey Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
