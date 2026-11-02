import Foundation

/// Finds plain Codex rollout JSONL files without reading their contents.
///
/// Codex's metadata identifies its own session, but does not provide a reliable
/// mapping to an AgentPulse process session. This type therefore only discovers
/// candidate files; association and usage parsing remain separate steps.
struct CodexSessionFileDiscovery {
    private let sessionsDirectoryURL: URL
    private let fileManager: FileManager

    init(
        sessionsDirectoryURL: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager
        self.sessionsDirectoryURL = sessionsDirectoryURL
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent(".codex", isDirectory: true)
                .appendingPathComponent("sessions", isDirectory: true)
    }

    /// Returns sorted URLs whose names match `rollout-*.jsonl` recursively.
    /// Missing sessions directories produce an empty result. File contents are
    /// never opened, decoded, or retained.
    func discover() throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(
            atPath: sessionsDirectoryURL.path,
            isDirectory: &isDirectory
        ), isDirectory.boolValue else {
            return []
        }

        guard let enumerator = fileManager.enumerator(
            at: sessionsDirectoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        var files: [URL] = []
        for case let url as URL in enumerator {
            let name = url.lastPathComponent
            guard name.hasPrefix("rollout-"), name.hasSuffix(".jsonl") else {
                continue
            }

            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { continue }
            files.append(url)
        }

        return files.sorted { $0.path < $1.path }
    }
}
