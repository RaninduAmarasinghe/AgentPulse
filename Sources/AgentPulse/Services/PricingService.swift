import Foundation

struct ModelRates: Codable, Equatable, Sendable {
    let inputPerMillion: Double
    let outputPerMillion: Double
    let cachedInputPerMillion: Double?
    let currency: String
    let source: String
    var cacheWritePerMillion: Double? = nil
    var cacheWrite1hPerMillion: Double? = nil
    var longContextThresholdTokens: Int? = nil
    var longContextInputPerMillion: Double? = nil
    var longContextCachedInputPerMillion: Double? = nil
    var longContextOutputPerMillion: Double? = nil
    var longContextCacheWritePerMillion: Double? = nil
    var longContextCacheWrite1hPerMillion: Double? = nil
    var providerID: String = "openai"
    var displayName: String? = nil
    var aliases: [String] = []
    var lastVerified: String? = nil
    var status: PricingAvailability = .unverified

    enum CodingKeys: String, CodingKey {
        case inputPerMillion, outputPerMillion, cachedInputPerMillion, currency, source
        case cacheWritePerMillion, cacheWrite1hPerMillion, longContextThresholdTokens, longContextInputPerMillion
        case longContextCachedInputPerMillion, longContextOutputPerMillion, longContextCacheWritePerMillion
        case longContextCacheWrite1hPerMillion, providerID, displayName, aliases, lastVerified, status
    }

    init(inputPerMillion: Double, outputPerMillion: Double, cachedInputPerMillion: Double?, currency: String, source: String, cacheWritePerMillion: Double? = nil, cacheWrite1hPerMillion: Double? = nil, longContextThresholdTokens: Int? = nil, longContextInputPerMillion: Double? = nil, longContextCachedInputPerMillion: Double? = nil, longContextOutputPerMillion: Double? = nil, longContextCacheWritePerMillion: Double? = nil, longContextCacheWrite1hPerMillion: Double? = nil, providerID: String = "openai", displayName: String? = nil, aliases: [String] = [], lastVerified: String? = nil, status: PricingAvailability = .unverified) {
        self.inputPerMillion = inputPerMillion
        self.outputPerMillion = outputPerMillion
        self.cachedInputPerMillion = cachedInputPerMillion
        self.currency = currency
        self.source = source
        self.cacheWritePerMillion = cacheWritePerMillion
        self.cacheWrite1hPerMillion = cacheWrite1hPerMillion
        self.longContextThresholdTokens = longContextThresholdTokens
        self.longContextInputPerMillion = longContextInputPerMillion
        self.longContextCachedInputPerMillion = longContextCachedInputPerMillion
        self.longContextOutputPerMillion = longContextOutputPerMillion
        self.longContextCacheWritePerMillion = longContextCacheWritePerMillion
        self.longContextCacheWrite1hPerMillion = longContextCacheWrite1hPerMillion
        self.providerID = providerID
        self.displayName = displayName
        self.aliases = aliases
        self.lastVerified = lastVerified
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        inputPerMillion = try c.decode(Double.self, forKey: .inputPerMillion)
        outputPerMillion = try c.decode(Double.self, forKey: .outputPerMillion)
        cachedInputPerMillion = try c.decodeIfPresent(Double.self, forKey: .cachedInputPerMillion)
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "USD"
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "Unverified"
        cacheWritePerMillion = try c.decodeIfPresent(Double.self, forKey: .cacheWritePerMillion)
        cacheWrite1hPerMillion = try c.decodeIfPresent(Double.self, forKey: .cacheWrite1hPerMillion)
        longContextThresholdTokens = try c.decodeIfPresent(Int.self, forKey: .longContextThresholdTokens)
        longContextInputPerMillion = try c.decodeIfPresent(Double.self, forKey: .longContextInputPerMillion)
        longContextCachedInputPerMillion = try c.decodeIfPresent(Double.self, forKey: .longContextCachedInputPerMillion)
        longContextOutputPerMillion = try c.decodeIfPresent(Double.self, forKey: .longContextOutputPerMillion)
        longContextCacheWritePerMillion = try c.decodeIfPresent(Double.self, forKey: .longContextCacheWritePerMillion)
        longContextCacheWrite1hPerMillion = try c.decodeIfPresent(Double.self, forKey: .longContextCacheWrite1hPerMillion)
        providerID = try c.decodeIfPresent(String.self, forKey: .providerID) ?? "openai"
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName)
        aliases = try c.decodeIfPresent([String].self, forKey: .aliases) ?? []
        lastVerified = try c.decodeIfPresent(String.self, forKey: .lastVerified)
        status = try c.decodeIfPresent(PricingAvailability.self, forKey: .status) ?? .unverified
    }
}

