import Foundation

struct AgentProcess: Identifiable {

    let pid: Int32
    let parentPID: Int32
    let executable: String
    let commandLine: String

    var id: Int32 {
        pid
    }
}