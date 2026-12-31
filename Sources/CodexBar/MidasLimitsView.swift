import CodexBarCore
import SwiftUI

struct MidasLimitsView: View {
    let limits: MidasLimits
    @Binding var browser: MidasLimits.Browser
    let refresh: () -> Void
    let retry: (UsageProvider) -> Void
    let inspect: (UsageProvider) -> Void
    let reveal: (MidasLimits.Entry.ID) -> Void
    let pin: (MidasLimits.Entry) -> MidasLimitPin
    @FocusState private var searching: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if self.limits.entries.isEmpty {
                ContentUnavailableView {
                    Label("No reported limits yet", systemImage: "clock.badge.questionmark")
                } description: {
                    Text("Accounts with percentage limits appear here after a refresh.")
                } actions: {
                    Button("Refresh usage", action: self.refresh)
                }
            } else {
                self.controls
                TimelineView(MidasLimitClock(self.limits)) { _ in
                    self.schedule(at: Date())
                }
            }
        }
        .monospacedDigit()
        .onChange(of: self.browser.expanded, initial: true) { _, id in
            if let id { self.reveal(id) }
        }
        .onChange(of: self.browser.search) { self.browser.select(.all) }
        .onKeyPress(.escape) {
            if self.browser.expanded != nil {
                self.browser.expanded = nil
            } else if self.browser.filter != .all {
                self.browser.select(.all)
            } else if !self.browser.search.isEmpty {
                self.browser.search = ""
            } else {
                return .ignored
            }
            return .handled
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            MidasGlassPicker(
                label: "Sort limits",
                values: MidasLimits.Order.allCases,
                selection: self.$browser.order,
                width: 77,
                forceOpaque: false,
                title: \.rawValue)
            Spacer(minLength: 0)
            MidasNavigationGlass {
                HStack(spacing: 5) {
                    Button { self.searching = true } label: { Image(systemName: "magnifyingglass").frame(
                        width: 24,
                        height: 24) }
                        .keyboardShortcut("f", modifiers: .command)
                        .buttonStyle(MidasRowStyle(radius: 12, compact: true))
                        .foregroundStyle(MidasTheme.secondaryText)
                        .accessibilityLabel("Filter limits")
                    TextField("Filter limits", text: self.$browser.search)
                        .textFieldStyle(.plain).focused(self.$searching)
                    if !self.browser.search.isEmpty {
                        Button { self.browser.search = "" } label: { Image(systemName: "xmark.circle.fill").frame(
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
        .controlSize(.small)
    }

    @ViewBuilder private func schedule(at now: Date) -> some View {
        let results = self.limits.schedule(at: now, order: self.browser.order, search: self.browser.search)
        let visible = results.matching(self.browser.filter)
        if results.current.isEmpty, results.outdated.isEmpty {
            ContentUnavailableView.search(text: self.browser.search)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                MidasResetWeek(schedule: results, now: now, browser: self.$browser)
                self.filters(results)
                if !visible.current.isEmpty {
                    self.rows(visible.current, at: now, outdated: false)
                }
                if !visible.outdated.isEmpty {
                    HStack {
                        Label("Last known", systemImage: "clock.badge.exclamationmark")
                            .font(.callout.weight(.medium))
                        Spacer()
                        Button("Refresh", action: self.refresh).buttonStyle(.link)
                    }.padding(.top, 4)
                    self.rows(visible.outdated, at: now, outdated: true)
                }
                if visible.current.isEmpty, visible.outdated.isEmpty {
                    HStack {
                        Text("No limits match this filter.").foregroundStyle(.secondary)
                        Button("Show all limits") { self.browser.select(.all) }.buttonStyle(.link)
                    }.midasCard()
                }
                Text("Times are local. Each bar counts reported resets for that day. "
                    + "Even pace divides each remaining allowance by the time until it resets.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .onChange(of: (visible.current + visible.outdated).map(\.id)) { _, ids in
                if let expanded = self.browser.expanded, !ids.contains(expanded) { self.browser.expanded = nil }
            }
        }
    }

    private func filters(_ results: MidasLimits.Schedule) -> some View {
        HStack(spacing: 4) {
            self.filter(.all, "All", results.current.count + results.outdated.count)
            self.filter(.low, "Low", results.low.count)
                .help("Current limits with 10% or less remaining")
            self.filter(.lastKnown, "Last known", results.outdated.count)
                .help("Older readings, failed refreshes and resets awaiting confirmation")
            Spacer(minLength: 0)
            if case let .day(date) = self.browser.filter {
                Button { self.browser.select(.all) } label: {
                    HStack(spacing: 5) {
                        Text(date, format: .dateTime.month().day())
                        Image(systemName: "xmark.circle.fill")
                    }.foregroundStyle(MidasTheme.gold)
                }.buttonStyle(MidasRowStyle(inset: 4)).help("Clear day filter")
            }
        }.font(.callout)
    }

    private func filter(_ filter: MidasLimits.Filter, _ label: String, _ count: Int) -> some View {
        let active = self.browser.filter == filter
        let ink = filter == .low && count > 0 ? MidasTheme.warning : MidasTheme.text
        return Button {
            self.browser.select(active ? .all : filter)
        } label: {
            HStack(spacing: 6) {
                if filter == .low { Image(systemName: "exclamationmark.triangle").accessibilityHidden(true) }
                Text(label)
                Text(String(count)).fontWeight(.semibold)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 10).frame(height: 27)
            .background(active ? ink.opacity(0.095) : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(active ? ink.opacity(0.35) : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(MidasRowStyle(radius: 14))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func rows(_ entries: [MidasLimits.Entry], at now: Date, outdated: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Account & limit").frame(maxWidth: .infinity, alignment: .leading)
                Text("Remaining").frame(width: 84, alignment: .trailing)
                Text(outdated ? "Updated" : "Even pace").frame(width: 80, alignment: .trailing)
                Text("Reset").frame(width: 115, alignment: .trailing)
                Color.clear.frame(width: 10, height: 1)
            }.font(.caption).foregroundStyle(.secondary).padding(.bottom, 8)
            ForEach(entries) { entry in
                Divider()
                let expanded = self.browser.expanded == entry.id
                VStack(spacing: 0) {
                    MidasLimitRow(entry: entry, now: now, compact: false, expanded: expanded, outdated: outdated) {
                        self.browser.expanded = expanded ? nil : entry.id
                    }
                    if expanded {
                        self.details(entry, now: now)
                    }
                }.id(entry.id)
            }
        }.midasCard()
    }

    private func details(_ entry: MidasLimits.Entry, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MidasRelatedLimits(entries: self.limits.related(to: entry.id), now: now)
            let others = self.limits.comparable(to: entry, at: now)
            if !others.isEmpty {
                Text(entry.metric.title + " on other accounts").font(.callout.weight(.semibold))
                ForEach(others) { other in
                    HStack(spacing: 8) {
                        Text(other.account ?? other.name).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(other.metric.valueText)
                        MidasRemainingBar(percent: other.metric.remainingPercent)
                            .frame(width: 74).accessibilityHidden(true)
                        Text(other.countdown(now)).foregroundStyle(.secondary)
                            .frame(width: 100, alignment: .trailing)
                    }.font(.caption).accessibilityElement(children: .combine)
                }
            }
            Divider()
            self.pin(entry).controlSize(.small)
            HStack {
                Text("Updated " + MidasPanelReading.age(entry.updated, now: now))
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Refresh") { self.retry(entry.id.provider) }
                Button("Open " + entry.name) { self.inspect(entry.id.provider) }
            }.controlSize(.small)
        }
        .padding(12)
        .background(MidasChartStyle.color(entry.id.provider).opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .padding(.bottom, 10)
        .environment(\.midasSeries, entry.id.provider)
    }
}
