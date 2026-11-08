import Foundation

/// Discovers Claude Code's locally stored JSONL session transcripts. The path
/// follows Claude Code's documented default and honors CLAUDE_CONFIG_DIR.
struct ClaudeSessionFileDiscovery {
    private let projectsDirectoryURL: URL
    private let fileManager: FileManager

    init(projectsDirectoryURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let projectsDirectoryURL {
            self.projectsDirectoryURL = projectsDirectoryURL
        } else {
            let configRoot = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"].map(URL.init(fileURLWithPath:))
                ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true)
            self.projectsDirectoryURL = configRoot.appendingPathComponent("projects", isDirectory: true)
        }
    }

    func discover() throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: projectsDirectoryURL.path, isDirectory: &isDirectory), isDirectory.boolValue,
              let enumerator = fileManager.enumerator(at: projectsDirectoryURL, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsPackageDescendants]) else {
            return []
        }
        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension.lowercased() == "jsonl" {
            guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            files.append(url)
        }
        return files.sorted { $0.path < $1.path }
    }
}

/// Extracts only top-level session metadata and assistant message usage fields.
/// Transcript text, tool inputs, and tool results are not represented in the
/// decoded types and are never retained in UsageEvent.
struct ClaudeUsageParser {
    func parseEvents(fileAt url: URL) throws -> [UsageEvent] {
        guard url.pathExtension.lowercased() == "jsonl" else { return [] }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var eventsByID: [String: UsageEvent] = [:]
        var pendingLine = Data()
        var lineIndex = 0
        func consume(_ data: Data, line: Int, into events: inout [String: UsageEvent]) {
            guard let record = try? JSONDecoder().decode(ClaudeRecord.self, from: data),
                  record.type == "assistant", let message = record.message,
                  let model = message.model, !model.isEmpty,
                  message.role == nil || message.role == "assistant",
                  let usage = message.usage, usage.hasTokenCounts,
                  let timestamp = record.timestamp, let date = Self.parseDate(timestamp) else { return }

            let sessionID = record.sessionID ?? url.deletingPathExtension().lastPathComponent
            let messageID = record.uuid ?? "line-\(line)"
            let eventID = "claude:\(sessionID):\(messageID):\(model)"
            let tokenUsage = usage.tokenUsage
            let event = UsageEvent(id: eventID, date: date, provider: "Claude Code", model: model,
                                   project: nil, usage: tokenUsage, sessionID: sessionID)
            // A transcript can repeat a streamed record. Keep one usage snapshot
            // per assistant message instead of charging the same message twice.
            if let previous = events[eventID] {
                events[eventID] = UsageEvent(id: eventID, date: max(previous.date, date), provider: event.provider,
                    model: model, project: nil, usage: previous.usage.mergingCumulativeSnapshot(tokenUsage), sessionID: sessionID)
            } else {
                events[eventID] = event
            }
        }

        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            for byte in chunk {
                if byte == 0x0A {
                    consume(pendingLine, line: lineIndex, into: &eventsByID)
                    pendingLine.removeAll(keepingCapacity: true)
                    lineIndex += 1
                } else {
                    pendingLine.append(byte)
                }
            }
        }
        if !pendingLine.isEmpty { consume(pendingLine, line: lineIndex, into: &eventsByID) }
        return eventsByID.values.sorted { $0.date < $1.date }
    }

    private static func parseDate(_ value: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return fractional.date(from: value) ?? standard.date(from: value)
    }
}

private struct ClaudeRecord: Decodable {
    let type: String?
    let timestamp: String?
    let uuid: String?
    let sessionID: String?
    let message: ClaudeMessage?

    enum CodingKeys: String, CodingKey {
        case type, timestamp, uuid, message
        case sessionID = "sessionId"
    }
}

private struct ClaudeMessage: Decodable {
    let role: String?
    let model: String?
    let usage: ClaudeTokenCounts?
}

private struct ClaudeTokenCounts: Decodable {
    let inputTokens: Int?
    let outputTokens: Int?
    let cacheReadInputTokens: Int?
    let cacheCreationInputTokens: Int?
    let cacheCreation: ClaudeCacheCreation?

    enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
        case cacheReadInputTokens = "cache_read_input_tokens"
        case cacheCreationInputTokens = "cache_creation_input_tokens"
        case cacheCreation = "cache_creation"
    }

    var hasTokenCounts: Bool {
        inputTokens != nil || outputTokens != nil || cacheReadInputTokens != nil
            || cacheCreationInputTokens != nil || cacheCreation != nil
    }

    var tokenUsage: TokenUsage {
        let fiveMinute = max(0, cacheCreation?.ephemeral5mInputTokens ?? 0)
        let oneHour = max(0, cacheCreation?.ephemeral1hInputTokens ?? 0)
        let reportedCreation = max(0, cacheCreationInputTokens ?? (fiveMinute + oneHour))
        let knownCreation = fiveMinute + oneHour
        let unknownTTL = max(0, reportedCreation - knownCreation)
        let input = max(0, inputTokens ?? 0)
        let cached = max(0, cacheReadInputTokens ?? 0)
        let output = max(0, outputTokens ?? 0)
        let total = input + cached + reportedCreation + output
        return TokenUsage(inputTokens: input, cachedInputTokens: cached, outputTokens: output,
                          totalTokens: total, cacheCreation5mInputTokens: fiveMinute,
                          cacheCreation1hInputTokens: oneHour,
                          cacheCreationUnknownTTLInputTokens: unknownTTL)
    }
}

private struct ClaudeCacheCreation: Decodable {
    let ephemeral5mInputTokens: Int?
    let ephemeral1hInputTokens: Int?

    enum CodingKeys: String, CodingKey {
        case ephemeral5mInputTokens = "ephemeral_5m_input_tokens"
        case ephemeral1hInputTokens = "ephemeral_1h_input_tokens"
    }
}
