import Foundation
import SwiftUI

/// Keep ordinary countdowns at minute cadence, but retire readings as soon as they expire.
/// The clock only invalidates views. It never starts a provider refresh.
struct MidasLimitClock: TimelineSchedule {
    let boundaries: [Date]

    init(_ limits: MidasLimits, pinned: MidasLimits.Entry? = nil) {
        var dates = Set<Date>()
        for entry in limits.entries + [pinned].compactMap(\.self) where !entry.lastKnown {
            if let reset = entry.metric.resetsAt { dates.insert(reset) }
            if let updated = entry.updated {
                dates.insert(updated.addingTimeInterval(-60))
                dates.insert(updated.addingTimeInterval(901))
            }
        }
        self.boundaries = dates.sorted()
    }

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> some Sequence<Date> {
        let boundaries = self.boundaries
        return sequence(first: startDate) { previous in
            let next = (previous.timeIntervalSinceReferenceDate / 60).rounded(.down) + 1
            let minute = Date(timeIntervalSinceReferenceDate: next * 60)
            if let boundary = boundaries.first(where: { $0 > previous && $0 < minute }) { return boundary }
            return minute
        }
    }
}
