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

        var detectedAgents: [DetectedAgentProcess] = []

        for process in processes {

            let command = """
                \(process.executable) \(process.commandLine)
                """.lowercased()

            if command.contains("codex") {

                detectedAgents.append(
                    DetectedAgentProcess(
                        agentType: .codex,
                        process: process
                    )
                )

            } else if command.contains("claude") {

                detectedAgents.append(
                    DetectedAgentProcess(
                        agentType: .claude,
                        process: process
                    )
                )
            }
        }

        return detectedAgents
    }
}
