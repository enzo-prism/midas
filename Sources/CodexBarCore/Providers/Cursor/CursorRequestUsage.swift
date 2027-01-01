import Foundation

/// Request usage snapshot for legacy Cursor plans (request-based instead of token-based).
public struct CursorRequestUsage: Codable, Sendable {
    /// Requests used this billing cycle
    public let used: Int
    /// Request limit (e.g., 500 for legacy enterprise plans)
    public let limit: Int

    public init(used: Int, limit: Int) {
        self.used = used
        self.limit = limit
    }

    public var usedPercent: Double {
        guard self.limit > 0 else { return 0 }
        return (Double(self.used) / Double(self.limit)) * 100
    }

    public var remainingPercent: Double {
        max(0, 100 - self.usedPercent)
    }
}

/// Each percentage is a contribution to the same weekly budget, never another quota.
public struct CursorWeeklyUsage: Codable, Sendable, Equatable {
    public struct Product: Codable, Sendable, Equatable {
        public let name: String
        public let usedPercent: Double
    }

    public let products: [Product]
    public let isLastKnown: Bool

    public init(products: [Product], isLastKnown: Bool = false) {
        self.products = products
        self.isLastKnown = isLastKnown
    }

    public var breakdown: String? {
        guard !self.products.isEmpty else { return nil }
        return self.products.map { product in
            let number = product.usedPercent.formatted(.number.precision(.fractionLength(0...1)))
            let percent = product.usedPercent > 0 && product.usedPercent < 0.1 ? "<0.1" : number
            return "\(product.name) \(percent)%"
        }.joined(separator: " · ")
    }
}
