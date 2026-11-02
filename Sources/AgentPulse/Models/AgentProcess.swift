import Foundation

struct AgentProcess: Identifiable, Sendable {

    let pid: Int32
    let parentPID: Int32
    /// Stable for the lifetime of this process, so a reused PID is a new identity.
    let startedAt: String
    let executable: String
    let commandLine: String

    var id: Int32 {
        pid
    }
}
