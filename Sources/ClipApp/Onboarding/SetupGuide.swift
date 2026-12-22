import AppKit
import SwiftUI

/// Where macOS keeps the permission to press keys in other apps, and how it is turned on there.
enum PermissionStyle: Equatable {
    /// Up to macOS 26: Accessibility, a switch per app.
    case accessibility
    /// macOS 27.0 to 27.2: the same switch under another name.
    case deviceControl
    /// Since macOS 27.3: added with a + button, for every app or only for chosen ones.
    case protectionOverride

    init(major: Int, minor: Int) {
        if major < 27 {
            self = .accessibility
        } else if major == 27 && minor < 3 {
            self = .deviceControl
        } else {
            self = .protectionOverride
        }
    }

    static var current: PermissionStyle {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return PermissionStyle(major: version.majorVersion, minor: version.minorVersion)
    }

    /// The name of the page in System Settings > Privacy & Security.
    var pageName: String {
        switch self {
        case .accessibility: String(localized: "Accessibility")
        case .deviceControl: "Device Control and Data Access"
        case .protectionOverride: "System & App Protection Override"
        }
    }

    /// What the user does in System Settings, one line per step. `target` is the app Clip should paste into.
    func instructions(target: String?) -> [String] {
        guard self == .protectionOverride else {
            return [
                String(localized: "Find Clip in the list. If it isn't there, click + and choose it in Applications."),
                String(localized: "Turn on the switch next to Clip."),
            ]
        }
        if let target {
            return [
                String(localized: "If Clip isn't in the list, click + and choose it in Applications."),
                String(localized: "If it is there already, click ⓘ next to it."),
                String(localized: "Click Choose Apps and add \(target)."),
            ]
        }
        return [
            String(localized: "Click + under the list."),
            String(localized: "Choose Clip in Applications and click Open."),
            String(localized: "Click Choose Apps."),
            String(localized: "Pick the apps you paste into, such as your browser and Notes."),
        ]
    }
}

/// The steps of the setup window. A step's Next button works once the step is really done.
@MainActor
final class SetupGuide: ObservableObject {
    enum Step: Equatable {
        case shortcut
        case permission
        case ready
    }

    /// The app Clip was asked to paste into.
    struct Target: Equatable {
        let bundleID: String?
        let name: String
    }

    let steps: [Step]
    let target: Target?
    let style: PermissionStyle
    @Published private(set) var step: Step
    @Published private(set) var hasOpenedHistory = false
    @Published private(set) var isAllowed = false
    private let checkAllowed: () -> Bool
    private let onFinish: () -> Void

    /// With a target the guide shows only the permission step, for that app.
    init(target: Target?, style: PermissionStyle, isAllowed: @escaping () -> Bool, onFinish: @escaping () -> Void) {
        self.target = target
        self.style = style
        checkAllowed = isAllowed
        self.onFinish = onFinish
        #if CLIP_APP_STORE
        steps = [.shortcut, .ready]
        #else
        steps = target == nil ? [.shortcut, .permission, .ready] : [.permission]
        #endif
        step = steps[0]
        refresh()
    }

    var isStepDone: Bool {
        switch step {
        case .shortcut: hasOpenedHistory
        case .permission: isAllowed
        case .ready: true
        }
    }

    var isLastStep: Bool { step == steps.last }
    var isFirstStep: Bool { step == steps.first }

    func next() {
        if isStepDone { advance() }
    }

    /// Goes on without doing the step. Clip works without the permission; it then only copies.
    func skip() {
        advance()
    }

    func back() {
        guard let index = steps.firstIndex(of: step), index > 0 else { return }
        step = steps[index - 1]
    }

    func historyOpened() {
        hasOpenedHistory = true
    }

    /// Checks the permission again; macOS does not tell an app when it changes.
    func refresh() {
        let allowed = checkAllowed()
        if allowed != isAllowed { isAllowed = allowed }
    }

    private func advance() {
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else {
            onFinish()
            return
        }
        step = steps[index + 1]
    }
}
