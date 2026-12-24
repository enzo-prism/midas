import Foundation

/// Identity of one shared usage row, held inline.
///
/// Published identities are 64 lowercase hexadecimal digits. As a `String` each one is a separate 112-byte
/// allocation, and a year of history keeps several copies of hundreds of thousands of them. The same digits
/// fit in 32 inline bytes, which also compare without touching the heap. Any other text is kept unchanged so
/// validation can still reject it.
struct MidasUsageRowID: Hashable, Comparable, Sendable {
    private enum Storage: Hashable {
        case digest(UInt64, UInt64, UInt64, UInt64)
        case text(String)
    }

    private let storage: Storage

    init(_ text: String) {
        self.storage = Self.parse(text) ?? .text(text)
    }

    var isDigest: Bool {
        if case .digest = self.storage { true } else { false }
    }

    /// The inline digits, for hashing a row without building its text.
    var digestWords: [UInt64]? {
        guard case let .digest(first, second, third, fourth) = self.storage else { return nil }
        return [first, second, third, fourth]
    }

    var utf8Count: Int {
        if case let .text(text) = self.storage { text.utf8.count } else { 64 }
    }

    var text: String {
        switch self.storage {
        case let .text(text):
            text
        case let .digest(first, second, third, fourth):
            String(unsafeUninitializedCapacity: 64) { buffer in
                var index = 0
                for word in [first, second, third, fourth] {
                    for shift in stride(from: 60, through: 0, by: -4) {
                        let digit = UInt8(truncatingIfNeeded: word >> UInt64(shift)) & 15
                        buffer[index] = digit + (digit < 10 ? 48 : 87)
                        index += 1
                    }
                }
                return index
            }
        }
    }

    /// First two characters, used to group rows into stable pages.
    var bucket: String {
        switch self.storage {
        case let .text(text): String(text.prefix(2))
        case let .digest(first, _, _, _): Self.buckets[Int(first >> 56)]
        }
    }

    /// The same order as comparing the text.
    static func < (lhs: Self, rhs: Self) -> Bool {
        guard case let .digest(left0, left1, left2, left3) = lhs.storage,
              case let .digest(right0, right1, right2, right3) = rhs.storage
        else { return lhs.text < rhs.text }
        if left0 != right0 { return left0 < right0 }
        if left1 != right1 { return left1 < right1 }
        if left2 != right2 { return left2 < right2 }
        return left3 < right3
    }

    private static let buckets: [String] = (0..<256).map { value in
        let digits = String(value, radix: 16)
        return digits.count == 1 ? "0" + digits : digits
    }

    private static func parse(_ text: String) -> Storage? {
        guard text.utf8.count == 64 else { return nil }
        var words: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)
        var index = 0
        for byte in text.utf8 {
            let digit: UInt8
            switch byte {
            case 48...57: digit = byte - 48
            case 97...102: digit = byte - 87
            default: return nil
            }
            switch index >> 4 {
            case 0: words.0 = words.0 << 4 | UInt64(digit)
            case 1: words.1 = words.1 << 4 | UInt64(digit)
            case 2: words.2 = words.2 << 4 | UInt64(digit)
            default: words.3 = words.3 << 4 | UInt64(digit)
            }
            index += 1
        }
        return .digest(words.0, words.1, words.2, words.3)
    }
}

/// An optional count in eight bytes instead of sixteen. `Int.min` marks a missing value; it is outside every
/// accepted range, so a real `Int.min` is nudged by one and still rejected.
struct MidasCompactCount: Equatable, Sendable {
    private let raw: Int

    init(_ value: Int?) {
        self.raw = value.map { max($0, Int.min + 1) } ?? Int.min
    }

    var value: Int? {
        self.raw == Int.min ? nil : self.raw
    }
}

/// An optional amount in eight bytes. One quiet-NaN pattern marks a missing value; any other NaN stays a NaN
/// and is rejected by validation as before.
struct MidasCompactAmount: Equatable, Sendable {
    private static let missing: UInt64 = 0x7FF8_4D49_4441_5300
    private let bits: UInt64

    init(_ value: Double?) {
        guard let value else {
            self.bits = Self.missing
            return
        }
        self.bits = value.isNaN ? Double.nan.bitPattern : value.bitPattern
    }

    var value: Double? {
        self.bits == Self.missing ? nil : Double(bitPattern: self.bits)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.value == rhs.value
    }
}
