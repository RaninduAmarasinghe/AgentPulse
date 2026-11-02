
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

    /// Adds each logical session's overlap with the local calendar day.
    /// Concurrent independent sessions contribute additively; child processes
    /// do not, because the detector emits only one session for a process tree.
    static func duration(
        of sessions: [AgentSession],
        on dayContaining: Date = Date(),
        calendar: Calendar = .current
    ) -> TimeInterval {
        let dayStart = calendar.startOfDay(for: dayContaining)
        let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayContaining
        let windowEnd = min(dayContaining, nextDay)

        return sessions.reduce(0) { total, session in
            let intervalStart = max(session.startedAt, dayStart)
            let intervalEnd = min(session.endedAt ?? dayContaining, windowEnd)
            return total + max(0, intervalEnd.timeIntervalSince(intervalStart))
        }
    }
}
