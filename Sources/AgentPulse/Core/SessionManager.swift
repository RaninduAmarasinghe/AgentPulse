
import Foundation

enum SessionEvent {

    case started(AgentSession)
    case ended(AgentSession)
}

final class SessionManager {

    private var activeSessions: [ProcessIdentity: AgentSession] = [:]

    private(set) var completedSessions: [AgentSession] = []

    // MARK: - Synchronize Sessions

    func synchronize(
        with detectedProcesses: [DetectedAgentProcess],
        at date: Date = Date()
    ) -> [SessionEvent] {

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

        // MARK: - Finish Missing Sessions

        for identity in missingIdentities.sorted(by: { $0.pid < $1.pid }) {

            guard var session = activeSessions.removeValue(forKey: identity) else {
                continue
            }

            session.finish(at: date)

            completedSessions.append(session)

            events.append(.ended(session))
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
