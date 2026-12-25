#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Foundation

/// Digest of a page's rows, far cheaper than encoding them as JSON to learn that nothing changed.
/// It must cover every encoded field: a missed one would keep a stale page on disk.
enum MidasUsagePageFingerprint {
    static func digest(
        format: String,
        events: [MidasUsageSyncEvent],
        accountDays: [MidasUsageSyncAccountDay]) -> SHA256.Digest
    {
        var bytes = Bytes()
        bytes.storage.reserveCapacity((events.count + accountDays.count) * 320 + 64)
        bytes.append(format)
        bytes.append(events.count)
        for event in events {
            bytes.append(event.rowID)
            bytes.append(event.provider.rawValue)
            bytes.append(event.day)
            bytes.append(event.observedAt.timeIntervalSinceReferenceDate)
            bytes.append(event.values)
        }
        bytes.append(accountDays.count)
        for row in accountDays {
            bytes.append(row.accountScope)
            bytes.append(row.provider.rawValue)
            bytes.append(row.day)
            bytes.append(row.observedAt.timeIntervalSinceReferenceDate)
            bytes.append(row.values)
        }
        return SHA256.hash(data: bytes.storage)
    }

    /// Strings carry their length and optionals a tag, so different rows never share an encoding.
    private struct Bytes {
        var storage = Data()

        mutating func append(_ value: Int) {
            Swift.withUnsafeBytes(of: Int64(value).littleEndian) { self.storage.append(contentsOf: $0) }
        }

        mutating func append(_ value: Double) {
            Swift.withUnsafeBytes(of: value.bitPattern.littleEndian) { self.storage.append(contentsOf: $0) }
        }

        mutating func append(_ value: String) {
            self.append(value.utf8.count)
            self.storage.append(contentsOf: value.utf8)
        }

        mutating func append(_ value: MidasUsageRowID) {
            guard let words = value.digestWords else {
                self.append(value.text)
                return
            }
            // Text is prefixed with its length; a negative length can only mean inline digits.
            self.append(-1)
            for word in words {
                self.append(Int(bitPattern: UInt(word)))
            }
        }

        mutating func append(_ value: Int?) {
            self.storage.append(value == nil ? 0 : 1)
            if let value { self.append(value) }
        }

        mutating func append(_ value: Double?) {
            self.storage.append(value == nil ? 0 : 1)
            if let value { self.append(value) }
        }

        mutating func append(_ value: String?) {
            self.storage.append(value == nil ? 0 : 1)
            if let value { self.append(value) }
        }

        mutating func append(_ values: MidasUsageSyncValues) {
            self.append(values.tokens)
            self.append(values.requests)
            self.append(values.costUSD)
            self.append(values.apiEquivalentCostUSD)
            self.append(values.tokenMix.inputTokens)
            self.append(values.tokenMix.outputTokens)
            self.append(values.tokenMix.cacheReadTokens)
            self.append(values.tokenMix.cacheCreationTokens)
            self.append(values.tokenMix.reasoningTokens)
            self.append(values.provenance.rawValue)
            self.append(values.model)
            self.append(values.unpricedRequests)
            self.append(values.estimatedRequests)
            self.append(values.pricingRevision)
        }
    }
}

/// Process-local knowledge about immutable page files. Losing it only costs the work it saves.
final class MidasUsagePageMemo: @unchecked Sendable {
    static let shared = MidasUsagePageMemo()

    struct Page {
        let digest: String
        let byteCount: Int
    }

    struct Head {
        let path: String
        let revision: String
        let publication: MidasUsageSyncPublication
    }

    private static let maximumEntries = 32768
    private static let maximumHeadRecords = 1_000_000
    private let lock = NSLock()
    private var pages: [SHA256.Digest: Page] = [:]
    private var identities: [String: String] = [:]
    private var head: Head?

    func page(_ content: SHA256.Digest) -> Page? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.pages[content]
    }

    func remember(_ content: SHA256.Digest, digest: String, byteCount: Int) {
        self.lock.lock()
        defer { self.lock.unlock() }
        if self.pages.count >= Self.maximumEntries { self.pages.removeAll() }
        self.pages[content] = Page(digest: digest, byteCount: byteCount)
    }

    /// Call only after this process has compared or written the file's exact bytes.
    func verify(path: String, identity: String) {
        self.lock.lock()
        defer { self.lock.unlock() }
        if self.identities.count >= Self.maximumEntries { self.identities.removeAll() }
        self.identities[path] = identity
    }

    func isVerified(path: String, identity: String) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.identities[path] == identity
    }

    func head(path: String) -> Head? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.head?.path == path ? self.head : nil
    }

    func rememberHead(_ publication: MidasUsageSyncPublication, revision: String, path: String) {
        self.lock.lock()
        defer { self.lock.unlock() }
        let records = publication.events.count + publication.accountDays.count
        self.head = records <= Self.maximumHeadRecords
            ? Head(path: path, revision: revision, publication: publication) : nil
    }

    func removeAll() {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.pages.removeAll()
        self.identities.removeAll()
        self.head = nil
    }
}

/// Decoded history kept only to avoid repeated work; dropped when the system runs short of memory.
public enum MidasUsageMemoryCaches {
    public static func removeAll() {
        MidasUsagePageMemo.shared.removeAll()
        DecodedPublications.shared.removeAll()
        MuseSessionLogCache.shared.removeAll()
        GeminiTranscriptLogScanner.parsedTranscripts.removeAll()
    }
}
