import AppKit

// Started as the text recognition helper, Clip reads one image and exits before any app setup.
TextRecognitionHelper.runIfRequested()

// Launch is on the main thread; the delegate stays alive while run() does not return.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