enum PricingAvailability: String, Codable, Sendable { case verified, unverified, unavailable }

struct ModelIdentifierResolver: Sendable {
    let rates: [String: ModelRates]

    func resolve(providerID: String, rawModelID: String) -> String? {
        let model = Self.normalize(rawModelID)
        if rates[model]?.providerID == providerID { return model }
        return rates.first { key, rate in
            rate.providerID == providerID && rate.aliases.contains(where: { Self.normalize($0) == model })
        }?.key
    }

    static func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

struct PricingCatalogue: Codable, Sendable {
    let version: Int
    let updatedAt: String
    let models: [String: ModelRates]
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
        "gpt-6-luna": ModelRates(inputPerMillion: 0.1, outputPerMillion: 0.5, cachedInputPerMillion: 0.01, currency: "USD", source: "https://developers.openai.com/api/docs/models/gpt-6-luna", cacheWritePerMillion: 0.125, displayName: "GPT-6 Luna", lastVerified: "2026-11-08", status: .verified),
        "gpt-5.6-terra": ModelRates(inputPerMillion: 2, outputPerMillion: 12, cachedInputPerMillion: 0.2, currency: "USD", source: "https://developers.openai.com/api/docs/models/gpt-5.6-terra", cacheWritePerMillion: 2.5, displayName: "GPT-5.6 Terra", lastVerified: "2026-11-08", status: .verified),
        "gpt-5.6-luna": ModelRates(inputPerMillion: 0.2, outputPerMillion: 1.2, cachedInputPerMillion: 0.02, currency: "USD", source: "https://developers.openai.com/api/docs/models/gpt-5.6-luna", cacheWritePerMillion: 0.25, displayName: "GPT-5.6 Luna", lastVerified: "2026-11-08", status: .verified),
        "gpt-5.6-sol": ModelRates(inputPerMillion: 4, outputPerMillion: 20, cachedInputPerMillion: 0.4, currency: "USD", source: "User-supplied rate catalog"),
        "gpt-5.3-codex": ModelRates(inputPerMillion: 1.75, outputPerMillion: 14, cachedInputPerMillion: 0.175, currency: "USD", source: "User-supplied rate catalog"),
        "chat-latest": ModelRates(inputPerMillion: 5, outputPerMillion: 30, cachedInputPerMillion: 0.5, currency: "USD", source: "User-supplied rate catalog"),
        "claude-opus-4-8": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 6.25, cacheWrite1hPerMillion: 10, providerID: "anthropic", displayName: "Claude Opus 4.8", lastVerified: "2026-11-08", status: .verified),
        "claude-opus-4-7": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 6.25, cacheWrite1hPerMillion: 10, providerID: "anthropic", displayName: "Claude Opus 4.7", lastVerified: "2026-11-08", status: .verified),
        "claude-opus-4-6": ModelRates(inputPerMillion: 5, outputPerMillion: 25, cachedInputPerMillion: 0.5, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 6.25, cacheWrite1hPerMillion: 10, providerID: "anthropic", displayName: "Claude Opus 4.6", lastVerified: "2026-11-08", status: .verified),
        "claude-opus-5-5": ModelRates(inputPerMillion: 4, outputPerMillion: 20, cachedInputPerMillion: 0.2, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 5, cacheWrite1hPerMillion: 8, providerID: "anthropic", displayName: "Claude Opus 5.5", lastVerified: "2026-11-08", status: .verified),
        "claude-sonnet-5-5": ModelRates(inputPerMillion: 2, outputPerMillion: 10, cachedInputPerMillion: 0.1, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 2.5, cacheWrite1hPerMillion: 4, providerID: "anthropic", displayName: "Claude Sonnet 5.5", lastVerified: "2026-11-08", status: .verified),
        "claude-haiku-5-5": ModelRates(inputPerMillion: 0.1, outputPerMillion: 0.5, cachedInputPerMillion: 0.01, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 0.125, cacheWrite1hPerMillion: 0.2, longContextThresholdTokens: 100_000, longContextInputPerMillion: 0.5, longContextCachedInputPerMillion: 0.05, longContextOutputPerMillion: 2.5, longContextCacheWritePerMillion: 0.625, longContextCacheWrite1hPerMillion: 1, providerID: "anthropic", displayName: "Claude Haiku 5.5", lastVerified: "2026-11-08", status: .verified),
        "claude-fable-5-1": ModelRates(inputPerMillion: 10, outputPerMillion: 50, cachedInputPerMillion: 0.25, currency: "USD", source: "https://platform.claude.com/docs/en/about-claude/pricing", cacheWritePerMillion: 12.5, cacheWrite1hPerMillion: 20, providerID: "anthropic", displayName: "Claude Fable 5.1", lastVerified: "2026-11-08", status: .verified),
    ]

    func estimate(usage: TokenUsage, model: String) -> Double? {
        guard let key = ModelIdentifierResolver(rates: rates).resolve(providerID: "openai", rawModelID: model), let rate = rates[key], rate.status == .verified || rate.status == .unverified else { return nil }
        let cached = min(max(usage.cachedInputTokens, 0), max(usage.inputTokens, 0))
        let uncached = max(usage.inputTokens - cached, 0)
        let cachedRate = rate.cachedInputPerMillion ?? rate.inputPerMillion
        return (Double(uncached) * rate.inputPerMillion
            + Double(cached) * cachedRate
            + Double(max(usage.outputTokens, 0)) * rate.outputPerMillion) / 1_000_000
    }

    func resolvedModelID(_ model: String) -> String? {
        ModelIdentifierResolver(rates: rates).resolve(providerID: "openai", rawModelID: model)
    }

    func resolvedModelID(_ model: String, providerID: String) -> String? {
        ModelIdentifierResolver(rates: rates).resolve(providerID: providerID, rawModelID: model)
    }

    func estimate(usage: TokenUsage, model: String, providerID: String) -> Double? {
        guard let key = ModelIdentifierResolver(rates: rates).resolve(providerID: providerID, rawModelID: model),
              let rate = rates[key], rate.status != .unavailable else { return nil }
        guard usage.cacheCreationUnknownTTLInputTokens == 0 else { return nil }
        if usage.cacheCreation5mInputTokens > 0 && rate.cacheWritePerMillion == nil { return nil }
        if usage.cacheCreation1hInputTokens > 0 && rate.cacheWrite1hPerMillion == nil { return nil }
        let cached: Int
        let uncached: Int
        if providerID == "anthropic" {
            // Anthropic's input_tokens excludes cache reads; Codex input_tokens
            // includes cached input, so only Codex subtracts it from input.
            cached = max(usage.cachedInputTokens, 0)
            uncached = max(usage.inputTokens, 0)
        } else {
            cached = min(max(usage.cachedInputTokens, 0), max(usage.inputTokens, 0))
            uncached = max(usage.inputTokens - cached, 0)
        }
        let promptTokens = uncached + cached + usage.cacheCreationInputTokens
        let usesLongContextRates = rate.longContextThresholdTokens.map { promptTokens > $0 } ?? false
        let inputRate = usesLongContextRates ? (rate.longContextInputPerMillion ?? rate.inputPerMillion) : rate.inputPerMillion
        let cachedRate = usesLongContextRates
            ? (rate.longContextCachedInputPerMillion ?? rate.cachedInputPerMillion ?? rate.inputPerMillion)
            : (rate.cachedInputPerMillion ?? rate.inputPerMillion)
        let write5mRate = usesLongContextRates ? (rate.longContextCacheWritePerMillion ?? rate.cacheWritePerMillion ?? 0) : (rate.cacheWritePerMillion ?? 0)
        let write1hRate = usesLongContextRates ? (rate.longContextCacheWrite1hPerMillion ?? rate.cacheWrite1hPerMillion ?? 0) : (rate.cacheWrite1hPerMillion ?? 0)
        let actualWriteCost = Double(max(usage.cacheCreation5mInputTokens, 0)) * write5mRate
            + Double(max(usage.cacheCreation1hInputTokens, 0)) * write1hRate
        let outputRate = usesLongContextRates ? (rate.longContextOutputPerMillion ?? rate.outputPerMillion) : rate.outputPerMillion
        return (Double(uncached) * inputRate + Double(cached) * cachedRate + actualWriteCost + Double(max(usage.outputTokens, 0)) * outputRate) / 1_000_000
    }

    func hasRate(for model: String?) -> Bool {
        guard let model else { return false }
        return rates[model] != nil
    }
}
