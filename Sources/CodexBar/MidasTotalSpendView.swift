import SwiftUI

struct MidasTotalSpendView: View {
    let presentations: [MidasProviderPresentation]
    var tokenTotal: MidasRecordedTokenTotal?
    var periodLabel: String?
    var periodControl: AnyView?
    var compact = false
    var daily: MidasCrownSeries?
    @Environment(\.midasCrownFocus) private var focus
    var openCoverage: (() -> Void)?
    var openOverview: (() -> Void)?
    @State private var showsCoverage = false
    @State private var showsBreakdown = false

    private var total: MidasTotalSpend {
        MidasTotalSpend(presentations: self.presentations)
    }

    var body: some View {
        let total = self.total
        VStack(alignment: .leading, spacing: self.compact ? 5 : 10) {
            if self.compact { self.caption(total) }
            if !self.compact, let daily, let focus, !focus.showsRing || total.shares.count < 2 {
                HStack(alignment: .center, spacing: 14) {
                    self.headline(total)
                        .frame(minWidth: 232, idealWidth: 245, maxWidth: 265, alignment: .leading)
                    MidasCrownChart(series: daily, focus: focus, order: total.shares.map(\.provider))
                        .frame(minWidth: 174, maxWidth: .infinity)
                }
                MidasProviderKey(series: daily, total: total, focus: focus)
            } else if let currency = total.totals.first, total.shares.count > 1 {
                if self.compact {
                    self.summary(total, currency: currency.currency)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 24) {
                            self.headline(total).frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)
                            MidasEstimateMix(shares: total.shares, currency: currency.currency).fixedSize()
                        }
                        self.summary(total, currency: currency.currency)
                    }
                }
            } else {
                self.headline(total)
            }
            if self.showsCoverage {
                MidasSpendCoverageView(presentations: self.presentations)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(MidasTheme.text)
    }

    private func summary(_ total: MidasTotalSpend, currency: String) -> some View {
        HStack(spacing: 12) {
            self.headline(total)
            let mix = MidasEstimateMix(shares: total.shares, currency: currency, compact: true)
            if let openOverview {
                Button(action: openOverview) { mix }
                    .buttonStyle(MidasRowStyle(radius: 40, compact: true))
                    .accessibilityHint("Open provider breakdown")
            } else {
                Button { self.showsBreakdown = true } label: { mix }
                    .buttonStyle(MidasRowStyle(radius: 40, compact: true))
                    .accessibilityHint("Show provider breakdown")
                    .popover(isPresented: self.$showsBreakdown) {
                        MidasEstimateMix(shares: total.shares, currency: currency)
                            .padding(20)
                    }
            }
        }
    }

    private func caption(_ total: MidasTotalSpend) -> some View {
        HStack {
            Text("Estimated API value")
                .font(self.compact ? .system(size: 11, weight: .medium) : .system(
                    size: 11,
                    weight: .medium,
                    design: .monospaced))
                .foregroundStyle(MidasTheme.secondaryText)
                .fixedSize(horizontal: true, vertical: false)
                .help("Estimated AI token value at public API rates for the selected period.")
            if !self.presentations.isEmpty {
                let partial = total.hasIncompleteCoverage && !total.totals.isEmpty
                Button {
                    if let openCoverage { openCoverage() } else { self.showsCoverage.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "info.circle")
                        if partial { Text("Partial") }
                    }
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    .frame(minHeight: 18).contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(inset: 3, radius: 9, compact: true))
                .accessibilityLabel(self.showsCoverage ? "Hide estimate details" :
                    partial ? "Partial estimate. Show coverage" : "Estimate details")
                .help(self.showsCoverage ? "Hide details" : "Show estimate details")
            }
            Spacer(minLength: 0)
            if self.compact {
                self.period
            } else if self.daily != nil, let focus, total.shares.count > 1 {
                Button { focus.showsRing.toggle() } label: {
                    Image(systemName: focus.showsRing ? "chart.bar.fill" : "chart.pie")
                        .frame(width: 25, height: 23)
                }
                .buttonStyle(MidasRowStyle(radius: 6, compact: true))
                .help(focus.showsRing ? "Show daily history" : "Show provider share ring")
                .accessibilityLabel(focus.showsRing ? "Show daily history" : "Show provider share ring")
            }
        }
    }

    private func headline(_ total: MidasTotalSpend) -> some View {
        VStack(alignment: .leading, spacing: self.compact ? 4 : 7) {
            if !self.compact { self.caption(total) }
            if total.totals.isEmpty {
                Text("—").font(.system(size: self.compact ? 37 : 50, weight: .medium))
                    .tracking(self.compact ? -1.25 : -1.8)
                    .accessibilityLabel("Estimated API value unavailable")
            } else {
                ForEach(total.totals) { currency in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(MidasOverviewMoney.format(currency.amount, currency: currency.currency))
                            .font(.system(size: self.compact ? 37 : 50, weight: .medium))
                            .tracking(self.compact ? -1.25 : -1.8)
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                            .textSelection(.enabled)
                        if total.totals.count > 1 {
                            Text(currency.currency).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                        }
                    }
                }
            }
            if self.compact {
                self.tokens.font(.system(size: 11)).foregroundStyle(MidasTheme.secondaryText)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        self.period
                        if self.tokenTotal != nil {
                            Divider().frame(height: 12)
                            self.tokens.fixedSize()
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        self.period
                        self.tokens
                    }
                }
                .font(.callout).foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(MidasTheme.text)
    }

    @ViewBuilder private var period: some View {
        if let periodControl {
            periodControl
        } else {
            Text(self.periodLabel ?? self.total.periodText)
        }
    }

    @ViewBuilder private var tokens: some View {
        if let tokenTotal {
            Text(tokenTotal.label)
                .monospacedDigit().textSelection(.enabled)
                .accessibilityIdentifier("midas-recorded-token-total")
                .help("Recorded input, output and cache tokens. Missing counts and quota percentages are excluded.")
        }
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
