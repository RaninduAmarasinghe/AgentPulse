import Foundation

struct ModelRates: Codable, Equatable, Sendable {
    let inputPerMillion: Double
    let outputPerMillion: Double
    let cachedInputPerMillion: Double?
    let currency: String
    let source: String
}

/// Applies the built-in API-equivalent rate catalog to models detected in local
/// agent logs. A missing model rate keeps its estimate unavailable.
struct ModelPricingService: Sendable {
    let rates: [String: ModelRates]

    /// Rate catalog supplied by the user on 2026-11-08.
    static let suppliedRateCatalog: [String: ModelRates] = [
        "gpt-6-astra": ModelRates(inputPerMillion: 10, outputPerMillion: 50, cachedInputPerMillion: 1, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-6.1-sol": ModelRates(inputPerMillion: 2, outputPerMillion: 10, cachedInputPerMillion: 0.1, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-6.1-terra": ModelRates(inputPerMillion: 1, outputPerMillion: 5, cachedInputPerMillion: 0.05, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-6-luna": ModelRates(inputPerMillion: 0.1, outputPerMillion: 0.5, cachedInputPerMillion: 0.01, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-5.6-terra": ModelRates(inputPerMillion: 2, outputPerMillion: 12, cachedInputPerMillion: 0.2, currency: "USD", source: "https://developers.openai.com/api/docs/models/gpt-5.6-terra · verified 2026-11-08"),
        "gpt-5.6-luna": ModelRates(inputPerMillion: 0.2, outputPerMillion: 1.2, cachedInputPerMillion: 0.02, currency: "USD", source: "https://developers.openai.com/api/docs/models/gpt-5.6-luna · verified 2026-11-08"),
        "gpt-5.6-sol": ModelRates(inputPerMillion: 4, outputPerMillion: 20, cachedInputPerMillion: 0.4, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-5.3-codex": ModelRates(inputPerMillion: 1.75, outputPerMillion: 14, cachedInputPerMillion: 0.175, currency: "USD", source: "User-supplied rate catalog"),
        "chat-latest": ModelRates(inputPerMillion: 5, outputPerMillion: 30, cachedInputPerMillion: 0.5, currency: "USD", source: "User-supplied rate catalog"),
        "claude-sonnet-5-5": ModelRates(inputPerMillion: 2, outputPerMillion: 10, cachedInputPerMillion: 0.1, currency: "USD", source: "User-supplied rate catalog"),
        "claude-opus-5-5": ModelRates(inputPerMillion: 4, outputPerMillion: 20, cachedInputPerMillion: 0.2, currency: "USD", source: "User-supplied rate catalog"),
        "claude-opus-4-8": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "User-supplied rate catalog"),
        "claude-opus-4-7": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "User-supplied rate catalog"),
        "claude-opus-4-6": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "User-supplied rate catalog"),
    ]

    func estimate(usage: TokenUsage, model: String) -> Double? {
        guard let rate = rates[model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] else { return nil }
        let cached = min(max(usage.cachedInputTokens, 0), max(usage.inputTokens, 0))
        let uncached = max(usage.inputTokens - cached, 0)
        let cachedRate = rate.cachedInputPerMillion ?? rate.inputPerMillion
        return (Double(uncached) * rate.inputPerMillion
            + Double(cached) * cachedRate
            + Double(max(usage.outputTokens, 0)) * rate.outputPerMillion) / 1_000_000
    }

    func resolvedModelID(_ model: String) -> String? {
        let normalized = model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return rates[normalized] == nil ? nil : normalized
    }

    func hasRate(for model: String?) -> Bool {
        guard let model else { return false }
        return rates[model] != nil
    }
}
