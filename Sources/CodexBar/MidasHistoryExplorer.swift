import CodexBarCore
import SwiftUI

/// Keep filtering local to history. The menu bar, budgets and account settings always use their original sources.
struct MidasHistoryExplorer: View {
    let report: MidasInsights
    let store: UsageStore
    let scope: String
    let inspect: (UsageProvider) -> Void
    @Binding var table: Bool
    @Binding var selectedMonth: Date?
    @State var provider: UsageProvider?
    @State private var result: Result?
    @State private var costs = false

    private struct Request: Equatable {
        let revision: UUID
        let provider: UsageProvider?
    }

    private struct Result {
        let request: Request
        let report: MidasInsights
    }

    private var request: Request {
        Request(revision: self.report.revision, provider: self.provider)
    }

    var body: some View {
        let request = self.request
        let ready = self.provider == nil || self.result?.request == request
        let visible = self.provider == nil ? self.report : self.result?.report ?? self.report
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("View", selection: self.$table) {
                    Label("Dashboard", systemImage: "chart.bar").tag(false)
                    Label("Monthly table", systemImage: "tablecells").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 228)
                Spacer()
                Text(self.scope).font(.caption).foregroundStyle(.secondary)
            }
            if self.report.providers.count > 1 {
                self.filters
            }
            Group {
                if self.table {
                    MidasArchiveTable(
                        report: visible,
                        select: { date in
                            self.table = false
                            self.selectedMonth = date
                        },
                        costs: self.$costs,
                        provider: self.provider)
                } else {
                    MidasDashboard(
                        report: visible,
                        store: self.store,
                        inspect: self.inspect,
                        selected: self.selectedMonth,
                        costs: self.$costs)
                }
            }
            .environment(\.midasSeries, self.provider)
            .opacity(ready ? 1 : 0)
            .allowsHitTesting(ready)
            .accessibilityHidden(!ready)
            .overlay(alignment: .top) {
                if !ready { ProgressView("Filtering history…").padding() }
            }
        }
        .task(id: request) {
            guard let selected = request.provider else {
                self.result = nil
                return
            }
            guard self.report.providers.contains(selected) else {
                self.provider = nil
                return
            }
            let source = self.report
            let scoped = await Task.detached(priority: .userInitiated) {
                source.filtered(to: selected)
            }.value
            guard !Task.isCancelled else { return }
            self.result = Result(request: request, report: scoped)
        }
    }

    private var filters: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                self.choice(nil)
                ForEach(self.report.providers, id: \.self) { self.choice($0) }
            }.fixedSize()
            Picker("Provider", selection: self.$provider) {
                Text("All providers").tag(nil as UsageProvider?)
                ForEach(self.report.providers, id: \.self) { id in
                    Text(MidasChartStyle.name(id)).tag(Optional(id))
                }
            }.fixedSize()
        }
    }

    private func choice(_ id: UsageProvider?) -> some View {
        let selected = self.provider == id
        let tint = id.map(MidasChartStyle.color) ?? MidasChartStyle.activity
        let title = id.map(MidasChartStyle.name) ?? "All providers"
        return Button {
            self.provider = selected ? nil : id
        } label: {
            HStack(spacing: 6) {
                if let id {
                    Circle().fill(MidasChartStyle.fill(id)).frame(width: 9, height: 9)
                }
                Text(title).font(.callout.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? tint : MidasTheme.text)
            }
            .padding(.horizontal, 9).frame(height: 26)
            .background(selected ? tint.opacity(0.09) : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? tint.opacity(0.32) : Color.clear))
            .contentShape(Capsule())
        }
        .buttonStyle(MidasRowStyle(radius: 13, compact: true))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(id == nil || selected ? "Show all providers" : "Show only \(title) in history")
    }
}
