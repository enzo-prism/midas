import AppKit

/// Shared measurement and drawing metrics. Text keeps its native menu-bar size instead of shrinking to fit a preset.
enum MidasMenuBarLayout {
    static let horizontalInset: CGFloat = 6
    static let readingGap: CGFloat = 5
    static let markWidth: CGFloat = 16
    static let orbitWidth: CGFloat = 18
    static let badgeWidth: CGFloat = 12
    static let badgeGap: CGFloat = 4

    static var font: NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    }

    static func readingWidth(_ title: String) -> CGFloat {
        ceil((title as NSString).size(withAttributes: [.font: self.font]).width)
    }

    static func width(title: String, orbit: Bool) -> CGFloat {
        let adornments = orbit ? self.orbitWidth : self.markWidth + self.badgeGap + self.badgeWidth
        // Keep a bounded footprint even for pathological values.
        // The full reading remains in accessibility text and the panel.
        return min(220, max(24, self.horizontalInset * 2 + self.readingGap + adornments + self.readingWidth(title)))
    }
}

/// Grow only when the reading would clip. Switching styles releases reserved space.
struct MidasReadingWidth {
    private var mode: MidasMenuBarMode?
    private var width: CGFloat = 0

    mutating func update(mode: MidasMenuBarMode, required: CGFloat) -> CGFloat {
        if self.mode != mode { self.width = 0 }
        self.mode = mode
        self.width = max(self.width, required)
        return self.width
    }

    /// Data changes invalidate the view separately. Time alone only changes freshness, reset state and dates.
    static func nextUpdate(_ items: [MidasProviderPresentation], now: Date, calendar: Calendar) -> TimeInterval {
        let tomorrow = calendar.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(86400)
        let midnightUTC = Date(timeIntervalSince1970: (floor(now.timeIntervalSince1970 / 86400) + 1) * 86400)
        var next = min(tomorrow, midnightUTC)
        for item in items {
            for date in [
                item.updatedAt?.addingTimeInterval(900),
                item.spend?.updatedAt.addingTimeInterval(900),
                item.orbitQuota?.resetsAt,
                item.hero?.resetsAt,
            ].compactMap(\.self) where date > now {
                next = min(next, date)
            }
        }
        return max(1, next.timeIntervalSince(now) + 0.1)
    }
}

enum MidasMenuPrivacy {
    static func description(_ item: MidasMenuBarPresentation) -> String {
        var parts = ["Midas. Presentation mode"]
        if let percent = item.orbitRemainingPercent {
            parts.append("\(percent.formatted()) percent remaining")
        }
        if item.isStale { parts.append("Last known reading") }
        if item.attention { parts.append("Needs attention") }
        if item.isRefreshing { parts.append("Refreshing") }
        return parts.joined(separator: ". ")
    }
}
