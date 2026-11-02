import Foundation

enum CodexUsageParserError: Error, Equatable {
    case unsupportedFileType
}

/// Reads token-count metadata from plain Codex JSONL files only. It never exposes
/// or retains prompt/message contents.
struct CodexUsageParser {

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
