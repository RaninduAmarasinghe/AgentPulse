import Foundation

final class AgentDetector {

    func detectAgents() -> [AgentType] {

        let process = Process()

        process.executableURL = URL(
            fileURLWithPath: "/bin/ps"
        )

        process.arguments = ["-axo", "command"]

        let outputPipe = Pipe()

        process.standardOutput = outputPipe
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            print("Process execution failed: \(error)")
            return []
        }

        let output = outputPipe.fileHandleForReading.readDataToEndOfFile()

        process.waitUntilExit()

        guard let processList = String(
            data: output,
            encoding: .utf8
        ) else {
            return []
        }

        var detectedAgents = Set<AgentType>()

        for line in processList.components(separatedBy: .newlines) {

            let command = line.lowercased()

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