import CodexBarCore
import SwiftUI

struct MidasSourceDetail: View {
    let store: UsageStore
    let provider: UsageProvider
    let rows: [MidasDayRecord]
    let costs: Bool
    let inspect: () -> Void
    let chooseDay: (Date) -> Void
    @State private var model: String?
    @State private var activity: MidasSessionActivity?
    @State private var devices: [(String, Int)]?
    @State private var loading = false
    @State private var error: String?
    @State private var project: String?
    @State private var group = "Project"

    private var canRead: Bool {
        !self.store.settings.hidePersonalInfo && (self.provider == .claude ||
            (self.provider == .codex && self.store.settings.midasCodexAccountEmailFilter == nil &&
                (!self.store.settings.midasCloudUsageEnabled || self.store.usesSyncedUsage(for: .codex))))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(self.rows.count) recorded days · " + Set(self.rows.map(\.provenance)).sorted()
                .joined(separator: ", "))
                .font(.caption).foregroundStyle(.secondary)
            if let updated = self.rows.map(\.updated).max() {
                Text("Last recorded \(updated.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            let repriced = self.rows.filter { $0.originalEstimate != nil && $0.estimate != $0.originalEstimate }
            if !repriced.isEmpty {
                DisclosureGroup("Estimate revisions · \(repriced.count) days") {
                    ForEach(repriced) { day in
                        HStack {
                            Text(day.day)
                            Spacer()
                            Text(MidasChartStyle.number(day.originalEstimate, costs: true))
                            Image(systemName: "arrow.right")
                            Text(MidasChartStyle.number(day.estimate, costs: true))
                        }
                    }
                }
            }
            let models = Dictionary(grouping: self.rows.flatMap(\.models), by: \.name)
            if !models.isEmpty {
                DisclosureGroup("Models · \(models.count)") {
                    ForEach(models.keys.sorted(), id: \.self) { name in
                        let values = models[name] ?? []
                        let amount = self.costs ? MidasMonthlySpend.sum(values.map(\.usd)) :
                            MidasMonthlySpend.sum(values.map(\.tokens)).map(Double.init)
                        HStack {
                            Text(name).lineLimit(1)
                            Spacer()
                            Text(MidasChartStyle.number(amount, costs: self.costs))
                        }
                    }
                }
            }
            if self.rows.count > 1 {
                DisclosureGroup("Recorded days") {
                    LazyVStack {
                        ForEach(self.rows.reversed()) { row in
                            Button {
                                if let date = MidasDayKey(row.day)?.date { self.chooseDay(date) }
                            } label: {
                                HStack {
                                    Text(row.day)
                                    Spacer()
                                    Text(MidasChartStyle.number(
                                        self.costs ? row.estimate : row.tokens.map(Double.init),
                                        costs: self.costs))
                                    Image(systemName: "chevron.right")
                                }.contentShape(Rectangle())
                            }.buttonStyle(MidasRowStyle(inset: 5, radius: 6))
                        }
                    }
                }
            }
            if self.store.usesSyncedUsage(for: self.provider), !self.store.settings.hidePersonalInfo {
                Button("Inspect devices") { self.loadDevices() }.disabled(self.loading)
                if let devices {
                    Text("Reported tokens before cross-device deduplication. Copies may overlap.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(devices.indices, id: \.self) { index in
                        HStack {
                            Text(devices[index].0)
                            Spacer()
                            Text(devices[index].1.formatted())
                        }
                    }
                }
            }
            if self.canRead {
                Button("Explore projects and sessions on this Mac") { self.loadActivity() }.disabled(self.loading)
                if let activity {
                    if activity.tokens.isEmpty {
                        Text("No attributable local session records in this period.")
                    } else {
                        self.localRows(activity)
                    }
                }
            }
            if self.loading { ProgressView().controlSize(.small) }
            if let error { Text(error).font(.caption) }
            Button("Open provider history", action: self.inspect).buttonStyle(.link)
        }.padding(12).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
    }

    private func localRows(_ activity: MidasSessionActivity) -> some View {
        let matching = activity.tokens.filter { entry in
            (self.model == nil || self.model == entry.key.model) &&
                (self.project == nil || self.project == entry.key.project)
        }
        let grouped = Dictionary(grouping: matching) { entry in
            switch self.group {
            case "Agent": entry.key.agent
            case "Session": entry.key.session
            case "Hour": entry.key.hour.map { String(format: "%02d:00", $0) } ?? "Unknown"
            default: entry.key.project
            }
        }
        let values = grouped.mapValues { entries -> Double in
            if self.costs { return MidasMonthlySpend.sum(entries.map { activity.estimates[$0.key] }) ?? -1 }
            return Double(MidasMonthlySpend.sum(entries.map { Optional($0.value) }) ?? -1)
        }
        let names = self.group == "Hour" ? values.keys.sorted() : values.keys.sorted { values[$0]! > values[$1]! }
        return VStack(alignment: .leading, spacing: 8) {
            Text(
                "Local cached usage only · \(self.store.usesSyncedUsage(for: self.provider) ? "UTC" : "local time"). "
                    + "Identifiable sessions · † partial pricing.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Model", selection: self.$model) {
                Text("All models").tag(String?.none)
                ForEach(Set(activity.tokens.keys.map(\.model)).sorted(), id: \.self) { Text($0).tag(Optional($0)) }
            }
            if let project { Button("Clear project filter · " + project) { self.project = nil } }
            Picker("Group", selection: self.$group) {
                ForEach(["Project", "Session", "Agent", "Hour"], id: \.self) { Text($0) }
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView {
                LazyVStack {
                    ForEach(names, id: \.self) { name in
                        HStack {
                            if self.group == "Project" {
                                Button(name) { self.project = name; self.group = "Session" }.buttonStyle(.link)
                            } else {
                                Text(self.group == "Session" ? String(name.suffix(12)) : name)
                            }
                            Spacer()
                            let amount = values[name] ?? -1
                            let partial = self.costs && grouped[name]?
                                .contains { activity.unpriced.contains($0.key) } == true
                            Text(amount < 0 ? "—" : MidasChartStyle
                                .number(amount, costs: self.costs) + (partial ? "†" : ""))
                        }
                    }
                }
            }.frame(height: min(200, CGFloat(names.count * 24 + 4)))
        }
    }

    private func loadActivity() {
        let days = Set(self.rows.map(\.day))
        let id = self.provider
        let shared = self.store.usesSyncedUsage(for: id)
        self.loading = true
        Task {
            defer { self.loading = false }
            do {
                self.activity = try await Task.detached(priority: .utility) {
                    try MidasSessionActivity.read(
                        provider: id,
                        shared: shared,
                        days: days,
                        zone: shared ? .gmt : .current)
                }.value
            } catch { self.error = "Couldn’t read the local activity index." }
        }
    }

    private func loadDevices() {
        let publications = self.store.midasUsageSync.activityPublications
        let days = Set(self.rows.map(\.day))
        let id = self.provider
        self.loading = true
        Task {
            defer { self.loading = false }
            self.devices = await Task.detached(priority: .utility) {
                publications.compactMap { publication -> (String, Int)? in
                    let events = MidasUsageSyncLedger.canonicalDisplayEvents(publication)
                        .filter { $0.provider == id && days.contains($0.day) }.map(\.values.tokens)
                    let accounts = publication.accountDays.filter { $0.provider == id && days.contains($0.day) }
                        .map(\.values.tokens)
                    guard let count = MidasMonthlySpend.sum(events + accounts) else { return nil }
                    return (publication.deviceName, count)
                }
            }.value
        }
    }
}
