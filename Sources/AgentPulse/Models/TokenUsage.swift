import Foundation

/// Provider-reported token counters. Cache read and cache creation tokens are
/// kept separate from uncached input so each pricing category is counted once.
struct TokenUsage: Codable, Equatable, Sendable {
    var inputTokens: Int
    var cachedInputTokens: Int
    var outputTokens: Int
    var reasoningOutputTokens: Int
    var totalTokens: Int
    var cacheCreation5mInputTokens: Int
    var cacheCreation1hInputTokens: Int
    var cacheCreationUnknownTTLInputTokens: Int

    var cacheCreationInputTokens: Int {
        Self.saturatedSum(Self.saturatedSum(cacheCreation5mInputTokens, cacheCreation1hInputTokens), cacheCreationUnknownTTLInputTokens)
    }

    init(
        inputTokens: Int = 0,
        cachedInputTokens: Int = 0,
        outputTokens: Int = 0,
        reasoningOutputTokens: Int = 0,
        totalTokens: Int = 0,
        cacheCreation5mInputTokens: Int = 0,
        cacheCreation1hInputTokens: Int = 0,
        cacheCreationUnknownTTLInputTokens: Int = 0
    ) {
        self.inputTokens = inputTokens
        self.cachedInputTokens = cachedInputTokens
        self.outputTokens = outputTokens
        self.reasoningOutputTokens = reasoningOutputTokens
        self.totalTokens = totalTokens
        self.cacheCreation5mInputTokens = cacheCreation5mInputTokens
        self.cacheCreation1hInputTokens = cacheCreation1hInputTokens
        self.cacheCreationUnknownTTLInputTokens = cacheCreationUnknownTTLInputTokens
    }

    private enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case cachedInputTokens = "cached_input_tokens"
        case outputTokens = "output_tokens"
        case reasoningOutputTokens = "reasoning_output_tokens"
        case totalTokens = "total_tokens"
        case cacheCreation5mInputTokens = "cache_creation_5m_input_tokens"
        case cacheCreation1hInputTokens = "cache_creation_1h_input_tokens"
        case cacheCreationUnknownTTLInputTokens = "cache_creation_unknown_ttl_input_tokens"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        inputTokens = try c.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0
        cachedInputTokens = try c.decodeIfPresent(Int.self, forKey: .cachedInputTokens) ?? 0
        outputTokens = try c.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0
        reasoningOutputTokens = try c.decodeIfPresent(Int.self, forKey: .reasoningOutputTokens) ?? 0
        totalTokens = try c.decodeIfPresent(Int.self, forKey: .totalTokens) ?? 0
        cacheCreation5mInputTokens = try c.decodeIfPresent(Int.self, forKey: .cacheCreation5mInputTokens) ?? 0
        cacheCreation1hInputTokens = try c.decodeIfPresent(Int.self, forKey: .cacheCreation1hInputTokens) ?? 0
        cacheCreationUnknownTTLInputTokens = try c.decodeIfPresent(Int.self, forKey: .cacheCreationUnknownTTLInputTokens) ?? 0
    }

    /// Returns the larger cumulative snapshot field by field, preventing repeated
    /// `total_token_usage` records from being added together.
    func mergingCumulativeSnapshot(_ snapshot: TokenUsage) -> TokenUsage {
        TokenUsage(
            inputTokens: max(inputTokens, snapshot.inputTokens),
            cachedInputTokens: max(cachedInputTokens, snapshot.cachedInputTokens),
            outputTokens: max(outputTokens, snapshot.outputTokens),
            reasoningOutputTokens: max(reasoningOutputTokens, snapshot.reasoningOutputTokens),
            totalTokens: max(totalTokens, snapshot.totalTokens),
            cacheCreation5mInputTokens: max(cacheCreation5mInputTokens, snapshot.cacheCreation5mInputTokens),
            cacheCreation1hInputTokens: max(cacheCreation1hInputTokens, snapshot.cacheCreation1hInputTokens),
            cacheCreationUnknownTTLInputTokens: max(cacheCreationUnknownTTLInputTokens, snapshot.cacheCreationUnknownTTLInputTokens)
        )
    }

    mutating func add(_ delta: TokenUsage) {
        inputTokens = Self.saturatedSum(inputTokens, delta.inputTokens)
        cachedInputTokens = Self.saturatedSum(cachedInputTokens, delta.cachedInputTokens)
        outputTokens = Self.saturatedSum(outputTokens, delta.outputTokens)
        reasoningOutputTokens = Self.saturatedSum(reasoningOutputTokens, delta.reasoningOutputTokens)
        totalTokens = Self.saturatedSum(totalTokens, delta.totalTokens)
        cacheCreation5mInputTokens = Self.saturatedSum(cacheCreation5mInputTokens, delta.cacheCreation5mInputTokens)
        cacheCreation1hInputTokens = Self.saturatedSum(cacheCreation1hInputTokens, delta.cacheCreation1hInputTokens)
        cacheCreationUnknownTTLInputTokens = Self.saturatedSum(cacheCreationUnknownTTLInputTokens, delta.cacheCreationUnknownTTLInputTokens)
    }

    private static func saturatedSum(_ left: Int, _ right: Int) -> Int {
        let result = left.addingReportingOverflow(right)
        if result.overflow {
            return right >= 0 ? Int.max : Int.min
        }
        return result.partialValue
    }
}
