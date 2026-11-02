
import Foundation

enum SessionRepositoryError: Error {
    case applicationSupportDirectoryUnavailable
}

final class JSONSessionRepository: SessionRepository {

    private let fileURL: URL
    private let fileManager: FileManager

    init(
        fileURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws {

        self.fileManager = fileManager

        if let fileURL {
            self.fileURL = fileURL
        } else {

            guard let applicationSupportURL = fileManager.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first else {
                throw SessionRepositoryError
                    .applicationSupportDirectoryUnavailable
            }

            self.fileURL = applicationSupportURL
                .appendingPathComponent("AgentPulse", isDirectory: true)
                .appendingPathComponent("sessions.json")
        }
    }

    // MARK: - Load Sessions

    func loadSessions() throws -> [AgentSession] {

        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        return try decoder.decode(
            [AgentSession].self,
            from: data
        )
    }

    // MARK: - Save Sessions

    func saveSessions(_ sessions: [AgentSession]) throws {

        let directoryURL = fileURL.deletingLastPathComponent()

        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let data = try encoder.encode(sessions)

        try data.write(
            to: fileURL,
            options: .atomic
        )
    }
}
