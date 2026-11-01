
import Foundation

struct TimeTracker {

    // MARK: - Calculate Session Duration

    static func duration(
        startedAt: Date,
        endedAt: Date? = nil,
        currentTime: Date = Date()
    ) -> TimeInterval {

        let endDate = endedAt ?? currentTime

        return max(
            0,
            endDate.timeIntervalSince(startedAt)
        )
    }

    // MARK: - Calculate Total Duration

    static func totalDuration(
        of sessions: [AgentSession],
        at date: Date = Date()
    ) -> TimeInterval {

        sessions.reduce(0) { total, session in

            total + duration(
                startedAt: session.startedAt,
                endedAt: session.endedAt,
                currentTime: date
            )
        }
    }
}
