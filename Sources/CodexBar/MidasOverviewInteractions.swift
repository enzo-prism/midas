import CodexBarCore
import SwiftUI

/// Keep estimate percentages tied to the headline. The chart shows the archive,
/// which can have different coverage than the current provider snapshots.
struct MidasProviderKey: View {
    let series: MidasCrownSeries
    let total: MidasTotalSpend
    let focus: MidasCrownFocus

    var body: some View {
        let listed = self.total.shares.map(\.provider)
        let providers = listed + self.series.providers.filter { !listed.contains($0) }
        ViewThatFits(in: .horizontal) {
            self.keys(providers).fixedSize()
            ScrollView(.horizontal) { self.keys(providers) }
                .scrollIndicators(.automatic)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func keys(_ providers: [UsageProvider]) -> some View {
        HStack(spacing: 5) {
            ForEach(providers, id: \.self) { provider in
                let share = self.total.shares.first { $0.provider == provider }
                let name = MidasChartStyle.name(provider)
                let pinned = self.focus.pinned == provider
                let percent = share?.fraction.formatted(.percent.precision(.fractionLength(0...1)))
                Button { self.focus.toggle(provider) } label: {
                    HStack(spacing: 5) {
                        Group {
                            if pinned {
                                Image(systemName: "pin.fill").font(.system(size: 10))
                            } else {
                                Rectangle().frame(width: 8, height: 8)
                            }
                        }
                        .foregroundStyle(MidasChartStyle.fill(provider)).frame(width: 11)
                        Text(name).font(.system(size: 12, weight: .medium))
                        if let percent {
                            Text(percent).font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(MidasTheme.secondaryText)
                        }
                    }
                    .padding(.horizontal, 7).frame(height: 28).contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(radius: 6))
                .midasHighlight(provider, source: .legend)
                .accessibilityLabel(name)
                .accessibilityValue(percent.map { "\($0) of estimated API value" } ?? "Recorded history")
                .accessibilityAddTraits(pinned ? .isSelected : [])
                .help((pinned ? "Unpin " : "Pin ") + name + (percent.map { " · \($0) of estimate" } ?? ""))
            }
        }
    }
}

struct MidasNextReset: View {
    let limits: MidasLimits
    let open: (MidasLimits.Filter) -> Void

    var body: some View {
        TimelineView(MidasLimitClock(self.limits)) { _ in
            let now = Date()
            let schedule = self.limits.schedule(at: now, order: .reset)
            HStack(spacing: 8) {
                if let next = schedule.next {
                    self.row(next, now: now)
                } else if !schedule.outdated.isEmpty {
                    Button { self.open(.lastKnown) } label: {
                        Label("Check last known limits", systemImage: "clock.badge.exclamationmark")
                    }.buttonStyle(MidasRowStyle(inset: 4))
                    Spacer()
                }
                let low = schedule.low.count
                if low > 0 {
                    Button { self.open(.low) } label: {
                        Label("\(low) low", systemImage: "exclamationmark.triangle")
                            .font(.callout.weight(.medium)).foregroundStyle(MidasTheme.warning)
                            .padding(.horizontal, 9).frame(height: 26)
                            .background(MidasTheme.warning.opacity(0.09), in: Capsule())
                    }
                    .fixedSize().buttonStyle(MidasRowStyle(radius: 13))
                    .help("Show current limits with 10% or less left")
                    .accessibilityLabel("Show low limits, \(low) with 10 percent or less remaining")
                }
            }
        }
    }

    private func row(_ entry: MidasLimits.Entry, now: Date) -> some View {
        Button { self.open(.all) } label: {
            HStack(spacing: 10) {
                Text(">").font(.system(.body, design: .monospaced).bold())
                    .foregroundStyle(MidasTheme.gold).accessibilityHidden(true)
                Text("Next reset").fontWeight(.semibold).fixedSize()
                MidasProviderLogo(provider: entry.id.provider, size: 17)
                    .accessibilityHidden(true)
                Text("\(entry.title) · \(entry.metric.title)").lineLimit(1).truncationMode(.middle)
                Text(entry.metric.valueText)
                    .foregroundStyle(entry.metric.remainingPercent <= 10 ? MidasTheme.warning : MidasTheme.text)
                    .fixedSize()
                Spacer(minLength: 0)
                Text(entry.countdown(now)).font(.system(.callout, design: .monospaced)).fixedSize()
                MidasRowChevron()
            }
            .font(.callout).monospacedDigit()
            .padding(.horizontal, 9).frame(height: 35).contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(radius: 6, brackets: true))
        .midasHighlight(entry.id.provider, source: .reset)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Show all account limits")
        .help("\(entry.title) · \(entry.metric.title) · \(entry.countdown(now)) · Open Limits")
    }
}

struct MidasSidebarSpark: View {
    let series: MidasCrownSeries
    let provider: UsageProvider
    @Environment(\.midasCrownFocus) private var focus

    var body: some View {
        let values = self.series.spark(self.provider)
        if values.contains(where: { $0 != nil }) {
            let active = self.focus?.selected == self.provider
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(values.indices, id: \.self) { index in
                    let value = values[index]
                    Rectangle().fill(MidasChartStyle.color(self.provider))
                        .frame(width: 3, height: value.map { max(1, ($0 * 13).rounded()) } ?? 0)
                }
            }
            .opacity(active ? 1 : 0.66)
            .frame(width: 33, height: 14, alignment: .bottomTrailing)
            .help("Daily tokens · Last available days in the selected period")
            .accessibilityHidden(true)
        }
    }
}
