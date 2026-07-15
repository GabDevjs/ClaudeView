import Foundation

enum CollectorError: Error, LocalizedError {
    case scriptMissing
    case processFailed(String)
    case timedOut
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .scriptMissing: return "collect_status.py not found in app bundle"
        case .processFailed(let message): return message
        case .timedOut: return "timed out"
        case .decodeFailed(let message): return "bad response: \(message)"
        }
    }
}

/// Runs collect_status.py either as a local subprocess or piped over SSH to
/// a remote host, and decodes its JSON stdout into a SourceSnapshot.
enum Collector {
    static func scriptURL() throws -> URL {
        guard let url = Bundle.module.url(forResource: "collect_status", withExtension: "py") else {
            throw CollectorError.scriptMissing
        }
        return url
    }

    static func fetch(source: SourceConfig, windowDays: Int, timeout: TimeInterval = 15) async throws -> SourceSnapshot {
        let scriptURL = try scriptURL()
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        var stdinData: Data?
        if let host = source.sshHost {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            process.arguments = [
                "-o", "BatchMode=yes",
                "-o", "ConnectTimeout=6",
                host,
                "python3", "-", "--window-days", "\(windowDays)",
            ]
            let stdinPipe = Pipe()
            process.standardInput = stdinPipe
            stdinData = try Data(contentsOf: scriptURL)
            try process.run()
            if let data = stdinData {
                stdinPipe.fileHandleForWriting.write(data)
            }
            try? stdinPipe.fileHandleForWriting.close()
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["python3", scriptURL.path, "--window-days", "\(windowDays)"]
            try process.run()
        }

        let outputData: Data = try await withThrowingTaskGroup(of: Data.self) { group in
            group.addTask {
                stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                if process.isRunning { process.terminate() }
                throw CollectorError.timedOut
            }
            let first = try await group.next()!
            group.cancelAll()
            return first
        }

        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw CollectorError.processFailed(errText.isEmpty ? "exit code \(process.terminationStatus)" : errText)
        }

        do {
            return try JSONDecoder().decode(SourceSnapshot.self, from: outputData)
        } catch {
            throw CollectorError.decodeFailed(error.localizedDescription)
        }
    }
}
