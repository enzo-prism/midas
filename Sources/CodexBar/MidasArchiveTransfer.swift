import CommonCrypto
import CryptoKit
import Foundation

enum MidasArchiveTransfer {
    enum Format: String, CaseIterable, Identifiable {
        case csv = "CSV", json = "JSON", backup = "Encrypted backup"
        var id: String {
            self.rawValue
        }
    }

    static func export(_ rows: [MidasDayRecord], format: Format, password: String = "") throws -> Data {
        if format == .csv {
            var lines = ["day,provider,tokens,estimated_usd,billed,billing_currency,partial,provenance,source_updated"]
            let iso = ISO8601DateFormatter()
            for r in rows {
                let fields = [
                    r.day,
                    r.provider.rawValue,
                    r.tokens.map(String.init) ?? "",
                    r.estimate.map { String($0) } ?? "",
                    r.billed.map { String($0) } ?? "",
                    r.currency,
                    String(r.partial),
                    r.provenance,
                    iso.string(from: r.updated),
                ]
                lines.append(fields.map(Self.csv).joined(separator: ","))
            }
            return Data((lines.joined(separator: "\r\n") + "\r\n").utf8)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .millisecondsSince1970
        let data = try encoder.encode(rows)
        if format == .json { return data }
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let key = try Self.derive(password, salt: salt)
        guard let box = try AES.GCM.seal(data, using: key).combined else { throw MidasArchiveError.damaged }
        return Data("MIDAS01".utf8) + salt + box
    }

    private static func csv(_ field: String) -> String {
        let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
        let prefix = escaped.first.map { "=+-@\t\r\n".contains($0) } == true ? "'" : ""
        return "\"\(prefix)\(escaped)\""
    }

    private static func derive(_ password: String, salt: Data) throws -> SymmetricKey {
        guard password.count >= 12 else { throw MidasArchiveError.passphrase }
        var bytes = [UInt8](repeating: 0, count: 32)
        let result = salt.withUnsafeBytes { raw in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                password,
                password.utf8.count,
                raw.bindMemory(to: UInt8.self).baseAddress,
                salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                600_000,
                &bytes,
                bytes.count)
        }
        guard result == kCCSuccess else { throw MidasArchiveError.damaged }
        return SymmetricKey(data: bytes)
    }

    static func decrypt(_ data: Data, password: String) throws -> [MidasDayRecord] {
        guard data.count > 50, data.starts(with: "MIDAS01".utf8) else { throw MidasArchiveError.damaged }
        let key = try Self.derive(password, salt: Data(data.dropFirst(7).prefix(16)))
        do {
            let plaintext = try AES.GCM.open(AES.GCM.SealedBox(combined: data.dropFirst(23)), using: key)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .millisecondsSince1970
            let rows = try decoder.decode([MidasDayRecord].self, from: plaintext)
            guard rows.allSatisfy(\.valid) else { throw MidasArchiveError.damaged }
            return rows
        } catch { throw MidasArchiveError.damaged }
    }
}
