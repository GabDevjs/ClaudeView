import AppKit

// main.swift's top-level code is nonisolated by the Swift 6 concurrency
// model even though the process is guaranteed to start on the main
// thread, so assert that isolation explicitly to construct MainActor
// types here.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
