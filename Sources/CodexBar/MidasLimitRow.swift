import SwiftUI

struct MidasLimitRow: View {
    let entry: MidasLimits.Entry
    let now: Date
    let compact: Bool
    var expanded = false
    let outdated: Bool
    let inspect: () -> Void

    private var remaining: String {
        self.entry.metric.isExhausted ? "Exhausted" : self.entry.metric.valueText
    }

    private var reset: String {
        guard let date = self.entry.metric.resetsAt else { return "No reset time" }
        return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }

    var body: some View {
        Button(action: self.inspect) {
            HStack(spacing: self.compact ? 8 : 10) {
                MidasProviderTile(provider: self.entry.id.provider, size: self.compact ? 24 : 32)
                    .fixedSize().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(self.entry.title).font(.system(size: self.compact ? 12 : 13, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.84).truncationMode(.middle)
                    Text(self.entry.metric.title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 6) {
                    Text(self.remaining).font(.system(size: 12, weight: .medium))
                        .foregroundStyle(!self.outdated && self.entry.metric.remainingPercent <= 10
                            ? MidasTheme.warning : MidasTheme.text)
                    MidasRemainingBar(
                        percent: self.entry.metric.remainingPercent,
                        warningWhenLow: !self.outdated,
                        reading: MidasMeterReading(self.entry, outdated: self.outdated))
                }.frame(width: self.compact ? 68 : 84)
                if !self.compact {
                    Text(self.outdated ? MidasPanelReading.age(self.entry.updated, now: self.now)
                        : self.entry.budget(self.now) ?? "—").font(.callout).lineLimit(1).minimumScaleFactor(0.78)
                        .frame(width: 80, alignment: .trailing)
                }
                VStack(alignment: .trailing, spacing: 3) {
                    Text(self.entry.countdown(self.now)).font(.callout.weight(.medium))
                    if self.entry.metric.resetsAt != nil {
                        Text(self.reset).font(.caption).foregroundStyle(.secondary)
                    }
                }.lineLimit(1).minimumScaleFactor(0.78)
                    .frame(width: self.compact ? 85 : 115, alignment: .trailing)
                MidasRowChevron().frame(width: 10).rotationEffect(.degrees(self.expanded ? 90 : 0))
            }
            .padding(.vertical, self.compact ? 9 : 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(inset: 6, radius: 7, brackets: self.compact))
        .environment(\.midasSeries, self.entry.id.provider)
        .help(self.help)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(self.help)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(self.expanded ? "Collapse limit details" : "Inspect limit and related windows")
    }

    private var help: String {
        var parts = [self.entry.title, self.entry.metric.title, self.remaining]
        if self.outdated { parts.append("Last known usage") }
        parts.append(self.entry.countdown(self.now))
        if self.entry.metric.resetsAt != nil { parts.append(self.reset) }
        if let budget = self.entry.budget(self.now) { parts.append("Even pace: \(budget)") }
        if let updated = self.entry.updated {
            parts.append("Updated \(updated.formatted(date: .abbreviated, time: .shortened))")
        }
        return parts.joined(separator: " · ")
    }
}

struct MidasRelatedLimits: View {
    let entries: [MidasLimits.Entry]
    let now: Date

    var body: some View {
        if !self.entries.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                Text("Other limits on this account").font(.callout.weight(.semibold))
                ForEach(self.entries) { entry in
                    let stale = entry.isOld(self.now) || entry.isPending(self.now)
                    let low = !stale && entry.metric.remainingPercent <= 10
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(entry.metric.title)
                            Spacer(minLength: 0)
                            if low { Image(systemName: "exclamationmark.triangle").foregroundStyle(MidasTheme.warning) }
                            Text(entry.metric.isExhausted ? "Exhausted" : entry.metric.valueText)
                                .fontWeight(.medium).foregroundStyle(low ? MidasTheme.warning : MidasTheme.text)
                        }
                        MidasRemainingBar(
                            percent: entry.metric.remainingPercent,
                            warningWhenLow: !stale,
                            reading: MidasMeterReading(entry, outdated: stale))
                        Text((stale ? "Last known · " : "") + self.reset(entry))
                            .foregroundStyle(MidasTheme.secondaryText)
                    }
                    .font(.caption)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func reset(_ entry: MidasLimits.Entry) -> String {
        guard let date = entry.metric.resetsAt, date > self.now else { return entry.countdown(self.now) }
        return "Resets " + entry.countdown(self.now) + " · " + date.formatted(.dateTime.month().day().hour().minute())
    }
}
