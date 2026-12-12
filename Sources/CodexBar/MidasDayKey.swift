import Foundation

/// A validated source-calendar key. Comparing these keys needs no time zone or DateFormatter.
/// Only charts need the neutral UTC coordinate.
struct MidasDayKey {
    let year: Int
    let month: Int
    let day: Int

    init?(_ key: String) {
        guard key.utf8.count == 10 else { return nil }
        var year = 0
        var month = 0
        var day = 0
        for (index, byte) in key.utf8.enumerated() {
            if index == 4 || index == 7 {
                guard byte == 45 else { return nil }
                continue
            }
            guard (48...57).contains(byte) else { return nil }
            let digit = Int(byte - 48)
            switch index {
            case 0...3: year = year * 10 + digit
            case 5...6: month = month * 10 + digit
            default: day = day * 10 + digit
            }
        }
        guard year > 0, (1...12).contains(month), day > 0 else { return nil }
        let length = switch month {
        case 2: year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400)) ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
        guard day <= length else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    var date: Date? {
        Self.calendar.date(from: DateComponents(year: self.year, month: self.month, day: self.day))
    }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale.current
        calendar.timeZone = .gmt
        return calendar
    }()
}
