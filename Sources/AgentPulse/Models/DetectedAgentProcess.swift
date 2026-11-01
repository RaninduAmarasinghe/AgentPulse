
import Foundation

struct DetectedAgentProcess: Identifiable {

    let agentType: AgentType
    let process: AgentProcess

    var id: ProcessIdentity {
        ProcessIdentity(
            pid: process.pid,
            executable: process.executable,
            commandLine: process.commandLine
        )
    }
}

struct ProcessIdentity: Hashable {

    let pid: Int32
    let executable: String
    let commandLine: String
}
