import Foundation

struct ModelRates: Equatable, Sendable {
    let inputPerMillion: Double
    let outputPerMillion: Double
    let cachedInputPerMillion: Double?
    let currency: String
    let source: String
}

/// Explicitly configured rates only. An empty service keeps estimates unavailable.
struct ModelPricingService: Sendable {
    let rates: [String: ModelRates]

    func estimate(usage: TokenUsage, model: String) -> Double? {
        guard let rate = rates[model] else { return nil }
        let cached = min(max(usage.cachedInputTokens, 0), max(usage.inputTokens, 0))
        let uncached = max(usage.inputTokens - cached, 0)
        let cachedRate = rate.cachedInputPerMillion ?? rate.inputPerMillion
        return (Double(uncached) * rate.inputPerMillion
            + Double(cached) * cachedRate
            + Double(max(usage.outputTokens, 0)) * rate.outputPerMillion) / 1_000_000
    }
}
