import AppKit
import CodexBarCore
import SwiftUI

struct MidasHistorySettings: View {
    let store: UsageStore
    @AppStorage("midasHistoryKeepDays") private var keep = 0
    @AppStorage("midasNotifySpike") private var spike = false
    @AppStorage("midasNotifyBudget") private var budget = false
    @AppStorage("midasNotifyConnection") private var connection = false
    @AppStorage("midasNotifyLimit") private var limit = false
    @AppStorage("midasNotifyWeekly") private var weekly = false
    @AppStorage("midasDailyBudget") private var threshold = 0.0
    @AppStorage("midasNotifySession") private var sessionAlert = false
    @AppStorage("midasSessionBudget") private var sessionThreshold = 0.0
    @State private var format: MidasArchiveTransfer.Format = .backup
    @State private var password = ""
    @State private var confirmation = ""
    @State private var status = ""
    @State private var busy = false
    @State private var pendingRetention: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("History & alerts").font(.title2.bold())
            VStack(alignment: .leading, spacing: 10) {
                Label("On this Mac", systemImage: "internaldrive").font(.headline)
                Picker("Keep daily records", selection: Binding(get: { self.keep }, set: { value in
                    if value != 0, self.keep == 0 || value < self.keep {
                        self.pendingRetention = value
                    } else { self.setRetention(value) }
                })) {
                    Text("Lifetime").tag(0)
                    Text("Two years").tag(730)
                    Text("One year").tag(365)
                }
                .confirmationDialog(
                    "Remove older daily records from this Mac’s analytics archive?",
                    isPresented: Binding(
                        get: { self.pendingRetention != nil },
                        set: { if !$0 { self.pendingRetention = nil } }))
                {
                    Button("Remove older records", role: .destructive) {
                        if let value = self.pendingRetention { self.setRetention(value) }
                    }
                }
                Text(
                    "History builds as sources report usage. Retention applies to all local analytics accounts. "
                        + "Original logs and synced records stay intact.")
                    .font(.callout).foregroundStyle(.secondary)
                Divider()
                Picker("Export", selection: self.$format) {
                    ForEach(MidasArchiveTransfer.Format.allCases) { format in Text(format.rawValue).tag(format) }
                }
                if self.format == .backup {
                    SecureField("Passphrase · at least 12 characters", text: self.$password)
                    SecureField("Repeat for export", text: self.$confirmation)
                    Text(
                        "Save this passphrase separately. Restore fills missing days "
                            + "for matching accounts and workspaces.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Unencrypted file. Anyone who receives it can see your daily usage.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Button("Export visible history…") { self.save() }
                        .disabled(self.store.analytics.report == nil || self.busy ||
                            (self
                                .format == .backup && (self.password.count < 12 || self.password != self.confirmation)))
                    if self.format == .backup {
                        Button("Restore backup…") { self.restore() }.disabled(self.busy || self.password.count < 12)
                    }
                    if self.busy { ProgressView().controlSize(.small) }
                }
                if !self.status.isEmpty { Text(self.status).font(.callout).textSelection(.enabled) }
            }.midasCard()
            VStack(alignment: .leading, spacing: 10) {
                Label("Notifications", systemImage: "bell").font(.headline)
                Toggle("Weekly recap on the first refresh of each week", isOn: self.$weekly)
                Toggle("Yesterday’s tokens exceeded twice the recent daily average", isOn: self.$spike)
                Toggle("A primary usage window has 10% or less left", isOn: self.$limit)
                Toggle("Sync or a provider failed to refresh", isOn: self.$connection)
                Toggle("Daily estimated spend reached a threshold", isOn: self.$budget)
                if self.budget {
                    TextField("Daily USD", value: self.$threshold, format: .number).frame(maxWidth: 220)
                    if self.threshold <= 0 { Text("Enter a positive amount to enable alerts.").font(.caption) }
                }
                Toggle("A local session reached a daily estimate", isOn: self.$sessionAlert)
                if self.sessionAlert {
                    TextField("USD per session", value: self.$sessionThreshold, format: .number).frame(maxWidth: 220)
                    Text("Enter a positive amount. Uses identifiable local Codex and Claude records only.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("At most one notification of each type per day. Notifications require macOS permission.")
                    .font(.caption).foregroundStyle(.secondary)
            }.midasCard()
        }
    }

    private func setRetention(_ value: Int) {
        self.keep = value
        self.pendingRetention = nil
        self.store.analytics.update(store: self.store, force: true)
    }

    private func save() {
        let panel = NSSavePanel()
        let ext = self.format == .backup ? "midas" : self.format.rawValue.lowercased()
        panel.nameFieldStringValue = "Midas-history." + ext
        guard panel.runModal() == .OK, let url = panel.url, let report = self.store.analytics.report else { return }
        let rows = report.rows + report.bills
        let secret = self.password
        let selected = self.format
        self.busy = true
        Task {
            defer { self.finish() }
            do {
                try await Task.detached(priority: .utility) {
                    let data = try MidasArchiveTransfer.export(rows, format: selected, password: secret)
                    try data.write(to: url, options: .atomic)
                }.value
                self.status = "Exported \(rows.count) provider days."
            } catch { self.status = error.localizedDescription }
        }
    }

    private func restore() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let secret = self.password
        let scopes = self.store.analytics.scopes
        self.busy = true
        Task {
            defer { self.finish() }
            do {
                let rows = try await Task.detached(priority: .utility) {
                    guard let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                          bytes <= 256 * 1024 * 1024
                    else { throw MidasArchiveError.damaged }
                    return try MidasArchiveTransfer.decrypt(Data(contentsOf: url), password: secret)
                        .filter { scopes[$0.provider] == $0.scope }
                }.value
                guard !rows.isEmpty, scopes == self.store.analytics.scopes else {
                    self.status = "No matching history for the current sources."
                    return
                }
                try await self.store.analytics.archive.merge(rows, restoring: true)
                self.store.analytics.update(store: self.store, force: true)
                self.status = "Processed \(rows.count) matching provider days. Existing records were preserved."
            } catch { self.status = error.localizedDescription }
        }
    }

    private func finish() {
        self.busy = false
        self.password = ""
        self.confirmation = ""
    }
}
