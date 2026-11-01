import Foundation

final class AgentDetector {

    private let processInspector: ProcessInspector

    init(processInspector: ProcessInspector = ProcessInspector()) {
        self.processInspector = processInspector
    }

    func detectAgents() -> [AgentType] {

        let processes: [AgentProcess]

        do {
            processes = try processInspector.listRunningProcesses()
        } catch {
            print("Process inspection failed: \(error)")
            return []
        }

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