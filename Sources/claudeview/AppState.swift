import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published var sources: [SourceStatus] = []
    @Published var lastRefreshError: String?

    private func key(for config: SourceConfig) -> String {
        config.sshHost ?? "__local__"
    }

    /// Reconciles the configured source list against current state,
    /// preserving existing snapshots and marking brand-new sources as
    /// loading rather than resetting everything on every prefs change.
    func ensureSources(_ configs: [SourceConfig]) {
        sources = configs.map { config in
            if let existing = sources.first(where: { key(for: $0.config) == key(for: config) }) {
                return SourceStatus(config: config, state: existing.state)
            }
            return SourceStatus(config: config, state: .loading)
        }
    }

    func update(config: SourceConfig, state: SourceState) {
        guard let idx = sources.firstIndex(where: { key(for: $0.config) == key(for: config) }) else { return }
        sources[idx].state = state
    }

    var worstPct: Double? {
        sources.compactMap { $0.state.snapshot?.quota?.worstPct }.max()
    }
}
