import Foundation

struct CostTracker {

    /// Calculates estimated API-equivalent cost in USD.
    func calculateCost(
        usage: TokenUsage,
        pricing: ModelPricing
    ) -> Double {

        let cachedTokens = max(0, usage.cachedInputTokens)

        let uncachedTokens = max(
            0,
            usage.inputTokens - cachedTokens
        )

        let inputCost =
            Double(uncachedTokens) * pricing.inputPrice / 1_000_000

        let cachedCost =
            Double(cachedTokens) * pricing.cachedInputPrice / 1_000_000

        let outputCost =
            Double(max(0, usage.outputTokens)) * pricing.outputPrice / 1_000_000

        return inputCost + cachedCost + outputCost
    }
}
