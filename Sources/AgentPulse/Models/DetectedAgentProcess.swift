
import Foundation

struct DetectedAgentProcess: Identifiable {

    let agentType: AgentType
    let process: AgentProcess

    var id: ProcessIdentity {
        ProcessIdentity(
            pid: process.pid,
            startedAt: process.startedAt,
            executable: process.executable,
            commandLine: process.commandLine
        )
    }
}

struct ProcessIdentity: Hashable, Codable {

    let pid: Int32
    let startedAt: String
    let executable: String
    let commandLine: String
}
