import Foundation
import Combine

/// UserDefaults-backed settings, shared between the status bar controller
/// (which drives the refresh timer) and the SwiftUI preferences window.
final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let showPercentage = "showPercentage"
        static let alertThreshold = "alertThreshold"
        static let historyWindowDays = "historyWindowDays"
        static let refreshInterval = "refreshInterval"
        static let remoteHosts = "remoteHosts"
    }

    @Published var showPercentage: Bool {
        didSet { defaults.set(showPercentage, forKey: Key.showPercentage) }
    }
    @Published var alertThreshold: Double {
        didSet { defaults.set(alertThreshold, forKey: Key.alertThreshold) }
    }
    @Published var historyWindowDays: Int {
        didSet { defaults.set(historyWindowDays, forKey: Key.historyWindowDays) }
    }
    @Published var refreshInterval: Int {
        didSet { defaults.set(refreshInterval, forKey: Key.refreshInterval) }
    }
    /// SSH config aliases (e.g. "pop") for remote machines to poll in
    /// addition to the local one.
    @Published var remoteHosts: [String] {
        didSet { defaults.set(remoteHosts, forKey: Key.remoteHosts) }
    }

    private init() {
        defaults.register(defaults: [
            Key.showPercentage: true,
            Key.alertThreshold: 80.0,
            Key.historyWindowDays: 7,
            Key.refreshInterval: 60,
            Key.remoteHosts: ["pop"],
        ])
        showPercentage = defaults.bool(forKey: Key.showPercentage)
        alertThreshold = defaults.double(forKey: Key.alertThreshold)
        historyWindowDays = defaults.integer(forKey: Key.historyWindowDays)
        refreshInterval = defaults.integer(forKey: Key.refreshInterval)
        remoteHosts = defaults.stringArray(forKey: Key.remoteHosts) ?? []
    }

    var sources: [SourceConfig] {
        [.local] + remoteHosts.map { SourceConfig(label: $0, sshHost: $0) }
    }
}
