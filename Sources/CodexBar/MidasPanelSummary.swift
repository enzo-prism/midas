import CodexBarCore
import SwiftUI

struct MidasPanelSummary: View {
    let total: MidasTotalSpend
    let tokens: MidasRecordedTokenTotal
    let settings: SettingsStore
    let store: UsageStore
    let short: Bool
    let coverage: () -> Void
    let overview: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: self.short ? 1 : 5) {
            HStack {
                Text("Estimated API value").foregroundStyle(MidasTheme.secondaryText)
                Spacer()
                MidasSpendPeriodControl(settings: self.settings, store: self.store)
            }
            HStack {
                Button(action: self.overview) {
                    VStack(alignment: .leading, spacing: 0) {
                        if self.total.totals.isEmpty { Text("—").accessibilityLabel("Estimate unavailable") }
                        ForEach(self.total.totals) { amount in
                            Text(MidasOverviewMoney.format(amount.amount, currency: amount.currency)
                                + (self.total.totals.count > 1 ? " " + amount.currency : ""))
                        }
                    }
                    .font(.system(size: self.short ? 22 : 30, weight: .semibold))
                    .tracking(-0.9).monospacedDigit().lineLimit(1).minimumScaleFactor(0.62)
                }
                .buttonStyle(MidasRowStyle(inset: 3))
                .help("Open Overview · Estimated value at API rates")
                Spacer(minLength: 5)
                Button(action: self.coverage) {
                    HStack(spacing: 3) {
                        Text(self.total.totals.isEmpty ? "No estimates yet"
                            : self.total.hasIncompleteCoverage ? "Partial history" : "Coverage")
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(MidasTheme.gold).frame(minHeight: 23)
                }
                .buttonStyle(MidasRowStyle(inset: 4))
                .help(self.total.coverageText)
            }
            if !self.short, let lead = self.total.shares.first, self.total.shares.count > 1 {
                Button(action: self.overview) {
                    VStack(alignment: .leading, spacing: 6) {
                        Canvas { context, size in
                            var x: CGFloat = 0
                            for (index, part) in self.total.shares.enumerated() {
                                let width = size.width * part.fraction
                                let color = index == 0 ? MidasTheme.gold :
                                    MidasTheme.text.opacity(max(0.25, 0.85 - 0.16 * Double(index)))
                                let rect = CGRect(x: x, y: 0, width: max(0, width - 1.5), height: size.height)
                                context.fill(Path(rect), with: .color(color))
                                x += width
                            }
                        }
                        .frame(height: 5).clipShape(RoundedRectangle(cornerRadius: 1.5))
                        let share = lead.fraction.formatted(.percent.precision(.fractionLength(0...1)))
                        Text("\(lead.name) · \(share) of estimated value")
                            .lineLimit(1).foregroundStyle(MidasTheme.secondaryText)
                    }
                }
                .buttonStyle(MidasRowStyle(inset: 3))
                .help("Compare shares in Overview")
            }
            if !self.short, let count = self.tokens.tokens {
                Text(UsageFormatter
                    .tokenCountString(count) + " recorded tokens" + (self.tokens.isPartial ? " · Partial" : ""))
                    .foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .font(.system(size: 11.5, weight: .medium))
        .padding(.vertical, self.short ? 5 : 10)
    }
}

struct MidasPanelQuota: View {
    let entry: MidasLimits.Entry
    let now: Date
    var warning: String?
    var short = false
    var retry: (() -> Void)?

    var body: some View {
        let stale = self.entry.isOld(self.now) || self.entry.isPending(self.now)
        let low = !stale && self.entry.metric.remainingPercent <= 10
        VStack(alignment: .leading, spacing: self.short ? 4 : 7) {
            HStack(spacing: 8) {
                MidasProviderTile(provider: self.entry.id.provider, size: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(self.entry.title).fontWeight(.semibold).truncationMode(.middle)
                    Text(self.entry.metric.title).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(self.entry.metric.valueText).fontWeight(.semibold)
                        .foregroundStyle(low ? MidasTheme.warning : MidasTheme.text)
                    Text(self.reset).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }.fixedSize()
            }.lineLimit(1)
            MidasRemainingBar(
                percent: self.entry.metric.remainingPercent,
                warningWhenLow: !stale,
                pinned: true,
                reading: MidasMeterReading(self.entry, outdated: stale))
            if stale || self.warning != nil {
                HStack {
                    Text([
                        self.warning,
                        stale ? "Last known · " + MidasPanelReading.age(self.entry.updated, now: self.now) : nil,
                    ]
                        .compactMap(\.self).joined(separator: " · ")).font(.caption)
                    Spacer()
                    if let retry { Button("Retry", action: retry).buttonStyle(.link) }
                }.foregroundStyle(MidasTheme.warning)
            }
        }.monospacedDigit()
    }

    private var reset: String {
        guard let date = self.entry.metric.resetsAt else { return self.entry.metric.resetText ?? "No reset time" }
        return date <= self.now ? "Update pending" : "Resets " + self.entry.countdown(self.now)
    }
}
