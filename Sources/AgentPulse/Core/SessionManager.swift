
import Foundation

enum SessionEvent {

    case started(AgentSession)
    case ended(AgentSession)
}

final class SessionManager {

    private let repository: SessionRepository?
    private var activeSessions: [ProcessIdentity: AgentSession] = [:]

    private(set) var completedSessions: [AgentSession] = []

    init(repository: SessionRepository? = nil) throws {
        self.repository = repository

        guard let repository else { return }

        // Previously active sessions are ended at their last observation so
        // time while AgentPulse was closed is never counted as active work.
        let restoredSessions = try repository.loadSessions()
        for var session in restoredSessions {
            if session.isActive {
                session.finish(at: session.lastObservedAt)
            }
            completedSessions.append(session)
        }
        completedSessions.sort { $0.startedAt < $1.startedAt }
    }

    // MARK: - Synchronize Sessions

    func synchronize(
        with detectedProcesses: [DetectedAgentProcess],
        at date: Date = Date()
    ) throws -> [SessionEvent] {

        let previousActiveSessions = activeSessions
        let previousCompletedSessions = completedSessions

        var detectedByIdentity: [ProcessIdentity: DetectedAgentProcess] = [:]

        for detectedProcess in detectedProcesses {
            detectedByIdentity[detectedProcess.id] = detectedProcess
        }

        let detectedIdentities = Set(detectedByIdentity.keys)

        let existingIdentities = Set(activeSessions.keys)

        let newIdentities = detectedIdentities.subtracting(existingIdentities)

        let missingIdentities = existingIdentities.subtracting(detectedIdentities)

        var events: [SessionEvent] = []

        // MARK: - Create New Sessions

        for identity in newIdentities.sorted(by: { $0.pid < $1.pid }) {

            guard let detectedProcess = detectedByIdentity[identity] else {
                continue
            }

            let session = AgentSession(
                processIdentity: identity,
                agentType: detectedProcess.agentType,
                startedAt: date
            )

            activeSessions[identity] = session

            events.append(.started(session))
        }

        // Refresh the observation time on every successful scan for agents
        // that remain present. This is the recovery boundary after a restart.
        for identity in detectedIdentities.intersection(existingIdentities) {
            guard var session = activeSessions[identity] else { continue }
            session.observe(at: date)
            activeSessions[identity] = session
        }

        // MARK: - Finish Missing Sessions

        for identity in missingIdentities.sorted(by: { $0.pid < $1.pid }) {

            guard var session = activeSessions.removeValue(forKey: identity) else {
                continue
            }

            session.finish(at: date)

            completedSessions.append(session)

            events.append(.ended(session))
        }

        // Persist a consistent snapshot only after all lifecycle changes for
        // this scan have been applied. JSONSessionRepository writes atomically.
        do {
            try repository?.saveSessions(allSessions)
        } catch {
            activeSessions = previousActiveSessions
            completedSessions = previousCompletedSessions
            throw error
        }
        return events
    }

    // MARK: - Retrieve Active Sessions

    var currentSessions: [AgentSession] {

        activeSessions.values.sorted {
            $0.startedAt < $1.startedAt
        }
    }

    // MARK: - Retrieve All Sessions

    var allSessions: [AgentSession] {

        (completedSessions + currentSessions)
            .sorted {
                $0.startedAt < $1.startedAt
            }
    }
}
