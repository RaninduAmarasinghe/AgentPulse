
import Foundation

enum SessionEvent {

    case started(AgentSession)
    case ended(AgentSession)
}

final class SessionManager {

    private let repository: SessionRepository?
    private var activeSessions: [ProcessIdentity: AgentSession] = [:]
    /// Active records are held here until the first successful scan determines
    /// whether their exact PID/start-time identity survived the app restart.
    private var sessionsAwaitingRecovery: [ProcessIdentity: AgentSession] = [:]

    private(set) var completedSessions: [AgentSession] = []

    init(repository: SessionRepository? = nil) throws {
        self.repository = repository

        guard let repository else { return }

        // Expose active sessions as completed at their last observation until
        // the first scan confirms their process tree is still alive. Matching
        // process identities resume the same logical session below.
        let restoredSessions = try repository.loadSessions()
        var seenIDs = Set<UUID>()
        for var session in restoredSessions.sorted(by: { $0.startedAt < $1.startedAt }) {
            guard seenIDs.insert(session.id).inserted else { continue }
            if session.isActive {
                sessionsAwaitingRecovery[session.processIdentity] = session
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
        let previousSessionsAwaitingRecovery = sessionsAwaitingRecovery

        var detectedByIdentity: [ProcessIdentity: DetectedAgentProcess] = [:]

        for detectedProcess in detectedProcesses {
            detectedByIdentity[detectedProcess.id] = detectedProcess
        }

        var events: [SessionEvent] = []

        var unclaimedDetected = detectedByIdentity
        var matchedActiveAnchors = Set<ProcessIdentity>()

        // Match active sessions against their previously observed member
        // processes. This preserves the session ID if a Codex/Claude root
        // process exits while one of its already-seen agent children remains.
        for (anchor, oldSession) in Array(activeSessions) {
            guard let match = bestMatch(for: oldSession, in: unclaimedDetected) else {
                continue
            }
            unclaimedDetected.removeValue(forKey: match.id)
            var session = oldSession
            session.processIdentity = match.id
            session.relatedProcessIdentities = Array(
                Set(session.relatedProcessIdentities + match.relatedProcessIdentities)
            ).sorted { $0.pid < $1.pid }
            session.identityConfidence = session.relatedProcessIdentities.count > 1
                ? .processTree : match.identityConfidence
            session.observe(at: date)
            activeSessions[anchor] = session
            matchedActiveAnchors.insert(anchor)
        }

        let endedAnchors = activeSessions.keys.filter { !matchedActiveAnchors.contains($0) }
        for anchor in endedAnchors {
            guard var session = activeSessions.removeValue(forKey: anchor) else { continue }
            session.finish(at: date)
            completedSessions.append(session)
            events.append(.ended(session))
        }

        // Recover persisted sessions once, using any surviving process member.
        // Older app versions persisted one active row per process. When several
        // of those records now match one detector group, merge those confirmed
        // process records back into one logical session and keep its earliest ID.
        let pendingRecovery = Array(sessionsAwaitingRecovery.values)
        for identity in unclaimedDetected.keys.sorted(by: { $0.pid < $1.pid }) {
            guard let detection = unclaimedDetected[identity] else { continue }
            let detectionMembers = Set(detection.relatedProcessIdentities)
            let recoveredSessions = pendingRecovery
                .filter { $0.agentType == detection.agentType }
                .filter { !Set($0.relatedProcessIdentities).isDisjoint(with: detectionMembers) }
                .sorted {
                    if $0.startedAt != $1.startedAt { return $0.startedAt < $1.startedAt }
                    return $0.id.uuidString < $1.id.uuidString
                }
            guard let primary = recoveredSessions.first else { continue }

            unclaimedDetected.removeValue(forKey: identity)
            let recoveredIDs = Set(recoveredSessions.map(\.id))
            completedSessions.removeAll { recoveredIDs.contains($0.id) }

            var session = primary
            session.processIdentity = detection.id
            session.relatedProcessIdentities = Array(
                Set(recoveredSessions.flatMap(\.relatedProcessIdentities) + detection.relatedProcessIdentities)
            ).sorted { $0.pid < $1.pid }
            session.identityConfidence = session.relatedProcessIdentities.count > 1
                ? .processTree : detection.identityConfidence
            session.observe(at: date)
            activeSessions[primary.processIdentity] = session
        }
        sessionsAwaitingRecovery.removeAll()

        // MARK: - Create New Sessions

        for identity in unclaimedDetected.keys.sorted(by: { $0.pid < $1.pid }) {
            guard let detectedProcess = unclaimedDetected[identity] else { continue }
            let session = AgentSession(
                processIdentity: identity,
                agentType: detectedProcess.agentType,
                startedAt: detectedProcess.process.startedAtDate ?? date,
                relatedProcessIdentities: detectedProcess.relatedProcessIdentities,
                identityConfidence: detectedProcess.identityConfidence
            )

            activeSessions[identity] = session

            events.append(.started(session))
        }

        // Persist a consistent snapshot only after all lifecycle changes for
        // this scan have been applied. JSONSessionRepository writes atomically.
        do {
            try repository?.saveSessions(allSessions)
        } catch {
            activeSessions = previousActiveSessions
            completedSessions = previousCompletedSessions
            sessionsAwaitingRecovery = previousSessionsAwaitingRecovery
            throw error
        }
        return events
    }

    private func bestMatch(
        for session: AgentSession,
        in detections: [ProcessIdentity: DetectedAgentProcess]
    ) -> DetectedAgentProcess? {
        detections.values
            .filter { $0.agentType == session.agentType }
            .map { detection in
                let memberSet = Set(detection.relatedProcessIdentities)
                let previousSet = Set(session.relatedProcessIdentities)
                return (detection, memberSet.intersection(previousSet).count)
            }
            .filter { $0.1 > 0 }
            .sorted {
                if $0.1 != $1.1 { return $0.1 > $1.1 }
                return $0.0.id.pid < $1.0.id.pid
            }
            .first?.0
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
