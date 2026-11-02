
import Foundation

protocol SessionRepository {

    func loadSessions() throws -> [AgentSession]

    func saveSessions(_ sessions: [AgentSession]) throws
}
