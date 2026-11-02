import Foundation

struct AgentSession: Identifiable, Codable {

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
