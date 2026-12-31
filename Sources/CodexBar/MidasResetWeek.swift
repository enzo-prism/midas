import CodexBarCore
import SwiftUI

/// Each colored section counts windows, never percentages or equivalent amounts of work.
struct MidasResetWeek: View {
    let schedule: MidasLimits.Schedule
    let now: Date
    @Binding var browser: MidasLimits.Browser
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered: Date?

    var body: some View {
        let days = self.schedule.week(at: self.now)
        let count = days.reduce(0) { $0 + $1.count }
        let peak = days.map(\.count).max() ?? 0
        let next = self.schedule.next
        HStack(spacing: 16) {
            self.headline(next)
                .frame(minWidth: 140, maxWidth: .infinity, alignment: .leading)
            Divider()
            VStack(spacing: 5) {
                HStack {
                    Text("Next 7 days").fontWeight(.semibold)
                    Spacer()
                    if let day = days.first(where: { $0.id == self.hovered }) {
                        Text(day.id, format: .dateTime.month().day())
                        Text("·  \(day.count)")
                    } else {
                        Text(count == 1 ? "1 reset" : "\(count) resets")
                    }
                }
                .font(.callout).padding(.horizontal, 4)
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(days) { day in
                        self.column(day, peak: peak, today: day.id == days.first?.id)
                    }
                }
            }
            .frame(minWidth: 220, maxWidth: .infinity)
        }
        .padding(16)
        .midasSurface(providerTint: true)
        .environment(\.midasSeries, next?.id.provider)
        .onChange(of: days.map(\.id)) { _, ids in
            if case let .day(date) = self.browser.filter, !ids.contains(date) { self.browser.select(.all) }
        }
    }

    @ViewBuilder private func headline(_ entry: MidasLimits.Entry?) -> some View {
        if let entry, let reset = entry.metric.resetsAt {
            VStack(alignment: .leading, spacing: 6) {
                Label("Next reset", systemImage: "clock.arrow.circlepath")
                    .font(.callout.weight(.semibold)).foregroundStyle(MidasChartStyle.color(entry.id.provider))
                Text(entry.countdown(self.now))
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)
                HStack(spacing: 6) {
                    MidasProviderLogo(provider: entry.id.provider, size: 15).accessibilityHidden(true)
                    Text(entry.title).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                }
                Text(entry.metric.title + " · " + reset.formatted(.dateTime.weekday().hour().minute()))
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .help(entry.title + " · " + reset.formatted(date: .complete, time: .shortened))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Label("No upcoming resets", systemImage: "clock.badge.questionmark").font(.headline)
                Text(self.schedule.current.isEmpty
                    ? "Refresh to check the last known limits."
                    : "No reset times reported for current limits.")
                    .foregroundStyle(MidasTheme.secondaryText).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func column(_ day: MidasLimits.Day, peak: Int, today: Bool) -> some View {
        let selected = self.browser.filter == .day(day.id)
        let ink = selected ? MidasTheme.gold : MidasTheme.text
        let label = today ? "Today" : day.id.formatted(.dateTime.weekday(.abbreviated))
        let description = day.segments.map { "\(MidasChartStyle.name($0.id)) \($0.count)" }.joined(separator: ", ")
        let date = day.id.formatted(date: .complete, time: .omitted)
        let summary = day.count == 1 ? "1 reset" : "\(day.count) resets"
        return Button {
            self.browser.select(selected ? .all : .day(day.id))
        } label: {
            VStack(spacing: 4) {
                Text(!day.segments.isEmpty ? String(day.count) : "–")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(day.segments.isEmpty ? MidasTheme.secondaryText : ink)
                ZStack(alignment: .bottom) {
                    Rectangle().fill(MidasTheme.secondaryText.opacity(0.35)).frame(height: 1)
                    VStack(spacing: 0) {
                        ForEach(day.segments) { segment in
                            Rectangle()
                                .fill(self.differentiate ? ink : MidasChartStyle.fill(segment.id))
                                .frame(height: 38 * CGFloat(segment.count) / CGFloat(max(1, peak)))
                        }
                    }.clipShape(RoundedRectangle(cornerRadius: 3))
                }.frame(width: 18, height: 38, alignment: .bottom)
                Text(label).font(.caption.weight(today || selected ? .semibold : .regular))
                    .lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(ink)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 5)
            .background(selected ? ink.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(ink, lineWidth: self.contrast == .increased ? 2 : 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(radius: 7))
        .disabled(day.segments.isEmpty && !selected)
        .onHover { inside in
            if inside { self.hovered = day.id } else if self.hovered == day.id { self.hovered = nil }
        }
        .help([date, summary, description].filter { !$0.isEmpty }.joined(separator: " · "))
        .accessibilityLabel(date)
        .accessibilityValue(summary + " " + description)
        .accessibilityHint(selected ? "Show every limit" : "Show limits resetting this day")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
