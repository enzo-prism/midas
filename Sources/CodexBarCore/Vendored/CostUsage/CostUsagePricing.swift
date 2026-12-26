import Foundation

enum CostUsagePricing {
    private static let codexPriorityInputTokenLimit = 272_000

    struct CodexPricing {
        let inputCostPerToken: Double
        let outputCostPerToken: Double
        let cacheReadInputCostPerToken: Double?
        let displayLabel: String?

        let thresholdTokens: Int?
        let inputCostPerTokenAboveThreshold: Double?
        let outputCostPerTokenAboveThreshold: Double?
        let cacheReadInputCostPerTokenAboveThreshold: Double?
        let priorityInputCostPerToken: Double?
        let priorityOutputCostPerToken: Double?
        let priorityCacheReadInputCostPerToken: Double?

        init(
            inputCostPerToken: Double,
            outputCostPerToken: Double,
            cacheReadInputCostPerToken: Double?,
            displayLabel: String?,
            thresholdTokens: Int? = nil,
            inputCostPerTokenAboveThreshold: Double? = nil,
            outputCostPerTokenAboveThreshold: Double? = nil,
            cacheReadInputCostPerTokenAboveThreshold: Double? = nil,
            priorityInputCostPerToken: Double? = nil,
            priorityOutputCostPerToken: Double? = nil,
            priorityCacheReadInputCostPerToken: Double? = nil)
        {
            self.inputCostPerToken = inputCostPerToken
            self.outputCostPerToken = outputCostPerToken
            self.cacheReadInputCostPerToken = cacheReadInputCostPerToken
            self.displayLabel = displayLabel
            self.thresholdTokens = thresholdTokens
            self.inputCostPerTokenAboveThreshold = inputCostPerTokenAboveThreshold
            self.outputCostPerTokenAboveThreshold = outputCostPerTokenAboveThreshold
            self.cacheReadInputCostPerTokenAboveThreshold = cacheReadInputCostPerTokenAboveThreshold
            self.priorityInputCostPerToken = priorityInputCostPerToken
            self.priorityOutputCostPerToken = priorityOutputCostPerToken
            self.priorityCacheReadInputCostPerToken = priorityCacheReadInputCostPerToken
        }
    }

    struct ClaudePricing {
        let inputCostPerToken: Double
        let outputCostPerToken: Double
        let cacheCreationInputCostPerToken: Double
        let cacheReadInputCostPerToken: Double

        let thresholdTokens: Int?
        let inputCostPerTokenAboveThreshold: Double?
        let outputCostPerTokenAboveThreshold: Double?
        let cacheCreationInputCostPerTokenAboveThreshold: Double?
        let cacheReadInputCostPerTokenAboveThreshold: Double?
    }

    /// z.ai cost is an *estimate*: the z.ai model-usage API exposes aggregate per-model token
    /// counts (no input/output split, no real billing). We price each model with a single blended
    /// USD-per-token rate derived from public z.ai/Zhipu list pricing. Built-ins are a fallback;
    /// models.dev (provider id `zai`) wins when available so rates stay current.
    struct ZaiPricing {
        let costPerToken: Double
        let displayLabel: String?
    }

    /// Which Meta Model API tier priced a bucket of Muse tokens.
    enum MetaPricingTier: String, Sendable {
        case contributor
        case standard
    }

    /// Meta (Muse Spark) USD-per-token rates, from Meta's public Model API pricing.
    ///
    /// Contributor tier (data-sharing consent): $0.10/M input, $0.20/M output,
    /// $0.002/M cached input. Standard tier: $1.25/M input, $4.25/M output,
    /// $0.15/M cached input. Reasoning tokens bill at the output rate.
    /// Verify against https://dev.meta.ai/docs before tightening.
    struct MetaPricing: Sendable, Equatable {
        let inputCostPerToken: Double
        let outputCostPerToken: Double
        let cacheReadInputCostPerToken: Double
        let tier: MetaPricingTier
        let displayLabel: String

        static let contributor = MetaPricing(
            inputCostPerToken: 1.0e-7,
            outputCostPerToken: 2.0e-7,
            cacheReadInputCostPerToken: 2.0e-9,
            tier: .contributor,
            displayLabel: "Contributor $0.10/$0.20 per 1M in/out")

