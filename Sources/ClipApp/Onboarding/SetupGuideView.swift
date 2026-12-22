import Combine
import SwiftUI

struct SetupGuideView: View {
    @ObservedObject var guide: SetupGuide
    let shortcut: String
    var onOpenSettings: () -> Void
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if guide.steps.count > 1, let index = guide.steps.firstIndex(of: guide.step) {
                        Text("Step \(index + 1) of \(guide.steps.count)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Text(title)
                        .font(.title2.weight(.semibold))
                }
            }
            .padding(.bottom, 18)

            Group {
                switch guide.step {
                case .shortcut: shortcutStep
                case .permission: permissionStep
                case .ready: readyStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack {
                if !guide.isFirstStep {
                    Button(String(localized: "Back")) { guide.back() }
                }
                Spacer()
                if !guide.isStepDone {
                    Button(guide.target == nil ? String(localized: "Skip") : String(localized: "Not Now")) { guide.skip() }
                }
                Button(guide.isLastStep ? String(localized: "Done") : String(localized: "Next")) { guide.next() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!guide.isStepDone)
            }
        }
        .padding(24)
        .frame(width: 480, height: 480)
        .onReceive(timer) { _ in guide.refresh() }
    }

    private var title: String {
        switch guide.step {
        case .shortcut: String(localized: "Open your history")
        case .permission:
            guide.target.map { String(localized: "Let Clip paste into \($0.name)") } ?? String(localized: "Let Clip paste for you")
        case .ready: String(localized: "Clip is ready")
        }
    }

    private var shortcutStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Clip keeps what you copy: text, images, files and links. Press this shortcut in any app to see it.")
            Text(shortcut)
                .font(.system(size: 34, weight: .medium, design: .rounded))
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary))
                .frame(maxWidth: .infinity)
            StatusLine(isDone: guide.hasOpenedHistory,
                       waiting: String(localized: "Try it now: press \(shortcut). Esc closes the history."),
                       done: String(localized: "That's it. Your history opens like this in every app."))
        }
    }

    private var permissionStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("With your permission, Return pastes right away: Clip presses ⌘V for you and does nothing else with it. The warning macOS shows is the same for every such app.")
            Button(String(localized: "Open System Settings"), action: onOpenSettings)
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(guide.style.instructions(target: guide.target?.name).enumerated()), id: \.offset) { index, line in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.callout.weight(.semibold).monospacedDigit())
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(.quaternary))
                        Text(line)
                    }
                }
            }
            if guide.style == .protectionOverride {
                Text("To allow every app at once, click Override System Protections instead of Choose Apps. That gives Clip wider access than it needs.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Text("The page is Privacy & Security > \(guide.style.pageName).")
                .font(.callout)
                .foregroundStyle(.secondary)
            StatusLine(isDone: guide.isAllowed,
                       waiting: String(localized: "Waiting for your permission…"),
                       done: guide.style == .protectionOverride
                           ? String(localized: "Done. In an app you didn't pick, Clip asks the first time you paste.")
                           : String(localized: "Done. Return now pastes."))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var readyStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !guide.isAllowed {
                Text("Clip copies what you choose and you press ⌘V yourself. You can allow pasting later in Settings.")
            }
            TipRow(keys: "↵", text: guide.isAllowed ? String(localized: "Paste the selected item")
                                                   : String(localized: "Copy the selected item"))
            TipRow(keys: String(localized: "⌘ + click"), text: String(localized: "Select several items and paste them together"))
            TipRow(keys: "⌘K", text: String(localized: "See everything you can do with an item"))
            Toggle(String(localized: "Launch at login"), isOn: Binding(
                get: { launchAtLogin },
                set: { enabled in
                    try? LaunchAtLogin.set(enabled)
                    launchAtLogin = LaunchAtLogin.isEnabled
                }
            ))
            .padding(.top, 8)
            Text("Clip's icon is in the menu bar. Settings has themes, history length and apps to ignore.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

/// Shows that Clip waits for the user to do the step, then that it is done.
private struct StatusLine: View {
    let isDone: Bool
    let waiting: String
    let done: String

    var body: some View {
        HStack(spacing: 8) {
            if isDone {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                ProgressView().controlSize(.small)
            }
            Text(isDone ? done : waiting)
                .fontWeight(.medium)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TipRow: View {
    let keys: String
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Text(keys)
                .font(.callout.weight(.medium))
                .frame(minWidth: 76)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(.quaternary))
            Text(text)
        }
    }
}
