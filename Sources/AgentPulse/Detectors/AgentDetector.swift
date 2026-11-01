import Foundation

final class AgentDetector {

    private let processInspector: ProcessInspector

    // MARK: - Initialization

    init(processInspector: ProcessInspector = ProcessInspector()) {
        self.processInspector = processInspector
    }

    // MARK: - Detect Agent Processes

    func detectAgents() throws -> [DetectedAgentProcess] {

        let processes = try processInspector.listRunningProcesses()
        return detectAgents(in: processes)
    }

    /// Selects only supported agent entry points and ignores their descendants.
    /// Descendants are implementation helpers, not additional user sessions.
    func detectAgents(in processes: [AgentProcess]) -> [DetectedAgentProcess] {
        let byPID = Dictionary(uniqueKeysWithValues: processes.map { ($0.pid, $0) })
        let candidates = processes.compactMap { process -> DetectedAgentProcess? in
            guard let type = agentType(for: process) else { return nil }
            return DetectedAgentProcess(agentType: type, process: process)
        }
        let candidatePIDs = Set(candidates.map(\.process.pid))

        return candidates.filter { candidate in
            var parentPID = candidate.process.parentPID
            var visited = Set<Int32>()
            while parentPID > 0, visited.insert(parentPID).inserted,
                  let parent = byPID[parentPID] {
                if candidatePIDs.contains(parentPID) { return false }
                parentPID = parent.parentPID
            }
            return true
        }.sorted { $0.process.pid < $1.process.pid }
    }

    /// Matches executable names or explicit JS CLI entry paths, never arbitrary arguments.
    private func agentType(for process: AgentProcess) -> AgentType? {
        let executableName = URL(fileURLWithPath: process.executable).lastPathComponent.lowercased()
        let arguments = process.commandLine.lowercased()
        if executableName == "codex" || executableName == "codex-cli" { return .codex }
        if executableName == "claude" || executableName == "claude-code" { return .claude }
        if executableName == "node" || executableName == "nodejs" {
            let tokens = arguments.split(whereSeparator: \.isWhitespace).map(String.init)
            if tokens.contains(where: { $0.contains("/codex/") && $0.hasSuffix(".js") }) { return .codex }
            if tokens.contains(where: { $0.contains("/@anthropic-ai/claude-code/") && $0.hasSuffix(".js") }) { return .claude }
        }
        return nil
    }
}