        static let standard = MetaPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 4.25e-6,
            cacheReadInputCostPerToken: 1.5e-7,
            tier: .standard,
            displayLabel: "Standard $1.25/$4.25 per 1M in/out")
    }

    /// Classifies one Muse model id into a pricing tier. Contributor builds carry
    /// "contributor" in the name (e.g. `muse-spark-1.3-contributor`); other Muse
    /// models price at the standard tier. Unknown models return nil (unpriced).
    static func metaPricingTier(forModel raw: String) -> MetaPricingTier? {
        let model = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !model.isEmpty else { return nil }
        if model.contains("contributor") {
            return .contributor
        }
        if model.contains("muse-spark") || model.contains("muse") {
            return .standard
        }
        return nil
    }

    /// Tier for a day's model mix. Prices only when every reported model agrees;
    /// mixed or unknown mixes return nil so estimates never silently misattribute.
    static func metaPricingTier(forModels models: [String]) -> MetaPricingTier? {
        let tiers = models.compactMap { self.metaPricingTier(forModel: $0) }
        guard !models.isEmpty, tiers.count == models.count else { return nil }
        guard let first = tiers.first, tiers.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    static func metaPricing(for tier: MetaPricingTier) -> MetaPricing {
        switch tier {
        case .contributor:
            .contributor
        case .standard:
            .standard
        }
    }

    /// USD cost for token buckets at a Meta tier. Reasoning bills at output rate.
    static func metaCost(
        inputTokens: Int,
        outputTokens: Int,
        reasoningTokens: Int,
        cacheReadTokens: Int,
        tier: MetaPricingTier) -> Double
    {
        let pricing = self.metaPricing(for: tier)
        return Double(max(0, inputTokens)) * pricing.inputCostPerToken
            + Double(max(0, outputTokens + reasoningTokens)) * pricing.outputCostPerToken
            + Double(max(0, cacheReadTokens)) * pricing.cacheReadInputCostPerToken
    }

    private static let codex: [String: CodexPricing] = [
        "gpt-5": CodexPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            displayLabel: nil),
        "gpt-5-codex": CodexPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            displayLabel: nil),
        "gpt-5-mini": CodexPricing(
            inputCostPerToken: 2.5e-7,
            outputCostPerToken: 2e-6,
            cacheReadInputCostPerToken: 2.5e-8,
            displayLabel: nil),
        "gpt-5-nano": CodexPricing(
            inputCostPerToken: 5e-8,
            outputCostPerToken: 4e-7,
            cacheReadInputCostPerToken: 5e-9,
            displayLabel: nil),
        "gpt-5-pro": CodexPricing(
            inputCostPerToken: 1.5e-5,
            outputCostPerToken: 1.2e-4,
            cacheReadInputCostPerToken: nil,
            displayLabel: nil),
        "gpt-5.1": CodexPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            displayLabel: nil),
        "gpt-5.1-codex": CodexPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            displayLabel: nil),
        "gpt-5.1-codex-max": CodexPricing(
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            displayLabel: nil),
        "gpt-5.1-codex-mini": CodexPricing(
            inputCostPerToken: 2.5e-7,
            outputCostPerToken: 2e-6,
            cacheReadInputCostPerToken: 2.5e-8,
            displayLabel: nil),
        "gpt-5.2": CodexPricing(
            inputCostPerToken: 1.75e-6,
            outputCostPerToken: 1.4e-5,
            cacheReadInputCostPerToken: 1.75e-7,
            displayLabel: nil),
        "gpt-5.2-codex": CodexPricing(
            inputCostPerToken: 1.75e-6,
            outputCostPerToken: 1.4e-5,
            cacheReadInputCostPerToken: 1.75e-7,
            displayLabel: nil),
        "gpt-5.2-pro": CodexPricing(
            inputCostPerToken: 2.1e-5,
            outputCostPerToken: 1.68e-4,
            cacheReadInputCostPerToken: nil,
            displayLabel: nil),
        "gpt-5.3-codex": CodexPricing(
            inputCostPerToken: 1.75e-6,
            outputCostPerToken: 1.4e-5,
            cacheReadInputCostPerToken: 1.75e-7,
            displayLabel: nil),
        "gpt-5.3-codex-spark": CodexPricing(
            inputCostPerToken: 0,
            outputCostPerToken: 0,
            cacheReadInputCostPerToken: 0,
            displayLabel: "Research Preview"),
        "gpt-5.4": CodexPricing(
            inputCostPerToken: 2.5e-6,
            outputCostPerToken: 1.5e-5,
            cacheReadInputCostPerToken: 2.5e-7,
            displayLabel: nil,
            thresholdTokens: 272_000,
            inputCostPerTokenAboveThreshold: 5e-6,
            outputCostPerTokenAboveThreshold: 2.25e-5,
            cacheReadInputCostPerTokenAboveThreshold: 5e-7,
            priorityInputCostPerToken: 5e-6,
            priorityOutputCostPerToken: 3e-5,
            priorityCacheReadInputCostPerToken: 5e-7),
        "gpt-5.4-mini": CodexPricing(
            inputCostPerToken: 7.5e-7,
            outputCostPerToken: 4.5e-6,
            cacheReadInputCostPerToken: 7.5e-8,
            displayLabel: nil,
            priorityInputCostPerToken: 1.5e-6,
            priorityOutputCostPerToken: 9e-6,
            priorityCacheReadInputCostPerToken: 1.5e-7),
        "gpt-5.4-nano": CodexPricing(
            inputCostPerToken: 2e-7,
            outputCostPerToken: 1.25e-6,
            cacheReadInputCostPerToken: 2e-8,
            displayLabel: nil),
        "gpt-5.4-pro": CodexPricing(
            inputCostPerToken: 3e-5,
            outputCostPerToken: 1.8e-4,
            cacheReadInputCostPerToken: nil,
            displayLabel: nil),
        "gpt-5.5": CodexPricing(
            inputCostPerToken: 5e-6,
            outputCostPerToken: 3e-5,
            cacheReadInputCostPerToken: 5e-7,
            displayLabel: nil,
            thresholdTokens: 272_000,
            inputCostPerTokenAboveThreshold: 1e-5,
            outputCostPerTokenAboveThreshold: 4.5e-5,
            cacheReadInputCostPerTokenAboveThreshold: 1e-6,
            priorityInputCostPerToken: 1.25e-5,
            priorityOutputCostPerToken: 7.5e-5,
            priorityCacheReadInputCostPerToken: 1.25e-6),
        "gpt-5.5-pro": CodexPricing(
            inputCostPerToken: 3e-5,
            outputCostPerToken: 1.8e-4,
            cacheReadInputCostPerToken: nil,
            displayLabel: nil),
    ]

    static func codexBuiltInPricingFingerprint() -> String {
        var parts = ["priorityInputTokenLimit=\(self.codexPriorityInputTokenLimit)"]
        for model in self.codex.keys.sorted() {
            guard let pricing = self.codex[model] else { continue }
            parts.append([
                "model=\(model)",
                self.optionalPricingFingerprint(pricing.inputCostPerToken),
                self.optionalPricingFingerprint(pricing.outputCostPerToken),
                self.optionalPricingFingerprint(pricing.cacheReadInputCostPerToken),
                pricing.displayLabel ?? "nil",
                pricing.thresholdTokens.map(String.init) ?? "nil",
                self.optionalPricingFingerprint(pricing.inputCostPerTokenAboveThreshold),
                self.optionalPricingFingerprint(pricing.outputCostPerTokenAboveThreshold),
                self.optionalPricingFingerprint(pricing.cacheReadInputCostPerTokenAboveThreshold),
                self.optionalPricingFingerprint(pricing.priorityInputCostPerToken),
                self.optionalPricingFingerprint(pricing.priorityOutputCostPerToken),
                self.optionalPricingFingerprint(pricing.priorityCacheReadInputCostPerToken),
            ].joined(separator: "|"))
        }
        return parts.joined(separator: "\n")
    }

    private static func optionalPricingFingerprint(_ value: Double?) -> String {
        guard let value else { return "nil" }
        return String(format: "%.17g", value)
    }

    /// Blended USD-per-token rates for z.ai/Zhipu GLM models.
    ///
    /// Values are approximate, computed from z.ai's public USD list prices (roughly a 75/25
    /// input/output token mix typical of agentic coding traffic). Free tier models are priced 0.
    /// Verify against https://z.ai/pricing or https://open.bigmodel.cn/pricing before tightening;
    /// the `zaiBuiltInPricingFingerprint` + models.dev upstream path handle corrections.
    private static let zai: [String: ZaiPricing] = [
        "glm-4.6": ZaiPricing(costPerToken: 1.0e-6, displayLabel: nil),
        "glm-4-6": ZaiPricing(costPerToken: 1.0e-6, displayLabel: nil),
        "glm-4.5": ZaiPricing(costPerToken: 1.0e-6, displayLabel: nil),
        "glm-4-5": ZaiPricing(costPerToken: 1.0e-6, displayLabel: nil),
        "glm-4.5-air": ZaiPricing(costPerToken: 2.0e-7, displayLabel: nil),
        "glm-4-5-air": ZaiPricing(costPerToken: 2.0e-7, displayLabel: nil),
        "glm-4-plus": ZaiPricing(costPerToken: 7.0e-7, displayLabel: nil),
        "glm-4-air": ZaiPricing(costPerToken: 1.0e-7, displayLabel: nil),
        "glm-4-long": ZaiPricing(costPerToken: 1.0e-7, displayLabel: nil),
        "glm-4v": ZaiPricing(costPerToken: 7.0e-7, displayLabel: nil),
        "glm-4v-flash": ZaiPricing(costPerToken: 0, displayLabel: "Free"),
        "glm-4-flash": ZaiPricing(costPerToken: 0, displayLabel: "Free"),
        "glm-4-flashx": ZaiPricing(costPerToken: 0, displayLabel: "Free"),
    ]

    static func zaiBuiltInPricingFingerprint() -> String {
        var parts: [String] = []
        for model in self.zai.keys.sorted() {
            guard let pricing = self.zai[model] else { continue }
            parts.append([
                "model=\(model)",
                self.optionalPricingFingerprint(pricing.costPerToken),
                pricing.displayLabel ?? "nil",
            ].joined(separator: "|"))
        }
        return parts.joined(separator: "\n")
    }

    private static let codexModelsDevProviderID = "openai"
    private static let zaiModelsDevProviderID = "zai"

    static func normalizeCodexModel(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("openai/") {
            trimmed = String(trimmed.dropFirst("openai/".count))
        }

        if self.codex[trimmed] != nil {
            return trimmed
        }

        if let datedSuffix = trimmed.range(of: #"-\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) {
            let base = String(trimmed[..<datedSuffix.lowerBound])
            if self.codex[base] != nil {
                return base
            }
        }
        return trimmed
    }

    static func codexDisplayLabel(model: String) -> String? {
        let key = self.normalizeCodexModel(model)
        return self.codex[key]?.displayLabel
    }

    static func zaiDisplayLabel(model: String) -> String? {
        let key = self.normalizeZaiModel(model)
        return self.zai[key]?.displayLabel
    }

    /// Normalizes a z.ai/Zhipu model id to a built-in table key.
    /// Handles `zhipu/`, `zai/` prefixes and dated snapshot suffixes. The table lists both
    /// dot and dash variants (e.g. `glm-4.6` and `glm-4-6`), so no separator swapping is needed.
    static func normalizeZaiModel(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("zhipu/") {
            trimmed = String(trimmed.dropFirst("zhipu/".count))
        } else if trimmed.lowercased().hasPrefix("zai/") {
            trimmed = String(trimmed.dropFirst("zai/".count))
        }

        if self.zai[trimmed] != nil {
            return trimmed
        }

        // Snapshot/dated suffixes, e.g. glm-4.6-20260101.
        if let datedSuffix = trimmed.range(of: #"-\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) {
            let base = String(trimmed[..<datedSuffix.lowerBound])
            if self.zai[base] != nil {
                return base
            }
        }

        return trimmed
    }

    static func codexCostUSD(
        model: String,
        inputTokens: Int,
        cachedInputTokens: Int,
        outputTokens: Int,
        modelsDevCatalog: ModelsDevCatalog? = nil,
        modelsDevCacheRoot: URL? = nil) -> Double?
    {
        let key = self.normalizeCodexModel(model)
        if let lookup = self.modelsDevLookup(
            providerID: self.codexModelsDevProviderID,
            model: model,
            catalog: modelsDevCatalog,
            cacheRoot: modelsDevCacheRoot)
        {
            return self.codexCostUSD(
                pricing: lookup.pricing,
                thresholdTokens: self.codex[key]?.thresholdTokens,
                inputTokens: inputTokens,
                cachedInputTokens: cachedInputTokens,
                outputTokens: outputTokens)
        }

        guard let pricing = self.codex[key] else { return nil }
        return self.codexCostUSD(
            pricing: pricing,
            inputTokens: inputTokens,
            cachedInputTokens: cachedInputTokens,
            outputTokens: outputTokens)
    }

    /// API Fast (priority) multipliers for models whose priority rates are not in the built-in
    /// table, so their standard price can come from models.dev. From OpenAI's pricing page.
    static func codexAPIFastMultiplier(model: String) -> Double? {
        switch self.normalizeCodexModel(model) {
        case "gpt-5.6-sol", "gpt-5.6-terra", "gpt-5.6-luna", "gpt-6-astra", "gpt-6.1-sol": 2
        default: nil
        }
    }

    private static func codexAPIFastAllowsLongContext(model: String) -> Bool {
        switch self.normalizeCodexModel(model) {
        case "gpt-6-astra", "gpt-6.1-sol": true
        default: false
        }
    }

    /// Cost of a Fast request: the built-in priority rates when the model has them, otherwise the
    /// standard cost times the model's Fast multiplier. Nil when no Fast price is known, which
    /// callers price at the standard rate.
    static func codexFastCostUSD(
        model: String,
        inputTokens: Int,
        cachedInputTokens: Int = 0,
        outputTokens: Int,
        baseCost: Double?) -> Double?
    {
        if let builtIn = self.codexPriorityCostUSD(
            model: model,
            inputTokens: inputTokens,
            cachedInputTokens: cachedInputTokens,
            outputTokens: outputTokens)
        {
            return builtIn
        }
        guard let baseCost, let multiplier = self.codexAPIFastMultiplier(model: model) else { return nil }
        if max(0, inputTokens) > self.codexPriorityInputTokenLimit,
           !self.codexAPIFastAllowsLongContext(model: model)
        {
            return nil
        }
        return baseCost * multiplier
    }

    static func codexPriorityCostUSD(
        model: String,
        inputTokens: Int,
        cachedInputTokens: Int = 0,
        outputTokens: Int) -> Double?
    {
        let key = self.normalizeCodexModel(model)
        guard let pricing = self.codex[key],
              let priorityInputCostPerToken = pricing.priorityInputCostPerToken,
              let priorityOutputCostPerToken = pricing.priorityOutputCostPerToken
        else { return nil }
        if max(0, inputTokens) > self.codexPriorityInputTokenLimit {
            return nil
        }

        let priorityPricing = CodexPricing(
            inputCostPerToken: priorityInputCostPerToken,
            outputCostPerToken: priorityOutputCostPerToken,
            cacheReadInputCostPerToken: pricing.priorityCacheReadInputCostPerToken,
            displayLabel: nil)
        return self.codexCostUSD(
            pricing: priorityPricing,
            inputTokens: inputTokens,
            cachedInputTokens: cachedInputTokens,
            outputTokens: outputTokens)
    }

    private static func codexCostUSD(
        pricing: CodexPricing,
        inputTokens: Int,
        cachedInputTokens: Int,
        outputTokens: Int) -> Double
    {
        let cached = min(max(0, cachedInputTokens), max(0, inputTokens))
        let nonCached = max(0, inputTokens - cached)
        let cachedRate = pricing.cacheReadInputCostPerToken ?? pricing.inputCostPerToken

        let usesLongContextRates = pricing.thresholdTokens.map { max(0, inputTokens) > $0 } ?? false
        let inputRate = usesLongContextRates
            ? pricing.inputCostPerTokenAboveThreshold ?? pricing.inputCostPerToken
            : pricing.inputCostPerToken
        let cachedInputRate = usesLongContextRates
            ? pricing.cacheReadInputCostPerTokenAboveThreshold ?? cachedRate
            : cachedRate
        let outputRate = usesLongContextRates
            ? pricing.outputCostPerTokenAboveThreshold ?? pricing.outputCostPerToken
            : pricing.outputCostPerToken

        return (Double(nonCached) * inputRate)
            + (Double(cached) * cachedInputRate)
            + (Double(max(0, outputTokens)) * outputRate)
    }

    private static func codexCostUSD(
        pricing: ModelsDevPricingInfo,
        thresholdTokens: Int? = nil,
        inputTokens: Int,
        cachedInputTokens: Int,
        outputTokens: Int) -> Double
    {
        self.codexCostUSD(
            pricing: self.codexPricing(from: pricing, thresholdTokens: thresholdTokens),
            inputTokens: inputTokens,
            cachedInputTokens: cachedInputTokens,
            outputTokens: outputTokens)
    }

    private static func codexPricing(from pricing: ModelsDevPricingInfo, thresholdTokens: Int?) -> CodexPricing {
        CodexPricing(
            inputCostPerToken: pricing.inputCostPerToken,
            outputCostPerToken: pricing.outputCostPerToken,
            cacheReadInputCostPerToken: pricing.cacheReadInputCostPerToken,
            displayLabel: nil,
            thresholdTokens: thresholdTokens ?? pricing.thresholdTokens,
            inputCostPerTokenAboveThreshold: pricing.inputCostPerTokenAboveThreshold,
            outputCostPerTokenAboveThreshold: pricing.outputCostPerTokenAboveThreshold,
            cacheReadInputCostPerTokenAboveThreshold: pricing.cacheReadInputCostPerTokenAboveThreshold)
    }

    /// Every rate `codexCostUSD` and `codexFastCostUSD` can apply to one model. Cached Codex costs stay
    /// valid while this is unchanged, whatever else moved in the models.dev catalog.
    static func codexPriceKey(model: String, modelsDevCatalog: ModelsDevCatalog?) -> String {
        let builtIn = self.codex[self.normalizeCodexModel(model)]
        let listed = modelsDevCatalog?.pricing(providerID: self.codexModelsDevProviderID, modelID: model)?.pricing
        let pricing = listed.map { self.codexPricing(from: $0, thresholdTokens: builtIn?.thresholdTokens) } ?? builtIn
        return [
            self.optionalPricingFingerprint(pricing?.inputCostPerToken),
            self.optionalPricingFingerprint(pricing?.outputCostPerToken),
            self.optionalPricingFingerprint(pricing?.cacheReadInputCostPerToken),
            pricing?.thresholdTokens.map(String.init) ?? "nil",
            self.optionalPricingFingerprint(pricing?.inputCostPerTokenAboveThreshold),
            self.optionalPricingFingerprint(pricing?.outputCostPerTokenAboveThreshold),
            self.optionalPricingFingerprint(pricing?.cacheReadInputCostPerTokenAboveThreshold),
            self.optionalPricingFingerprint(builtIn?.priorityInputCostPerToken),
            self.optionalPricingFingerprint(builtIn?.priorityOutputCostPerToken),
            self.optionalPricingFingerprint(builtIn?.priorityCacheReadInputCostPerToken),
            self.optionalPricingFingerprint(self.codexAPIFastMultiplier(model: model)),
            String(self.codexAPIFastAllowsLongContext(model: model)),
            String(self.codexPriorityInputTokenLimit),
        ].joined(separator: "|")
    }

    static func modelsDevCatalog(now: Date = Date(), cacheRoot: URL? = nil) -> ModelsDevCatalog? {
        ModelsDevCache.load(now: now, cacheRoot: cacheRoot).artifact?.catalog
    }

    /// Estimated z.ai cost from aggregate per-model token counts.
    ///
    /// z.ai's model-usage API exposes only total tokens per model (no input/output split), so the
    /// estimate uses a single blended USD-per-token rate. Returns `nil` for unknown models so
    /// callers do not invent cost; free models return `0`.
    static func zaiCostUSD(
        model: String,
        totalTokens: Int,
        modelsDevCatalog: ModelsDevCatalog? = nil,
        modelsDevCacheRoot: URL? = nil) -> Double?
    {
        if let lookup = self.modelsDevLookup(
            providerID: self.zaiModelsDevProviderID,
            model: model,
            catalog: modelsDevCatalog,
            cacheRoot: modelsDevCacheRoot)
        {
            let blendedPerToken = (lookup.pricing.inputCostPerToken + lookup.pricing.outputCostPerToken) / 2
            return Double(max(0, totalTokens)) * blendedPerToken
        }

        let key = self.normalizeZaiModel(model)
        guard let pricing = self.zai[key] else { return nil }
        return Double(max(0, totalTokens)) * pricing.costPerToken
    }

    static func modelsDevLookup(
        providerID: String,
        model: String,
        catalog: ModelsDevCatalog?,
        cacheRoot: URL?) -> ModelsDevPricingLookup?
    {
        if let catalog {
            return catalog.pricing(providerID: providerID, modelID: model)
        }

        return ModelsDevPricingPipeline.lookup(
            providerID: providerID,
            modelID: model,
            cacheRoot: cacheRoot)
    }

    private static let geminiFallbackPricing: [String: ModelsDevPricingInfo] = [
        "gemini-2.5-pro": ModelsDevPricingInfo(
            providerID: "google",
            providerName: "Google",
            modelID: "gemini-2.5-pro",
            modelName: "Gemini 2.5 Pro",
            inputCostPerToken: 1.25e-6,
            outputCostPerToken: 1.0e-5,
            cacheReadInputCostPerToken: 1.25e-7,
            thresholdTokens: 200_000,
            inputCostPerTokenAboveThreshold: 2.5e-6,
            outputCostPerTokenAboveThreshold: 1.5e-5,
            cacheReadInputCostPerTokenAboveThreshold: 2.5e-7),
        "gemini-2.5-flash": ModelsDevPricingInfo(
            providerID: "google",
            providerName: "Google",
            modelID: "gemini-2.5-flash",
            modelName: "Gemini 2.5 Flash",
            inputCostPerToken: 3.0e-7,
            outputCostPerToken: 2.5e-6,
            cacheReadInputCostPerToken: 3.0e-8),
        "gemini-2.5-flash-lite": ModelsDevPricingInfo(
            providerID: "google",
            providerName: "Google",
            modelID: "gemini-2.5-flash-lite",
            modelName: "Gemini 2.5 Flash-Lite",
            inputCostPerToken: 1.0e-7,
            outputCostPerToken: 4.0e-7,
            cacheReadInputCostPerToken: 1.0e-8),
    ]

    /// Estimated Gemini API-equivalent cost from uncached input, cache-read, and output tokens.
    /// Uses live models.dev (`google` then `google-vertex`) pricing with released Gemini 2.5 fallbacks.
    /// Unknown models return `nil` so callers never fabricate prices.
    static func geminiCostUSD(
        model: String,
        inputTokens: Int,
        cacheReadTokens: Int,
        outputTokens: Int,
        catalog: ModelsDevCatalog? = nil,
        cacheRoot: URL? = nil) -> Double?
    {
        let normalized = GeminiTranscriptLogScanner.normalizeModelIDForPricing(model)
        let pricing: ModelsDevPricingInfo? = self.modelsDevLookup(
            providerID: "google",
            model: normalized,
            catalog: catalog,
            cacheRoot: cacheRoot)?.pricing
            ?? self.modelsDevLookup(
                providerID: "google-vertex",
                model: normalized,
                catalog: catalog,
                cacheRoot: cacheRoot)?.pricing
            ?? self.geminiFallbackPricing[normalized]
        guard let pricing else { return nil }

        let uncached = max(0, inputTokens)
        let cached = max(0, cacheReadTokens)
        let output = max(0, outputTokens)
        let totalPrompt = uncached + cached
        let usesLongContext = pricing.thresholdTokens.map { totalPrompt > $0 } ?? false
        let inputRate = usesLongContext
            ? (pricing.inputCostPerTokenAboveThreshold ?? pricing.inputCostPerToken)
            : pricing.inputCostPerToken
        let baseCacheRate = pricing.cacheReadInputCostPerToken ?? pricing.inputCostPerToken
        let cacheRate = usesLongContext
            ? (pricing.cacheReadInputCostPerTokenAboveThreshold ?? baseCacheRate)
            : baseCacheRate
        let outputRate = usesLongContext
            ? (pricing.outputCostPerTokenAboveThreshold ?? pricing.outputCostPerToken)
            : pricing.outputCostPerToken

        return Double(uncached) * inputRate
            + Double(cached) * cacheRate
            + Double(output) * outputRate
    }
}
