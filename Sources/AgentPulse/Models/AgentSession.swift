import Foundation

struct AgentSession: Identifiable, Codable, Sendable {

    private enum CodingKeys: String, CodingKey {
        case id
        case processIdentity
        case agentType
        case startedAt
        case endedAt
        case lastObservedAt
    }

    let id: UUID

    let processIdentity: ProcessIdentity
    let agentType: AgentType

    let startedAt: Date
    var endedAt: Date?

    // Last time AgentPulse observed this agent running.
    var lastObservedAt: Date

    init(
        id: UUID = UUID(),
        processIdentity: ProcessIdentity,
        agentType: AgentType,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        lastObservedAt: Date? = nil
    ) {
        self.id = id
        self.processIdentity = processIdentity
        self.agentType = agentType
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.lastObservedAt = lastObservedAt ?? startedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let startedAt = try container.decode(Date.self, forKey: .startedAt)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.processIdentity = try container.decode(ProcessIdentity.self, forKey: .processIdentity)
        self.agentType = try container.decode(AgentType.self, forKey: .agentType)
        self.startedAt = startedAt
        self.endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        self.lastObservedAt = try container.decodeIfPresent(Date.self, forKey: .lastObservedAt)
            ?? self.endedAt
            ?? startedAt
    }

    var isActive: Bool {
        endedAt == nil
    }

    var duration: TimeInterval {
        TimeTracker.duration(
            startedAt: startedAt,
            endedAt: endedAt ?? lastObservedAt
        )
    }

    mutating func observe(at date: Date = Date()) {
        guard isActive else {
            return
        }

        lastObservedAt = date
    }

    mutating func finish(at date: Date = Date()) {
        guard isActive else {
            return
        }

        lastObservedAt = date
        endedAt = date
    }
}
