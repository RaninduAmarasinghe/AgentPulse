import Foundation

/// Presentation data for one logical session. Views receive labels and elapsed
/// time only; process identity and command metadata stay in the tracking layer.
struct AgentSessionDisplayModel: Identifiable, Equatable, Sendable {
    let id: UUID
    let agentName: String
    let startedAt: Date
    let isActive: Bool
    let duration: TimeInterval

    var durationLabel: String {
        formatDuration(duration)
    }

    var statusLabel: String {
        isActive ? "Active session" : "Completed session"
    }

    init(session: AgentSession, asOf date: Date = .now) {
        id = session.id
        agentName = session.agentType.rawValue
        startedAt = session.startedAt
        isActive = session.isActive
        let endDate = session.endedAt ?? (session.isActive ? date : session.lastObservedAt)
        duration = TimeTracker.duration(
            startedAt: session.startedAt,
            endedAt: endDate,
            currentTime: date
        )
    }
}
