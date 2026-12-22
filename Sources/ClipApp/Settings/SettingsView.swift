import AppKit
import ClipCore
import Combine
import SwiftUI

struct SettingsView: View {
    @ObservedObject var environment: AppEnvironment

    var body: some View {
        TabView {
            GeneralSettings(environment: environment)
                .tabItem { Label(String(localized: "General"), systemImage: "gearshape") }
            HistorySettings(environment: environment)
                .tabItem { Label(String(localized: "History"), systemImage: "clock") }
            PrivacySettings(environment: environment)
                .tabItem { Label(String(localized: "Privacy"), systemImage: "hand.raised") }
        }
        .frame(width: 520, height: 420)
    }
}

/// A binding that saves through AppEnvironment.apply.
@MainActor
private func preferenceBinding<Value>(_ environment: AppEnvironment, _ keyPath: WritableKeyPath<ClipPreferences, Value>) -> Binding<Value> {
    Binding(
        get: { environment.current[keyPath: keyPath] },
        set: { value in
            var updated = environment.current
            updated[keyPath: keyPath] = value
            environment.apply(updated)
        }
    )
}

private struct GeneralSettings: View {
    @ObservedObject var environment: AppEnvironment
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError = false
    @State private var trusted = AccessibilityPermission.isTrustedForAllApps
    @State private var trustedForSome = AccessibilityPermission.isTrustedForAnyApp
    @State private var pasteboardDenied = PasteboardAccess.isDenied
    private let permissionTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var opacity: Binding<Double> {
        Binding(
            get: { Double(environment.current.backgroundOpacity) },
            set: { value in
                var preferences = environment.current
                preferences.backgroundOpacity = Int(value.rounded())
                environment.apply(preferences)
            }
        )
    }

    var body: some View {
        Form {
            if pasteboardDenied {
                Section {
                    HStack {
                        Text("Clip can't see what you copy: macOS is set to deny it access to the clipboard.")
                            .font(.callout)
                            .foregroundStyle(.red)
                        Spacer()
                        Button(String(localized: "Open System Settings")) { PasteboardAccess.openSystemSettings() }
                    }
                }
            }
            Section {
                LabeledContent(String(localized: "Shortcut")) {
                    HotKeyRecorder(environment: environment)
                }
                if environment.hotKeyStatus == .taken {
                    Text("This shortcut is used by another app.")
                        .font(.callout)
                        .foregroundStyle(.red)
                }
                Toggle(String(localized: "Launch at login"), isOn: Binding(
                    get: { launchAtLogin },
                    set: { enabled in
                        do {
                            try LaunchAtLogin.set(enabled)
                            launchError = false
                        } catch {
                            launchError = true
                        }
                        launchAtLogin = LaunchAtLogin.isEnabled
                    }
                ))
                if launchError {
                    Text("Launch at login could not be changed.")
                        .font(.callout)
                        .foregroundStyle(.red)
                }
                Toggle(String(localized: "Show menu bar icon"), isOn: preferenceBinding(environment, \.showMenuBarIcon))
                if !environment.current.showMenuBarIcon {
                    Text("When hidden, open Clip again to reach Settings.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Section(String(localized: "Appearance")) {
                Picker(String(localized: "Theme"), selection: preferenceBinding(environment, \.theme)) {
                    ForEach(ThemeID.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                LabeledContent(String(localized: "Background opacity")) {
                    HStack {
                        Slider(value: opacity, in: 40...100, step: 5)
                            .frame(width: 180)
                        Text((Double(environment.current.backgroundOpacity) / 100)
                            .formatted(.percent.precision(.fractionLength(0))))
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }
            #if !CLIP_APP_STORE
            Section {
                Toggle(String(localized: "Paste automatically"), isOn: preferenceBinding(environment, \.autoPaste))
                HStack {
                    Text(trusted
                         ? String(localized: "Clip is allowed to paste.")
                         : trustedForSome
                         ? String(localized: "Clip can paste into the apps you allowed. In others it copies the item.")
                         : String(localized: "Clip isn't allowed to paste yet. It copies the item and you press ⌘V."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !trusted {
                        Button(String(localized: "Open System Settings")) {
                            AccessibilityPermission.prompt()
                            AccessibilityPermission.openSystemSettings()
                        }
                    }
                }
            }
            #endif
            Section {
                HStack {
                    Text("Clip \(Bundle.main.appVersion)")
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let repository = Bundle.main.releasesURL?.deletingLastPathComponent() {
                        Link("GitHub", destination: repository)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(permissionTimer) { _ in
            trusted = AccessibilityPermission.isTrustedForAllApps
            trustedForSome = AccessibilityPermission.isTrustedForAnyApp
            pasteboardDenied = PasteboardAccess.isDenied
            launchAtLogin = LaunchAtLogin.isEnabled
        }
    }
}

private struct HistorySettings: View {
    @ObservedObject var environment: AppEnvironment
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section {
                Picker(String(localized: "Keep history for"), selection: preferenceBinding(environment, \.retentionDays)) {
                    ForEach(ClipPreferences.retentionChoices, id: \.self) { days in
                        Text(Self.title(forDays: days)).tag(days)
                    }
                }
                Picker(String(localized: "Maximum items"), selection: preferenceBinding(environment, \.maxItems)) {
                    ForEach(ClipPreferences.maxItemChoices, id: \.self) { count in
                        Text(count.formatted()).tag(count)
                    }
                }
                Text("Pinned items are not counted.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section {
                Button(String(localized: "Clear History…")) { confirmClear = true }
            }
        }
        .formStyle(.grouped)
        .alert(String(localized: "Clear all unpinned items?"), isPresented: $confirmClear) {
            Button(String(localized: "Clear"), role: .destructive) {
                Task { await environment.clearHistory() }
            }
            Button(String(localized: "Cancel"), role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
    }

    static func title(forDays days: Int) -> String {
        switch days {
        case 1: String(localized: "1 day")
        case 365: String(localized: "1 year")
        default: String(localized: "\(days) days")
        }
    }
}

private struct PrivacySettings: View {
    @ObservedObject var environment: AppEnvironment

    var body: some View {
        Form {
            Section {
                ExcludedAppsView(environment: environment)
            } header: {
                Text("Ignored apps")
            } footer: {
                Text("Password managers that mark their copies as private are always ignored.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
