import AppKit
import ClipCore
import SwiftUI
import UniformTypeIdentifiers

/// Apps whose copies are never stored.
struct ExcludedAppsView: View {
    @ObservedObject var environment: AppEnvironment
    @State private var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            List(environment.current.excludedBundleIDs, id: \.self, selection: $selection) { bundleID in
                HStack(spacing: 8) {
                    if let icon = Self.icon(for: bundleID) {
                        Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                    }
                    Text(Self.name(for: bundleID))
                }
            }
            .frame(minHeight: 170)
            HStack(spacing: 2) {
                Button(action: addApps) { Image(systemName: "plus") }
                    .accessibilityLabel(Text("Add"))
                Button(action: removeSelected) { Image(systemName: "minus") }
                    .accessibilityLabel(Text("Remove"))
                    .disabled(selection == nil)
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(.top, 6)
        }
    }

    private func addApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        var updated = environment.current
        for url in panel.urls {
            if let bundleID = Bundle(url: url)?.bundleIdentifier {
                updated = updated.excludingApp(bundleID)
            }
        }
        environment.apply(updated)
    }

    private func removeSelected() {
        guard let selection else { return }
        var updated = environment.current
        updated.excludedBundleIDs.removeAll { $0 == selection }
        environment.apply(updated)
        self.selection = nil
    }

    private static func appURL(for bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    static func name(for bundleID: String) -> String {
        guard let url = appURL(for: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    static func icon(for bundleID: String) -> NSImage? {
        appURL(for: bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}
