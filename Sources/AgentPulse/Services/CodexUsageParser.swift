import Foundation

enum CodexUsageParserError: Error, Equatable {
    case unsupportedFileType
}

/// Reads token-count metadata from plain Codex JSONL files only. It never exposes
/// or retains prompt/message contents.
struct CodexUsageParser {

    /// Reads dated incremental token events in one pass. Stable file/line IDs
    /// let callers deduplicate records without retaining prompt contents.
    func parseEvents(fileAt url: URL) throws -> [UsageEvent] {
        guard url.pathExtension.lowercased() == "jsonl" else { throw CodexUsageParserError.unsupportedFileType }
        let contents = try String(contentsOf: url, encoding: .utf8)
        var cwd: String?
        var model: String?
        var result: [UsageEvent] = []
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        for (index, line) in contents.split(whereSeparator: \.isNewline).enumerated() {
            let data = Data(line.utf8)
            guard let record = try? JSONDecoder().decode(AnalyticsCodexRecord.self, from: data) else { continue }
            if record.type == "session_meta" {
                cwd = record.payload?.cwd ?? cwd
                model = record.payload?.model ?? model
            }
            // Recent Codex rollout logs record this metadata with the settings
            // application event rather than `session_meta`.
            if let settings = record.threadSettings ?? record.payload?.threadSettings {
                cwd = settings.cwd ?? cwd
                model = settings.model ?? model
            }
            if let newModel = record.payload?.model { model = newModel }
            guard record.type == "event_msg", record.payload?.type == "token_count",
                  let timestamp = record.timestamp,
                  let date = fractional.date(from: timestamp) ?? standard.date(from: timestamp),
                  let value = record.payload?.info?.lastTokenUsage?.tokenUsage else { continue }
            result.append(UsageEvent(id: "\(url.path)#\(index)", date: date, provider: "Codex", model: model, project: cwd,
                                     usage: value, sessionID: url.deletingPathExtension().lastPathComponent))
        }
        return result
    }

    /// Returns usage recorded on the requested local calendar day. Codex's
    /// `last_token_usage` is an event delta; cumulative historical totals are
    /// deliberately not treated as today's usage.
    func parseDailyUsage(
        fileAt url: URL,
        on day: Date = .now,
        calendar: Calendar = .current
    ) throws -> TokenUsage? {
        guard url.pathExtension.lowercased() == "jsonl" else {
            throw CodexUsageParserError.unsupportedFileType
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var accumulator = DailyUsageAccumulator(day: day, calendar: calendar)
        var pendingLine = Data()
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            for byte in chunk {
                if byte == 0x0A {
                    accumulator.consume(pendingLine)
                    pendingLine.removeAll(keepingCapacity: true)
                } else {
                    pendingLine.append(byte)
                }
            }
        }
        if !pendingLine.isEmpty {
            accumulator.consume(pendingLine)
        }
        return accumulator.usage
    }

    func parse(fileAt url: URL) throws -> TokenUsage {
        guard url.pathExtension.lowercased() == "jsonl" else {
            throw CodexUsageParserError.unsupportedFileType
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var accumulator = UsageAccumulator()
        var pendingLine = Data()
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            for byte in chunk {
                if byte == 0x0A {
                    accumulator.consume(pendingLine)
                    pendingLine.removeAll(keepingCapacity: true)
                } else {
                    pendingLine.append(byte)
                }
            }
        }
        if !pendingLine.isEmpty {
            accumulator.consume(pendingLine)
        }
        return accumulator.usage
    }

    /// `total_token_usage` is cumulative, so only the greatest observed snapshot
    /// contributes. `last_token_usage` is an incremental fallback for records
    /// that do not contain cumulative totals.
    func parse(contents: String) -> TokenUsage {
        var accumulator = UsageAccumulator()
        for line in contents.split(whereSeparator: \.isNewline) {
            accumulator.consume(Data(line.utf8))
        }
        return accumulator.usage
    }
}

private struct AnalyticsCodexRecord: Decodable {
    let type: String?
    let timestamp: String?
    let payload: Payload?
    let threadSettings: ThreadSettings?

    enum CodingKeys: String, CodingKey {
        case type, timestamp, payload
        case threadSettings = "thread_settings"
    }
    struct Payload: Decodable {
        let type: String?
        let cwd: String?
        let model: String?
        let threadSettings: ThreadSettings?
        let info: Info?

