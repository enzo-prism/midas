import Foundation

/// Reads the timestamps found in session logs, status feeds and provider replies.
///
/// `ISO8601DateFormatter` costs microseconds per value, and creating one costs far more. A refresh reads
/// tens of thousands of timestamps, nearly all in one plain shape, so that shape is computed directly.
/// Anything else still goes to the formatter, and both paths return bit-identical dates.
public enum MidasTimestamp {
    public static func date(fromISO8601 text: String) -> Date? {
        if let date = self.plainDate(text) { return date }
        let formatters = Formatters.shared
        formatters.lock.lock()
        defer { formatters.lock.unlock() }
        return formatters.withFractional.date(from: text) ?? formatters.plain.date(from: text)
    }

    /// True for an existing calendar day written as `yyyy-MM-dd`.
    public static func isCalendarDay(_ text: String) -> Bool {
        var text = text
        return text.withUTF8 { bytes in
            bytes.count == 10 && self.daysSinceEpoch(bytes) != nil
        }
    }

    private final class Formatters: @unchecked Sendable {
        static let shared = Formatters()
        let lock = NSLock()
        let withFractional = ISO8601DateFormatter()
        let plain = ISO8601DateFormatter()

        init() {
            self.withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            self.plain.formatOptions = [.withInternetDateTime]
        }
    }

    /// `yyyy-MM-ddTHH:mm:ss`, optionally `.SSS`, then `Z` or `±HH:mm`. Nil means "ask the formatter".
    static func plainDate(_ text: String) -> Date? {
        var text = text
        return text.withUTF8 { bytes -> Date? in
            guard bytes.count >= 20, bytes[10] == 0x54, bytes[13] == 0x3A, bytes[16] == 0x3A,
                  let days = self.daysSinceEpoch(bytes),
                  let hour = self.digits(bytes, 11, 2), hour < 24,
                  let minute = self.digits(bytes, 14, 2), minute < 60,
                  let second = self.digits(bytes, 17, 2), second < 60
            else { return nil }
            var zone = 19
            var milliseconds = 0
            if bytes[19] == 0x2E {
                guard bytes.count >= 24, let fraction = self.digits(bytes, 20, 3) else { return nil }
                milliseconds = fraction
                zone = 23
            }
            var offsetMinutes = 0
            if bytes[zone] == 0x5A {
                guard bytes.count == zone + 1 else { return nil }
            } else {
                guard bytes[zone] == 0x2B || bytes[zone] == 0x2D, bytes.count == zone + 6, bytes[zone + 3] == 0x3A,
                      let hours = self.digits(bytes, zone + 1, 2), hours < 24,
                      let minutes = self.digits(bytes, zone + 4, 2), minutes < 60
                else { return nil }
                offsetMinutes = (hours * 60 + minutes) * (bytes[zone] == 0x2B ? 1 : -1)
            }
            let seconds = days * 86400 + hour * 3600 + minute * 60 + second - offsetMinutes * 60
            // The formatter works in whole milliseconds since 1970; the same rounding keeps dates identical.
            return Date(timeIntervalSince1970: Double(seconds * 1000 + milliseconds) / 1000)
        }
    }

    /// Days from 1970-01-01 for a leading `yyyy-MM-dd`. Years before 1600 are left to the formatter.
    private static func daysSinceEpoch(_ bytes: UnsafeBufferPointer<UInt8>) -> Int? {
        guard bytes[4] == 0x2D, bytes[7] == 0x2D,
              let year = self.digits(bytes, 0, 4), year >= 1600,
              let month = self.digits(bytes, 5, 2), (1...12).contains(month),
              let day = self.digits(bytes, 8, 2), day >= 1
        else { return nil }
        let isLeap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let lengths = [31, isLeap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard day <= lengths[month - 1] else { return nil }
        // Count from March so the leap day is the last day of the counted year.
        let shiftedYear = month <= 2 ? year - 1 : year
        let shiftedMonth = month <= 2 ? month + 9 : month - 3
        return shiftedYear * 365 + shiftedYear / 4 - shiftedYear / 100 + shiftedYear / 400
            + (shiftedMonth * 153 + 2) / 5 + day - 1 - 719_468
    }

    private static func digits(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ count: Int) -> Int? {
        var value = 0
        for index in start..<(start + count) {
            let digit = Int(bytes[index]) - 48
            guard (0...9).contains(digit) else { return nil }
            value = value * 10 + digit
        }
        return value
    }
}
