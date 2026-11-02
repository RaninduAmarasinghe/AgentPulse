
import Foundation

enum SessionIdentityConfidence: String, Codable, Sendable {
    /// A root and one or more same-agent descendants establish process lineage.
    case processTree
    /// No correlated agent session UUID is available; the process root is the fallback.
    case processAnchor
}

struct DetectedAgentProcess: Identifiable, Sendable {

    let agentType: AgentType
    let process: AgentProcess
    /// All matching agent processes in this same-type process tree. The root
    /// is the display anchor; members let tracking survive root/child exits.
    let relatedProcessIdentities: [ProcessIdentity]

    var identityConfidence: SessionIdentityConfidence {
        relatedProcessIdentities.count > 1 ? .processTree : .processAnchor
    }

    init(
        agentType: AgentType,
        process: AgentProcess,
        relatedProcessIdentities: [ProcessIdentity]? = nil
    ) {
        self.agentType = agentType
        self.process = process
        let root = ProcessIdentity(
            pid: process.pid,
            startedAt: process.startedAt,
            executable: process.executable
        )
        self.relatedProcessIdentities = relatedProcessIdentities ?? [root]
    }

    var id: ProcessIdentity {
        ProcessIdentity(
            pid: process.pid,
            startedAt: process.startedAt,
            executable: process.executable,
            commandLine: ""
        )
    }
}

struct ProcessIdentity: Hashable, Codable, Sendable {

    private enum CodingKeys: String, CodingKey {
        case pid
        case startedAt
        case executable
    }

    let pid: Int32
    let startedAt: String
    let executable: String
    let commandLine: String

    init(pid: Int32, startedAt: String, executable: String, commandLine: String = "") {
        self.pid = pid
        self.startedAt = startedAt
        self.executable = executable
        self.commandLine = commandLine
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pid = try container.decode(Int32.self, forKey: .pid)
        startedAt = try container.decode(String.self, forKey: .startedAt)
        executable = try container.decode(String.self, forKey: .executable)
        // Older session files may contain the process arguments. Discard them
        // during migration so commands or prompts are not retained.
        commandLine = ""
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(pid, forKey: .pid)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encode(executable, forKey: .executable)
    }

    static func == (lhs: ProcessIdentity, rhs: ProcessIdentity) -> Bool {
        lhs.pid == rhs.pid && lhs.startedAt == rhs.startedAt && lhs.executable == rhs.executable
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(pid)
        hasher.combine(startedAt)
        hasher.combine(executable)
    }
}
