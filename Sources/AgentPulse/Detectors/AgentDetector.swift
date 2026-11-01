import Foundation

final class AgentDetector {

    private let processInspector: ProcessInspector

    // MARK: - Initialization

    init(processInspector: ProcessInspector = ProcessInspector()) {
        self.processInspector = processInspector
    }

    // MARK: - Detect Agents

    func detectAgents() throws -> [AgentType] {

        let processes = try processInspector.listRunningProcesses()

        var detectedAgents = Set<AgentType>()

        for process in processes {

            let command = """
                \(process.executable) \(process.commandLine)
                """.lowercased()

            if command.contains("codex") {
                detectedAgents.insert(.codex)
            }

            if command.contains("claude") {
                detectedAgents.insert(.claude)
            }
        }

        return Array(detectedAgents)
    }
}
