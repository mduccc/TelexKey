import AppKit
import ServiceManagement
import SwiftUI
import TelexKeyKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var permission: Permission
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            if !permission.granted {
                Section {
                    Text("TelexKey needs permission to read and rewrite what you type. Turn it on under Privacy & Security → \(Permission.sectionName).")
                    if #available(macOS 27.3, *) {
                        Text("Choose “Override System Protections”. “Choose Apps” is not enough for a keyboard app.")
                    }
                    Button("Open System Settings") { permission.openSystemSettings() }
                }
            }
            Section("Typing") {
                Toggle("Vietnamese", isOn: $settings.vietnamese)
                Picker("Switch language with", selection: $settings.shortcut) {
                    ForEach(ToggleShortcut.allCases) { Text($0.title).tag($0) }
                }
                Toggle(isOn: $settings.typing.freeMarking) {
                    Text("Marks at the end of a word")
                    Text("Both “trawng” and “trangw” give “trăng”.")
                }
                Toggle(isOn: $settings.typing.restoreEnglish) {
                    Text("Restore English words")
                    Text("“google” stays “google”.")
                }
                Picker("Tone placement", selection: $settings.typing.modernTone) {
                    Text("hòa, thúy").tag(false)
                    Text("hoà, thuý").tag(true)
                }
            }
            Section("Turned off in these apps") {
                ForEach(settings.excludedApps.sorted(), id: \.self) { id in
                    HStack {
                        Text(Self.name(of: id))
                        Spacer()
                        Button("Remove") { settings.excludedApps.remove(id) }
                    }
                }
                Button("Add App…", action: addApp)
            }
            Section {
                Toggle("Open at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                if let loginError { Text(loginError).foregroundStyle(.red) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 560)
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        settings.excludedApps.insert(id)
    }

    private static func name(of bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path)
    }
}