        enum CodingKeys: String, CodingKey {
            case type, cwd, model, info
            case threadSettings = "thread_settings"
        }
    }
    struct ThreadSettings: Decodable {
        let cwd: String?
        let model: String?
    }
    struct Info: Decodable { let lastTokenUsage: Usage?; enum CodingKeys: String, CodingKey { case lastTokenUsage = "last_token_usage" } }
    struct Usage: Decodable {
        let inputTokens: Int?; let cachedInputTokens: Int?; let outputTokens: Int?; let reasoningOutputTokens: Int?; let totalTokens: Int?
        enum CodingKeys: String, CodingKey { case inputTokens = "input_tokens"; case cachedInputTokens = "cached_input_tokens"; case outputTokens = "output_tokens"; case reasoningOutputTokens = "reasoning_output_tokens"; case totalTokens = "total_tokens" }
        var tokenUsage: TokenUsage { TokenUsage(inputTokens: max(0,inputTokens ?? 0), cachedInputTokens: max(0,cachedInputTokens ?? 0), outputTokens: max(0,outputTokens ?? 0), reasoningOutputTokens: max(0,reasoningOutputTokens ?? 0), totalTokens: max(0,totalTokens ?? 0)) }
    }
}

private struct DailyUsageAccumulator {
    private let day: Date
    private let calendar: Calendar
    private let fractionalDateFormatter: ISO8601DateFormatter
    private let standardDateFormatter: ISO8601DateFormatter
    private var total = TokenUsage()
    private var foundDatedUsage = false

    var usage: TokenUsage? { foundDatedUsage ? total : nil }

    init(day: Date, calendar: Calendar) {
        self.day = calendar.startOfDay(for: day)
        self.calendar = calendar
        let fractionalDateFormatter = ISO8601DateFormatter()
        fractionalDateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.fractionalDateFormatter = fractionalDateFormatter
        let standardDateFormatter = ISO8601DateFormatter()
        standardDateFormatter.formatOptions = [.withInternetDateTime]
        self.standardDateFormatter = standardDateFormatter
    }

    mutating func consume(_ line: Data) {
        guard let record = try? JSONDecoder().decode(CodexRecord.self, from: line),
              record.type == "event_msg",
              let payload = record.payload,
              payload.type == "token_count",
              let info = payload.info,
              let timestamp = record.timestamp,
              let eventDate = parseDate(timestamp),
              calendar.startOfDay(for: eventDate) == day,
              let delta = info.lastTokenUsage?.tokenUsage else {
            return
        }

        total.add(delta)
        foundDatedUsage = true
    }

    private func parseDate(_ value: String) -> Date? {
        fractionalDateFormatter.date(from: value) ?? standardDateFormatter.date(from: value)
    }
}

private struct UsageAccumulator {
    private var cumulative = TokenUsage()
    private var incrementalFallback = TokenUsage()
    private var sawCumulativeSnapshot = false

    var usage: TokenUsage {
        sawCumulativeSnapshot ? cumulative : incrementalFallback
    }

    mutating func consume(_ line: Data) {
        guard let record = try? JSONDecoder().decode(CodexRecord.self, from: line),
              record.type == "event_msg",
              let payload = record.payload,
              payload.type == "token_count",
              let info = payload.info else {
            return
        }

        if let snapshot = info.totalTokenUsage?.tokenUsage {
            cumulative = cumulative.mergingCumulativeSnapshot(snapshot)
            sawCumulativeSnapshot = true
        } else if let delta = info.lastTokenUsage?.tokenUsage {
            incrementalFallback.add(delta)
        }
    }
}

private struct CodexRecord: Decodable {
    let timestamp: String?
    let type: String?
    let payload: Payload?

    struct Payload: Decodable {
        let type: String?
        let info: Info?
    }

    struct Info: Decodable {
        let totalTokenUsage: Usage?
        let lastTokenUsage: Usage?

        private enum CodingKeys: String, CodingKey {
            case totalTokenUsage = "total_token_usage"
            case lastTokenUsage = "last_token_usage"
        }
    }

    struct Usage: Decodable {
        let inputTokens: Int?
        let cachedInputTokens: Int?
        let outputTokens: Int?
        let reasoningOutputTokens: Int?
        let totalTokens: Int?

        private enum CodingKeys: String, CodingKey {
            case inputTokens = "input_tokens"
            case cachedInputTokens = "cached_input_tokens"
            case outputTokens = "output_tokens"
            case reasoningOutputTokens = "reasoning_output_tokens"
            case totalTokens = "total_tokens"
        }

        var tokenUsage: TokenUsage {
            TokenUsage(
                inputTokens: max(0, inputTokens ?? 0),
                cachedInputTokens: max(0, cachedInputTokens ?? 0),
                outputTokens: max(0, outputTokens ?? 0),
                reasoningOutputTokens: max(0, reasoningOutputTokens ?? 0),
                totalTokens: max(0, totalTokens ?? 0)
            )
        }
    }
}
