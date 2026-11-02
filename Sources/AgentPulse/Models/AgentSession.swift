import Foundation

struct AgentSession: Identifiable, Codable, Sendable {

    private enum CodingKeys: String, CodingKey {
        case id
        case processIdentity
        case agentType
        case startedAt
        case endedAt
        case lastObservedAt
        case relatedProcessIdentities
        case identityConfidence
    }

    let id: UUID

    /// Current display anchor. The UUID remains the durable logical session ID.
    var processIdentity: ProcessIdentity
    var relatedProcessIdentities: [ProcessIdentity]
    var identityConfidence: SessionIdentityConfidence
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
        lastObservedAt: Date? = nil,
        relatedProcessIdentities: [ProcessIdentity]? = nil,
        identityConfidence: SessionIdentityConfidence = .processAnchor
    ) {
        self.id = id
        self.processIdentity = processIdentity
        self.relatedProcessIdentities = relatedProcessIdentities ?? [processIdentity]
        self.identityConfidence = identityConfidence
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
        self.relatedProcessIdentities = try container.decodeIfPresent(
            [ProcessIdentity].self,
            forKey: .relatedProcessIdentities
        ) ?? [self.processIdentity]
        self.identityConfidence = try container.decodeIfPresent(
            SessionIdentityConfidence.self,
            forKey: .identityConfidence
        ) ?? .processAnchor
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
