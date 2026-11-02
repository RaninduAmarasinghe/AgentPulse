import Foundation

/// Token counters reported by Codex. Values represent counts, not costs.
struct TokenUsage: Codable, Equatable, Sendable {
    var inputTokens: Int
    var cachedInputTokens: Int
    var outputTokens: Int
    var reasoningOutputTokens: Int
    var totalTokens: Int

    init(
        inputTokens: Int = 0,
        cachedInputTokens: Int = 0,
        outputTokens: Int = 0,
        reasoningOutputTokens: Int = 0,
        totalTokens: Int = 0
    ) {
        self.inputTokens = inputTokens
        self.cachedInputTokens = cachedInputTokens
        self.outputTokens = outputTokens
        self.reasoningOutputTokens = reasoningOutputTokens
        self.totalTokens = totalTokens
    }

    private enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case cachedInputTokens = "cached_input_tokens"
        case outputTokens = "output_tokens"
        case reasoningOutputTokens = "reasoning_output_tokens"
        case totalTokens = "total_tokens"
    }

    /// Returns the larger cumulative snapshot field by field, preventing repeated
    /// `total_token_usage` records from being added together.
    func mergingCumulativeSnapshot(_ snapshot: TokenUsage) -> TokenUsage {
        TokenUsage(
            inputTokens: max(inputTokens, snapshot.inputTokens),
            cachedInputTokens: max(cachedInputTokens, snapshot.cachedInputTokens),
            outputTokens: max(outputTokens, snapshot.outputTokens),
            reasoningOutputTokens: max(reasoningOutputTokens, snapshot.reasoningOutputTokens),
            totalTokens: max(totalTokens, snapshot.totalTokens)
        )
    }

    mutating func add(_ delta: TokenUsage) {
        inputTokens = Self.saturatedSum(inputTokens, delta.inputTokens)
        cachedInputTokens = Self.saturatedSum(cachedInputTokens, delta.cachedInputTokens)
        outputTokens = Self.saturatedSum(outputTokens, delta.outputTokens)
        reasoningOutputTokens = Self.saturatedSum(reasoningOutputTokens, delta.reasoningOutputTokens)
        totalTokens = Self.saturatedSum(totalTokens, delta.totalTokens)
    }

    private static func saturatedSum(_ left: Int, _ right: Int) -> Int {
        let result = left.addingReportingOverflow(right)
        if result.overflow {
            return right >= 0 ? Int.max : Int.min
        }
        return result.partialValue
    }
}
