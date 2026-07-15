import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var prefs: AppPreferences
    var openPreferences: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(appState.sources) { source in
                        SourceSectionView(status: source)
                    }
                }
                .padding(12)
            }
            Divider()
            footer
        }
        .frame(width: 340, height: 420)
    }

    private var header: some View {
        HStack {
            Text("ClaudeView")
                .font(.headline)
            Spacer()
            Button(action: openPreferences) {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.plain)
        }
        .padding(12)
    }

    private var footer: some View {
        HStack {
            Text("Atualiza a cada \(prefs.refreshInterval)s")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Sair") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.caption2)
        }
        .padding(10)
    }
}

private struct SourceSectionView: View {
    let status: SourceStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                Text(status.config.label)
                    .font(.subheadline).bold()
                Spacer()
                if case .ok(let snapshot) = status.state {
                    Text(relativeTime(snapshot.generatedAt))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            switch status.state {
            case .loading:
                Text("Carregando…").font(.caption).foregroundStyle(.secondary)
            case .error(let message):
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(3)
            case .ok(let snapshot):
                snapshotBody(snapshot)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.08)))
    }

    private var dotColor: Color {
        switch status.state {
        case .loading: return .gray
        case .error: return .red
        case .ok(let snapshot):
            guard let pct = snapshot.quota?.fiveHourPct else { return .gray }
            if pct >= 95 { return .red }
            if pct >= 80 { return .orange }
            return .green
        }
    }

    @ViewBuilder
    private func snapshotBody(_ snapshot: SourceSnapshot) -> some View {
        if let quota = snapshot.quota {
            VStack(alignment: .leading, spacing: 6) {
                if let pct = quota.fiveHourPct {
                    UsageBar(label: "5h", pct: pct, resetsAt: quota.fiveHourResetsAt)
                }
                if let pct = quota.sevenDayPct {
                    UsageBar(label: "7d", pct: pct, resetsAt: quota.sevenDayResetsAt)
                }
                if let pct = quota.contextWindowPct, let model = quota.modelDisplay, !model.isEmpty {
                    UsageBar(label: "ctx (\(model))", pct: pct, resetsAt: nil)
                }
            }
        } else {
            Text("Sem dados de cota — verifique o hook statusLine")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }

        if !snapshot.activeSessions.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sessões ativas").font(.caption).bold()
                ForEach(snapshot.activeSessions) { session in
                    HStack {
                        Text(session.project ?? "?")
                            .font(.caption2)
                        Spacer()
                        if let pct = session.contextWindowPct {
                            Text("\(Int(pct))% ctx")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.top, 4)
        }

        let stats = snapshot.tokenStats
        if stats.totalMessages > 0 {
            VStack(alignment: .leading, spacing: 2) {
                Text("Últimos \(stats.windowDays)d: \(stats.totalMessages) msgs · \(stats.totalToolCalls) tool calls")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
        }
    }

    private func relativeTime(_ ts: Double) -> String {
        let seconds = Date().timeIntervalSince1970 - ts
        if seconds < 60 { return "agora" }
        if seconds < 3600 { return "\(Int(seconds / 60))min" }
        return "\(Int(seconds / 3600))h"
    }
}

private struct UsageBar: View {
    let label: String
    let pct: Double
    let resetsAt: Double?

    private var color: Color {
        if pct >= 95 { return .red }
        if pct >= 80 { return .orange }
        return .accentColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(.caption2)
                Spacer()
                Text("\(Int(pct))%").font(.caption2).monospacedDigit()
                if let resetsAt {
                    Text("· reset \(resetLabel(resetsAt))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.gray.opacity(0.2))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(color)
                        .frame(width: proxy.size.width * min(max(pct / 100, 0), 1))
                }
            }
            .frame(height: 5)
        }
    }

    private func resetLabel(_ ts: Double) -> String {
        let seconds = ts - Date().timeIntervalSince1970
        guard seconds > 0 else { return "—" }
        let hours = Int(seconds / 3600)
        if hours < 1 { return "\(Int(seconds / 60))min" }
        return "\(hours)h"
    }
}
