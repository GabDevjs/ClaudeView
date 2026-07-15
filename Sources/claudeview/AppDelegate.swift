import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var preferencesWindow: NSWindow?
    private var eventMonitor: Any?

    private let appState = AppState()
    private let prefs = AppPreferences.shared
    private var cancellables = Set<AnyCancellable>()
    private var timer: Timer?

    /// The bundled Claude Code mark (see Resources/claudecode.svg for the
    /// source design; Resources/claudecode.png is its rasterization),
    /// pre-tinted to fixed solid colors rather than left as an
    /// `isTemplate` image. Both the SVG- and PNG-backed NSImage rendered
    /// solid black regardless of the isTemplate flag or contentTintColor
    /// in on-device testing on this Mac — baking the color into the alpha
    /// mask ourselves sidesteps that. Since automatic template adaptation
    /// isn't usable here, light/dark menu bar switching is done by hand
    /// in updateStatusItemAppearance() by picking between the black/white
    /// variants below.
    private static let iconSize = NSSize(width: 20, height: 20)

    private static func icon(tinted color: NSColor) -> NSImage? {
        guard let url = Bundle.module.url(forResource: "claudecode", withExtension: "png"),
              let base = NSImage(contentsOf: url) else {
            return nil
        }
        let image = NSImage(size: iconSize)
        image.lockFocus()
        base.draw(in: NSRect(origin: .zero, size: iconSize), from: .zero, operation: .sourceOver, fraction: 1)
        color.set()
        NSRect(origin: .zero, size: iconSize).fill(using: .sourceAtop)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private static let iconNormalDark = icon(tinted: .white)
    private static let iconNormalLight = icon(tinted: .black)
    private static let iconWarning = icon(tinted: .systemOrange)
    private static let iconCritical = icon(tinted: .systemRed)

    /// Whether the menu bar is currently rendering dark (vs. light) —
    /// read straight off the status item button's own effective
    /// appearance, which tracks the menu bar's actual look (it can differ
    /// from the app's/window's own appearance, e.g. "auto" wallpaper).
    private var isDarkMenuBar: Bool {
        let appearance = statusItem.button?.effectiveAppearance ?? NSApp.effectiveAppearance
        return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover)

            // Menu bar (and system) light/dark switches — e.g. "auto"
            // wallpaper crossing the day/night boundary — should flip the
            // icon immediately rather than waiting for the next refresh.
            button.publisher(for: \.effectiveAppearance)
                .sink { [weak self] _ in self?.updateStatusItemAppearance() }
                .store(in: &cancellables)
        }
        updateStatusItemAppearance()

        popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 340, height: 420)
        popover.contentViewController = NSHostingController(
            rootView: ContentView(openPreferences: { [weak self] in self?.openPreferences() })
                .environmentObject(appState)
                .environmentObject(prefs)
        )

        prefs.$refreshInterval
            .removeDuplicates()
            .sink { [weak self] _ in self?.scheduleTimer() }
            .store(in: &cancellables)

        scheduleTimer()
        Task { await refreshAll() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let interval = max(10, Double(prefs.refreshInterval))
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { await self?.refreshAll() }
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            removeEventMonitor()
        } else {
            Task { await refreshAll() }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            installEventMonitor()
        }
    }

    private func installEventMonitor() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.popover.performClose(nil)
            self?.removeEventMonitor()
        }
    }

    private func removeEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func openPreferences() {
        if preferencesWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 380, height: 300),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "ClaudeView Preferences"
            window.contentView = NSHostingView(rootView: PreferencesView().environmentObject(prefs))
            window.isReleasedWhenClosed = false
            window.center()
            preferencesWindow = window
        }
        popover.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        preferencesWindow?.makeKeyAndOrderFront(nil)
    }

    @MainActor
    private func refreshAll() async {
        let configs = prefs.sources
        appState.ensureSources(configs)

        await withTaskGroup(of: (SourceConfig, SourceState).self) { group in
            for config in configs {
                group.addTask {
                    do {
                        let snapshot = try await Collector.fetch(source: config, windowDays: self.prefs.historyWindowDays)
                        return (config, .ok(snapshot))
                    } catch {
                        return (config, .error(error.localizedDescription))
                    }
                }
            }
            for await (config, state) in group {
                appState.update(config: config, state: state)
            }
        }

        updateStatusItemAppearance()
    }

    private func updateStatusItemAppearance() {
        guard let button = statusItem.button else { return }
        let worst = appState.worstFiveHourPct

        if prefs.showPercentage, let pct = worst {
            button.title = " \(Int(pct.rounded()))%"
        } else {
            button.title = ""
        }

        let normalIcon = isDarkMenuBar ? AppDelegate.iconNormalDark : AppDelegate.iconNormalLight

        guard let pct = worst else {
            button.image = normalIcon
            return
        }
        if pct >= 95 {
            button.image = AppDelegate.iconCritical
        } else if pct >= prefs.alertThreshold {
            button.image = AppDelegate.iconWarning
        } else {
            button.image = normalIcon
        }
    }
}
