
import Foundation

enum AgentType: String, Codable, CaseIterable, Sendable {
    case codex = "Codex"
    case claude = "Claude Code"
}

enum AgentStatus: String, Codable {
    case working = "Working"
    case idle = "Idle"
    case stopped = "Stopped"
}

struct Agent: Identifiable, Codable {

    let id: UUID
    let type: AgentType

    var status: AgentStatus
    var startTime: Date?

    init(
        id: UUID = UUID(),
        type: AgentType,
        status: AgentStatus = .working,
        startTime: Date? = Date()
    ) {
        self.id = id
        self.type = type
        self.status = status
        self.startTime = startTime
    }
}
