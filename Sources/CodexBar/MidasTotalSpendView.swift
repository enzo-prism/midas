import SwiftUI

struct MidasTotalSpendView: View {
    let presentations: [MidasProviderPresentation]
    var tokenTotal: MidasRecordedTokenTotal?
    var periodLabel: String?
    var periodControl: AnyView?
    var compact = false
    var openCoverage: (() -> Void)?
    @State private var showsCoverage = false

    private var total: MidasTotalSpend {
        MidasTotalSpend(presentations: self.presentations)
    }

    var body: some View {
        let total = self.total
        VStack(alignment: .leading, spacing: self.compact ? 5 : 10) {
            if !self.compact, let currency = total.totals.first, total.shares.count > 1 {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 24) {
                        self.headline(total).frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)
                        MidasEstimateMix(shares: total.shares, currency: currency.currency).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        self.headline(total)
                        MidasEstimateMix(shares: total.shares, currency: currency.currency, compact: true)
                    }
                }
            } else {
                self.headline(total)
                if self.compact, let currency = total.totals.first, total.shares.count > 1 {
                    MidasEstimateMix(shares: total.shares, currency: currency.currency, compact: true)
                        .padding(.top, 3)
                }
            }
            if !self.compact {
                Divider()
                HStack(alignment: .firstTextBaseline) {
                    if let periodControl {
                        periodControl
                    } else {
                        Text(self.periodLabel ?? total.periodText)
                    }
                    Spacer(minLength: 8)
                    if !self.presentations.isEmpty {
                        Button {
                            self.showsCoverage.toggle()
                        } label: {
                            Label(self.showsCoverage ? "Hide details" : "Estimate details", systemImage: "info.circle")
                                .frame(minHeight: 20)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows which providers contribute to the estimate")
                    }
                }
                .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
            if self.showsCoverage {
                MidasSpendCoverageView(presentations: self.presentations)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(MidasTheme.text)
    }

    private func headline(_ total: MidasTotalSpend) -> some View {
        VStack(alignment: .leading, spacing: self.compact ? 4 : 7) {
            HStack {
                Text("Estimated API value")
                    .font(self.compact ? .system(size: 11, weight: .medium) : .callout)
                    .foregroundStyle(MidasTheme.secondaryText)
                    .help("Estimated AI token value at public API rates for the selected period.")
                if total.hasIncompleteCoverage, !total.totals.isEmpty {
                    if let openCoverage {
                        Button(action: openCoverage) {
                            Label("Partial", systemImage: "info.circle")
                        }
                        .buttonStyle(.plain).font(.caption).foregroundStyle(MidasTheme.accent)
                        .help("Show estimate coverage")
                    } else {
                        Text("Partial").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                if self.compact, let periodControl { periodControl }
            }
            if total.totals.isEmpty {
                Text("—").font(.system(size: self.compact ? 34 : 44, weight: .semibold))
                    .tracking(self.compact ? -0.8 : -1.2)
                    .accessibilityLabel("Estimated API value unavailable")
            } else {
                ForEach(total.totals) { currency in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(MidasOverviewMoney.format(currency.amount, currency: currency.currency))
                            .font(.system(size: self.compact ? 34 : 44, weight: .semibold))
                            .tracking(self.compact ? -0.8 : -1.2)
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                            .textSelection(.enabled)
                        if total.totals.count > 1 {
                            Text(currency.currency).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                        }
                    }
                }
            }
            if let tokenTotal {
                Text(tokenTotal.label)
                    .font(self.compact ? .system(size: 12, weight: .medium) : .callout.weight(.medium))
                    .monospacedDigit().foregroundStyle(MidasTheme.secondaryText)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("midas-recorded-token-total")
                    .help("Input, output, and cache tokens from recorded usage in the selected period. "
                        + "Missing records and provider quota percentages are excluded.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(MidasTheme.text)
    }
}

struct MidasSpendCoverageView: View {
    let presentations: [MidasProviderPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(MidasTotalSpend(presentations: self.presentations).coverageText).font(.caption)
            ForEach(self.presentations, id: \.provider) { item in
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(.caption.weight(.semibold))
                    Text(item.spend?.detail ?? item.spendUnavailableReason ?? "No dollar estimate available.")
                    if let note = item.spend?.coverageNote { Text(note) }
                    if let cloud = item.cloudUsage { Text(cloud.coverage) }
                    if let spend = item.spend {
                        Text("Updated \(spend.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    }
                }
                .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
    }
}
