import Foundation

/// Describes the newly observed usage for one stable agent session.
struct TokenUsageUpdate: Equatable {
    let sessionID: UUID
    let cumulativeUsage: TokenUsage
    let delta: TokenUsage
    let counterReset: Bool
}

/// Durable usage state for one agent session.
struct TokenUsageRecord: Codable, Equatable, Identifiable {
    let sessionID: UUID
    var accumulatedUsage: TokenUsage
    var latestSnapshot: TokenUsage

    var id: UUID { sessionID }
}

/// Tracks cumulative usage snapshots independently for each agent session.
///
/// Callers pass the complete usage represented by a parsed Codex session file,
/// rather than adding `last_token_usage` records to a cumulative snapshot.
/// `CodexUsageParser` already resolves those record types when parsing a file.
final class TokenTracker {
    private let repository: UsageRepository?
    private var records: [UUID: TokenUsageRecord]

    init(repository: UsageRepository? = nil) throws {
        self.repository = repository
        self.records = try (repository?.loadRecords() ?? []).reduce(into: [:]) { records, record in
            records[record.sessionID] = record
        }
    }

    /// Records one cumulative snapshot and returns only usage not seen before.
    /// An identical snapshot produces a zero delta. If any counter decreases,
    /// the snapshot is treated as the start of a new counter epoch and emitted
    /// as that epoch's initial delta.
    @discardableResult
    func recordCumulativeSnapshot(
        _ snapshot: TokenUsage,
        for sessionID: UUID
    ) throws -> TokenUsageUpdate {
        let current = Self.nonNegative(snapshot)
        let previousRecord = records[sessionID]
        let didReset: Bool
        let delta: TokenUsage
        if let previousRecord {
            didReset = Self.hasDecreasedCounter(from: previousRecord.latestSnapshot, to: current)
            delta =
                didReset ? current : Self.delta(from: previousRecord.latestSnapshot, to: current)
        } else {
            didReset = false
            delta = current
        }

        let record = TokenUsageRecord(
            sessionID: sessionID,
            accumulatedUsage: Self.add(previousRecord?.accumulatedUsage ?? TokenUsage(), delta),
            latestSnapshot: current
        )
        try repository?.saveRecords(
            records.merging([sessionID: record]) { _, new in new }.values.sorted {
                $0.sessionID.uuidString < $1.sessionID.uuidString
            })
        records[sessionID] = record

        return TokenUsageUpdate(
            sessionID: sessionID,
            cumulativeUsage: current,
            delta: delta,
            counterReset: didReset
        )
    }

    /// Total newly consumed usage across all counter epochs for this session.
    func accumulatedUsage(for sessionID: UUID) -> TokenUsage {
        records[sessionID]?.accumulatedUsage ?? TokenUsage()
    }

    private static func nonNegative(_ usage: TokenUsage) -> TokenUsage {
        TokenUsage(
            inputTokens: max(0, usage.inputTokens),
            cachedInputTokens: max(0, usage.cachedInputTokens),
            outputTokens: max(0, usage.outputTokens),
            reasoningOutputTokens: max(0, usage.reasoningOutputTokens),
            totalTokens: max(0, usage.totalTokens),
            cacheCreation5mInputTokens: max(0, usage.cacheCreation5mInputTokens),
            cacheCreation1hInputTokens: max(0, usage.cacheCreation1hInputTokens),
            cacheCreationUnknownTTLInputTokens: max(0, usage.cacheCreationUnknownTTLInputTokens)
        )
    }

    private static func hasDecreasedCounter(from old: TokenUsage, to new: TokenUsage) -> Bool {
        new.inputTokens < old.inputTokens
            || new.cachedInputTokens < old.cachedInputTokens
            || new.outputTokens < old.outputTokens
            || new.reasoningOutputTokens < old.reasoningOutputTokens
            || new.totalTokens < old.totalTokens
            || new.cacheCreation5mInputTokens < old.cacheCreation5mInputTokens
            || new.cacheCreation1hInputTokens < old.cacheCreation1hInputTokens
            || new.cacheCreationUnknownTTLInputTokens < old.cacheCreationUnknownTTLInputTokens
    }

    private static func delta(from old: TokenUsage, to new: TokenUsage) -> TokenUsage {
        TokenUsage(
            inputTokens: new.inputTokens - old.inputTokens,
            cachedInputTokens: new.cachedInputTokens - old.cachedInputTokens,
            outputTokens: new.outputTokens - old.outputTokens,
            reasoningOutputTokens: new.reasoningOutputTokens - old.reasoningOutputTokens,
            totalTokens: new.totalTokens - old.totalTokens,
            cacheCreation5mInputTokens: new.cacheCreation5mInputTokens - old.cacheCreation5mInputTokens,
            cacheCreation1hInputTokens: new.cacheCreation1hInputTokens - old.cacheCreation1hInputTokens,
            cacheCreationUnknownTTLInputTokens: new.cacheCreationUnknownTTLInputTokens - old.cacheCreationUnknownTTLInputTokens
        )
    }

    private static func add(_ left: TokenUsage, _ right: TokenUsage) -> TokenUsage {
        func sum(_ a: Int, _ b: Int) -> Int {
            let result = a.addingReportingOverflow(b)
            return result.overflow ? Int.max : result.partialValue
        }
        return TokenUsage(
            inputTokens: sum(left.inputTokens, right.inputTokens),
            cachedInputTokens: sum(left.cachedInputTokens, right.cachedInputTokens),
            outputTokens: sum(left.outputTokens, right.outputTokens),
            reasoningOutputTokens: sum(left.reasoningOutputTokens, right.reasoningOutputTokens),
            totalTokens: sum(left.totalTokens, right.totalTokens),
            cacheCreation5mInputTokens: sum(left.cacheCreation5mInputTokens, right.cacheCreation5mInputTokens),
            cacheCreation1hInputTokens: sum(left.cacheCreation1hInputTokens, right.cacheCreation1hInputTokens),
            cacheCreationUnknownTTLInputTokens: sum(left.cacheCreationUnknownTTLInputTokens, right.cacheCreationUnknownTTLInputTokens)
        )
    }
}
