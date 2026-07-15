import Foundation

struct Quota: Codable, Equatable {
    var model: String?
    var modelDisplay: String?
    var fiveHourPct: Double?
    var fiveHourResetsAt: Double?
    var sevenDayPct: Double?
    var sevenDayResetsAt: Double?
    var contextWindowPct: Double?
    var updatedAt: Double?
}

struct ActiveSession: Codable, Identifiable, Equatable {
    var pid: Int
    var cwd: String?
    var project: String?
    var runningFor: String?
    var sessionId: String?
    var lastModified: Double?
    var contextWindowPct: Double?
    var id: Int { pid }
}

struct ModelStats: Codable, Equatable {
    var messages: Int
    var toolCalls: Int
    var inputTokens: Int
    var outputTokens: Int
    var cacheReadTokens: Int
    var cacheCreationTokens: Int
}

struct TokenStats: Codable, Equatable {
    var windowDays: Int
    var totalMessages: Int
    var totalToolCalls: Int
    var byModel: [String: ModelStats]
}

struct SourceSnapshot: Codable, Equatable {
    var hostname: String
    var generatedAt: Double
    var quota: Quota?
    var activeSessions: [ActiveSession]
    var tokenStats: TokenStats
}

/// One machine ClaudeView polls for status: the local Mac (sshHost == nil)
/// or a remote host reachable via an SSH config alias (e.g. "pop").
struct SourceConfig: Identifiable, Codable, Equatable {
    var id: UUID
    var label: String
    var sshHost: String?

    init(id: UUID = UUID(), label: String, sshHost: String?) {
        self.id = id
        self.label = label
        self.sshHost = sshHost
    }

    static let local = SourceConfig(label: "Local", sshHost: nil)
}

enum SourceState: Equatable {
    case loading
    case ok(SourceSnapshot)
    case error(String)

    var snapshot: SourceSnapshot? {
        if case .ok(let snapshot) = self { return snapshot }
        return nil
    }
}

struct SourceStatus: Identifiable, Equatable {
    var config: SourceConfig
    var state: SourceState
    var id: UUID { config.id }
}

/// Highest usage percentage across every quota dimension in a snapshot,
/// used to pick the menu bar icon's color.
extension Quota {
    var worstPct: Double? {
        [fiveHourPct, sevenDayPct, contextWindowPct].compactMap { $0 }.max()
    }
}
