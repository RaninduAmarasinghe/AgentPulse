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
    /// Matching same-agent descendants are attached as members of one instance.
    func detectAgents(in processes: [AgentProcess]) -> [DetectedAgentProcess] {
        let byPID = Dictionary(uniqueKeysWithValues: processes.map { ($0.pid, $0) })
        let candidates = processes.compactMap { process -> DetectedAgentProcess? in
            guard let type = agentType(for: process) else { return nil }
            return DetectedAgentProcess(agentType: type, process: process)
        }
        let candidatesByPID = Dictionary(uniqueKeysWithValues: candidates.map { ($0.process.pid, $0) })
        var membersByRoot: [ProcessIdentity: [ProcessIdentity]] = [:]
        var rootsByIdentity: [ProcessIdentity: DetectedAgentProcess] = [:]

        for candidate in candidates {
            var root = candidate
            var parentPID = candidate.process.parentPID
            var visited = Set<Int32>()

            while parentPID > 0, visited.insert(parentPID).inserted,
                  let parent = byPID[parentPID] {
                if let parentCandidate = candidatesByPID[parentPID] {
                    guard parentCandidate.agentType == candidate.agentType else { break }
                    root = parentCandidate
                }
                parentPID = parent.parentPID
            }

            rootsByIdentity[root.id] = root
            membersByRoot[root.id, default: []].append(candidate.id)
        }

        return rootsByIdentity.values.map { root in
            DetectedAgentProcess(
                agentType: root.agentType,
                process: root.process,
                relatedProcessIdentities: Array(Set(membersByRoot[root.id] ?? [root.id]))
                    .sorted { $0.pid < $1.pid }
            )
        }.sorted { $0.process.pid < $1.process.pid }
    }

    /// Matches executable names or explicit JS CLI entry paths, never arbitrary arguments.
    private func agentType(for process: AgentProcess) -> AgentType? {
        // macOS `ps comm` can truncate long executable paths (for example,
        // `/opt/homebrew/lib/.../codex` may be reported as `/opt/homebrew/li`).
        // The first token in `args` is argv[0], so inspect it as a second source
        // for the executable identity without matching arbitrary later args.
        let executableNames = [process.executable, firstCommandToken(in: process.commandLine)]
            .compactMap { $0 }
            .map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() }
        let arguments = process.commandLine.lowercased()
        let argumentTokens = arguments.split(whereSeparator: \.isWhitespace).map(String.init)
        if executableNames.contains(where: { $0 == "codex" || $0 == "codex-cli" }) {
            // Codex app-server processes are long-lived hosts for clients and
            // are not themselves user sessions. Counting them inflates the UI.
            guard !argumentTokens.contains("app-server"),
                  !argumentTokens.contains("pid-update-loop") else {
                return nil
            }
            return .codex
        }
        if executableNames.contains(where: { $0 == "claude" || $0 == "claude-code" }) {
            return .claude
        }
        if executableNames.contains(where: { $0 == "node" || $0 == "nodejs" }) {
            guard let entryPoint = nodeEntryPoint(in: argumentTokens) else { return nil }
            if entryPoint.contains("/codex/") && entryPoint.hasSuffix(".js") { return .codex }
            if entryPoint.contains("/@anthropic-ai/claude-code/") && entryPoint.hasSuffix(".js") { return .claude }
        }
        return nil
    }

    private func firstCommandToken(in commandLine: String) -> String? {
        guard let token = commandLine.split(whereSeparator: \.isWhitespace).first else {
            return nil
        }
        return String(token)
    }

    /// Node's first positional argument is its script entry point. Later args
    /// are user data and must not make an unrelated Node process look like an agent.
    private func nodeEntryPoint(in arguments: [String]) -> String? {
        guard arguments.count > 1 else { return nil }
        let valueOptions: Set<String> = [
            "-r", "--require", "--import", "--loader", "--conditions",
            "--inspect-port", "--input-type", "--experimental-loader",
        ]
        var index = 1
        while index < arguments.count {
            let argument = arguments[index].trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            if ["-e", "--eval", "-p", "--print"].contains(argument) { return nil }
            if argument.hasPrefix("-"), !argument.isEmpty {
                index += valueOptions.contains(argument) ? 2 : 1
                continue
            }
            return argument
        }
        return nil
    }
}
