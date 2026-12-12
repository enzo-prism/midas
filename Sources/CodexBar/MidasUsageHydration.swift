import CodexBarCore
import Darwin
import Foundation

extension MidasUsageSyncCoordinator {
    struct Restored: Sendable {
        let cache: Cache
        let ledger: MidasUsageSyncLedger
        let pending: MidasUsageSyncPublication?
    }

    /// Check identity from the small signed-in workspace checkpoint before loading bulk pages.
    nonisolated static func validatedCheckpoint(
        _ url: URL,
        connection: MidasUsageHubConnection,
        binding: String?,
        fingerprint: String?) -> PagedCache?
    {
        let checkpoint = url.deletingLastPathComponent().appendingPathComponent("hub-checkpoint-v2.json")
        guard let data = try? LocalPersistence.read(checkpoint),
              let value = try? JSONDecoder().decode(PagedCache.self, from: data),
              value.schemaVersion == 3, (try? value.workspace.validate()) != nil,
              value.localDeviceID == connection.deviceID, value.deviceBinding == binding,
              value.workspace.id == connection.workspaceID, value.accountFingerprint == fingerprint else { return nil }
        return value
    }

    nonisolated static func hydrate(url: URL, metadata: PagedCache, now: Date) -> Restored? {
        guard let cache = readPagedCache(legacyURL: url, now: now),
              cache.workspace == metadata.workspace, cache.localDeviceID == metadata.localDeviceID,
              cache.deviceBinding == metadata.deviceBinding,
              cache.accountFingerprint == metadata.accountFingerprint else { return nil }
        var pending: MidasUsageSyncPublication?
        var publications = cache.publications
        let root = url.deletingLastPathComponent()
        let file = root.appendingPathComponent("hub-outbox.json")
        var info = stat()
        if Darwin.lstat(file.path, &info) == 0 {
            guard let data = try? LocalPersistence.read(file),
                  let box = try? JSONDecoder().decode(Outbox.self, from: data),
                  box.schemaVersion == 1, box.workspace == metadata.workspace,
                  box.localDeviceID == metadata.localDeviceID, box.deviceBinding == metadata.deviceBinding,
                  let store = try? MidasUsageCanonicalStore(root: root.appendingPathComponent("hub-outbox-records")),
                  let local = try? store.load(
                      workspaceID: box.workspace.id,
                      deviceID: box.localDeviceID,
                      revision: box.revision,
                      now: now) else { return nil }
            if box.pending {
                pending = local
            } else if !publications.contains(local) {
                publications.append(local)
            }
        } else if errno != ENOENT { return nil }
        guard let ledger = try? MidasUsageSyncLedger(
            publications: publications,
            workspaceID: metadata.workspace.id,
            now: now,
            validation: .canonical) else { return nil }
        return Restored(cache: cache, ledger: ledger, pending: pending)
    }

    nonisolated static func readPagedCache(legacyURL: URL, now: Date) -> Cache? {
        let root = legacyURL.deletingLastPathComponent()
        guard let data = try? LocalPersistence.read(root.appendingPathComponent("hub-checkpoint-v2.json")),
              let value = try? JSONDecoder().decode(
                  PagedCache.self,
                  from: data), value.schemaVersion == 3,
              (try? value.workspace.validate()) != nil,
              value.publications.count <= 128,
              Set(value.publications.map(\.deviceID)).count == value.publications.count,
              let store = try? MidasUsageCanonicalStore(root: root.appendingPathComponent("hub-received-records"))
        else { return nil }
        var publications: [MidasUsageSyncPublication] = []
        for reference in value.publications {
            guard let publication = try? store.load(
                workspaceID: value.workspace.id,
                deviceID: reference.deviceID,
                revision: reference.revision,
                now: now)
            else { return nil }
            publications.append(publication)
        }
        return Cache(
            localDeviceID: value.localDeviceID,
            deviceBinding: value.deviceBinding,
            accountFingerprint: value.accountFingerprint,
            workspace: value.workspace,
            publications: publications,
            pendingLocal: nil,
            lastPublishedAt: value.lastPublishedAt,
            lastReceivedAt: value.lastReceivedAt)
    }
}
