import CodexBarCore
import SwiftUI

struct MidasLimitsView: View {
    let limits: MidasLimits
    let compact: Bool
    var opaqueNavigation = false
    let refresh: () -> Void
    let inspect: (UsageProvider) -> Void
    @State private var order = MidasLimits.Order.reset
    @State private var search = ""
    @FocusState private var searching: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: self.compact ? 6 : 16) {
            if !self.limits.entries.isEmpty {
                self.controls
            }
            // Update only the schedule, without rebuilding provider cards or polling any sources.
            TimelineView(.everyMinute) { _ in
                self.schedule(at: Date())
            }
        }
        .monospacedDigit()
    }

    private var controls: some View {
        HStack(spacing: 12) {
            MidasGlassPicker(
                label: "Sort limits",
                values: MidasLimits.Order.allCases,
                selection: self.$order,
                width: 77,
                forceOpaque: self.opaqueNavigation,
                title: \.rawValue)
                .frame(maxWidth: self.compact ? .infinity : nil)
            if !self.compact {
                MidasNavigationGlass {
                    HStack(spacing: 5) {
                        Button { self.searching = true } label: { Image(systemName: "magnifyingglass").frame(
                            width: 24,
                            height: 24) }
                            .keyboardShortcut("f", modifiers: .command)
                            .buttonStyle(MidasRowStyle(radius: 12, compact: true))
                            .foregroundStyle(MidasTheme.secondaryText)
                            .accessibilityLabel("Filter limits")
                        TextField("Filter limits", text: self.$search)
                            .textFieldStyle(.plain).focused(self.$searching)
                        if !self.search.isEmpty {
                            Button { self.search = "" } label: { Image(systemName: "xmark.circle.fill").frame(
                                width: 24,
                                height: 24) }
                                .buttonStyle(MidasRowStyle(radius: 12, compact: true))
                                .foregroundStyle(MidasTheme.secondaryText)
                                .accessibilityLabel("Clear filter")
                        }
                    }
                    .padding(.horizontal, 5).frame(height: 32)
                }
                .frame(minWidth: 112, maxWidth: 240)
                .help("Filter by provider, account or window (⌘F)")
            }
        }
        .controlSize(.small)
    }

    @ViewBuilder private func schedule(at now: Date) -> some View {
        let schedule = self.limits.schedule(at: now, order: self.order, search: self.search)
        if self.limits.entries.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "clock.badge.questionmark").font(.title).foregroundStyle(.secondary)
                Text("No reported limits yet").font(.headline)
                Text("Accounts with percentage limits appear here after a refresh.")
                    .multilineTextAlignment(.center).font(.callout).foregroundStyle(.secondary)
                Button("Refresh usage", action: self.refresh)
            }.frame(maxWidth: .infinity).padding(.vertical, 12)
        } else if schedule.current.isEmpty, schedule.outdated.isEmpty {
            ContentUnavailableView.search(text: self.search)
        } else {
            VStack(alignment: .leading, spacing: self.compact ? 6 : 14) {
                if !self.compact, let next = schedule.next {
                    self.summary(next, at: now)
                }
                if !schedule.current.isEmpty {
                    self.rows(schedule.current, at: now, outdated: false)
                }
                if !schedule.outdated.isEmpty {
                    HStack {
                        Label("Last known", systemImage: "clock.badge.exclamationmark")
                            .font(.callout.weight(.medium))
                        Spacer()
                        Button("Refresh", action: self.refresh).buttonStyle(.link)
                    }.padding(.top, 4)
                    self.rows(schedule.outdated, at: now, outdated: true)
                }
                Text(self.compact
                    ? "Each limit resets independently. Times are local."
                    : "Even pace divides the remaining percentage of each limit by the time until its reset. "
                    + "Times are local. Each limit applies separately.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func summary(_ entry: MidasLimits.Entry, at now: Date) -> some View {
        let tint = MidasChartStyle.color(entry.id.provider)
        return HStack(spacing: 14) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 24, weight: .medium)).foregroundStyle(tint)
                .frame(width: 46, height: 46)
                .background(tint.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Next reset \(entry.countdown(now))")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                Text("\(entry.title) · \(entry.metric.title)")
                    .foregroundStyle(.secondary).lineLimit(2).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            if let reset = entry.metric.resetsAt {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(reset, format: .dateTime.hour().minute()).font(.headline)
                    Text(reset, format: .dateTime.weekday().month().day()).foregroundStyle(.secondary)
                }.fixedSize()
            }
        }.midasCard().accessibilityElement(children: .combine)
    }

    @ViewBuilder private func rows(_ entries: [MidasLimits.Entry], at now: Date, outdated: Bool) -> some View {
        let list = VStack(spacing: 0) {
            if !self.compact {
                HStack(spacing: 10) {
                    Text("Account & limit").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Remaining").frame(width: 84, alignment: .trailing)
                    Text("Even pace").frame(width: 80, alignment: .trailing)
                    Text("Reset").frame(width: 115, alignment: .trailing)
                    Color.clear.frame(width: 10, height: 1)
                }.font(.caption).foregroundStyle(.secondary).padding(.bottom, 8)
                Divider()
            }
            ForEach(entries) { entry in
                if entry.id != entries.first?.id { Divider() }
                MidasLimitRow(entry: entry, now: now, compact: self.compact, outdated: outdated) {
                    self.inspect(entry.id.provider)
                }
            }
        }
        if self.compact { list } else { list.midasCard() }
    }
}

struct MidasLimitRow: View {
    let entry: MidasLimits.Entry
    let now: Date
    let compact: Bool
    var opaqueNavigation = false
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
                    Text(self.entry.budget(self.now) ?? "—").font(.callout)
                        .frame(width: 80, alignment: .trailing)
                }
                VStack(alignment: .trailing, spacing: 3) {
                    Text(self.entry.countdown(self.now)).font(.callout.weight(.medium))
                    if self.entry.metric.resetsAt != nil {
                        Text(self.reset).font(.caption).foregroundStyle(.secondary)
                    }
                }.lineLimit(1).minimumScaleFactor(0.78)
                    .frame(width: self.compact ? 85 : 115, alignment: .trailing)
                MidasRowChevron().frame(width: 10)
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
        .accessibilityHint("Show provider details")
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
