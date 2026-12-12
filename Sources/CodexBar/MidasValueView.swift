import CodexBarCore
import SwiftUI

struct MidasValueView: View {
    let report: MidasInsights
    let store: UsageStore
    @AppStorage("midasPlanPrices") private var prices = Data()
    private var plans: [String: Double] {
        (try? JSONDecoder().decode([String: Double].self, from: self.prices)) ?? [:]
    }

    private func price(_ id: UsageProvider) -> Binding<Double?> {
        Binding(get: { self.plans[id.rawValue] }, set: { value in
            if let value, !value.isFinite || value < 0 || value > 10_000_000 { return }
            var plans = self.plans
            plans[id.rawValue] = value
            self.prices = (try? JSONEncoder().encode(plans)) ?? self.prices
        })
    }

    var body: some View {
        let month = MidasInsights.Period.month.start(self.report.today)
        let current = self.report.bucket(.month, month)
        let plans = self.plans
        let ids = Set(self.store.enabledProvidersForDisplay() + self.report.providers)
            .sorted { $0.rawValue < $1.rawValue }
        let entered = ids.compactMap { plans[$0.rawValue] }
        let matched = ids.filter { plans[$0.rawValue] != nil }
        let equivalent = MidasMonthlySpend.sum(matched.map { current.parts[$0]?.usd })
        VStack(alignment: .leading, spacing: 15) {
            Text("Subscription value").font(.title2.bold())
            Text(
                "Enter your monthly prices in USD to compare with API rates this month. "
                    + "The comparison doesn’t establish savings.")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Provider")
                    Spacer()
                    Text("Monthly USD").frame(width: 102)
                    Text("API estimate").frame(width: 105, alignment: .trailing)
                    Text("Ratio").frame(width: 58, alignment: .trailing)
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(ids, id: \.self) { id in
                    let part = current.parts[id]
                    HStack {
                        Circle().fill(MidasChartStyle.color(id)).frame(width: 9, height: 9)
                        Text(MidasChartStyle.name(id)).lineLimit(1)
                        Spacer()
                        TextField(
                            "Price",
                            value: self.price(id),
                            format: .number.precision(.fractionLength(0...2)),
                            prompt: Text("—"))
                            .labelsHidden().frame(width: 88)
                            .accessibilityLabel(MidasChartStyle.name(id) + " monthly price")
                        Text(MidasChartStyle.number(part?.usd, costs: true) + (part?.partial == true ? "†" : ""))
                            .frame(width: 112, alignment: .trailing)
                        Text(self.ratio(part?.partial == true ? nil : part?.usd, plans[id.rawValue]))
                            .frame(width: 58, alignment: .trailing)
                    }
                }
                Divider()
                if !entered.isEmpty {
                    let incomplete = matched
                        .contains { current.parts[$0]?.partial != false || current.parts[$0]?.usd == nil }
                    HStack {
                        Text("Entered plans")
                        Spacer()
                        Text(MidasChartStyle.number(entered.reduce(0, +), costs: true))
                        Text(MidasChartStyle.number(equivalent, costs: true) + (incomplete ? "†" : ""))
                            .frame(width: 112, alignment: .trailing)
                        Text(self.ratio(incomplete ? nil : equivalent, entered.reduce(0, +)))
                            .frame(width: 58, alignment: .trailing)
                    }.fontWeight(.semibold)
                }
                Text(
                    "† Partial estimate. Ratio divides estimated usage by the monthly price.")
                    .font(.caption).foregroundStyle(.secondary)
            }.midasCard()
            self.bills(month)
        }.monospacedDigit()
    }

    private func ratio(_ amount: Double?, _ price: Double?) -> String {
        guard let amount, let price, price > 0, (amount / price).isFinite else { return "—" }
        return (amount / price).formatted(.number.precision(.fractionLength(1))) + "×"
    }

    private func bills(_ start: Date) -> some View {
        let bills = Dictionary(grouping: self.report.bills.filter { $0.day >= MidasInsights.key(start) }) {
            MidasChartStyle.name($0.provider) + " · " + $0.currency
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Reported charges this month").font(.headline)
            if bills.isEmpty {
                Text("No billed reports available.").foregroundStyle(.secondary)
            }
            ForEach(bills.keys.sorted(), id: \.self) { key in
                if let rows = bills[key], let amount = MidasMonthlySpend.sum(rows.map(\.billed)),
                   let first = rows.first
                {
                    HStack {
                        Text(key)
                        Spacer()
                        Text(amount.formatted(.currency(code: first.currency)))
                    }
                }
            }
            Text("Billing reports stay separate from plan prices and estimates.").font(.caption)
                .foregroundStyle(.secondary)
        }.midasCard()
    }
}
