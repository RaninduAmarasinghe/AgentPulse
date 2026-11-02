import Foundation

protocol UsageRepository {
    func loadRecords() throws -> [TokenUsageRecord]
    func saveRecords(_ records: [TokenUsageRecord]) throws
}

enum JSONUsageRepositoryError: Error {
    case applicationSupportDirectoryUnavailable
}

/// Stores per-session token snapshots and accumulated usage in a separate file
/// from the session lifecycle repository.
final class JSONUsageRepository: UsageRepository {
    private let fileURL: URL
    private let fileManager: FileManager

    init(fileURL: URL? = nil, fileManager: FileManager = .default) throws {
        self.fileManager = fileManager

        if let fileURL {
            self.fileURL = fileURL
        } else {
            guard let applicationSupportURL = fileManager.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first else {
                throw JSONUsageRepositoryError.applicationSupportDirectoryUnavailable
            }

            self.fileURL = applicationSupportURL
                .appendingPathComponent("AgentPulse", isDirectory: true)
                .appendingPathComponent("usage.json")
        }
    }

    func loadRecords() throws -> [TokenUsageRecord] {
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        return try JSONDecoder().decode([TokenUsageRecord].self, from: Data(contentsOf: fileURL))
    }

    func saveRecords(_ records: [TokenUsageRecord]) throws {
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(records).write(to: fileURL, options: .atomic)
    }
}
