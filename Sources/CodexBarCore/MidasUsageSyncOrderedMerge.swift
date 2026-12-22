/// Union of two histories that are already in canonical order, which is every recurring sync.
enum MidasUsageSyncOrderedMerge {
    /// Nil unless both inputs are strictly ordered; the caller then reconciles by identity instead.
    ///
    /// When one side already holds the whole result its own array is returned. Later copies then share
    /// storage and compare equal at once, instead of each step allocating another full history.
    static func merge<Row: Equatable>(
        previous: [Row],
        fresh: [Row],
        precedes: (Row, Row) -> Bool,
        prefers: (Row, Row) -> Bool) -> [Row]?
    {
        guard self.isStrictlyOrdered(previous, precedes), self.isStrictlyOrdered(fresh, precedes) else { return nil }
        if previous.isEmpty { return fresh }
        if fresh.isEmpty { return previous }

        var needsPrevious = false
        var needsFresh = false
        self.walk(previous, fresh, precedes) { old, new in
            guard let old else {
                needsFresh = true
                return
            }
            guard let new else {
                needsPrevious = true
                return
            }
            if prefers(new, old) { needsFresh = true } else if new != old { needsPrevious = true }
        }
        if !needsPrevious { return fresh }
        if !needsFresh { return previous }

        var result: [Row] = []
        result.reserveCapacity(max(previous.count, fresh.count))
        self.walk(previous, fresh, precedes) { old, new in
            if let old, let new {
                result.append(prefers(new, old) ? new : old)
            } else if let row = old ?? new {
                result.append(row)
            }
        }
        return result
    }

    private static func isStrictlyOrdered<Row>(_ rows: [Row], _ precedes: (Row, Row) -> Bool) -> Bool {
        for index in rows.indices.dropFirst() where !precedes(rows[index - 1], rows[index]) {
            return false
        }
        return true
    }

    /// Visits each identity once, in order, with the row from either or both sides.
    private static func walk<Row>(
        _ previous: [Row],
        _ fresh: [Row],
        _ precedes: (Row, Row) -> Bool,
        _ visit: (Row?, Row?) -> Void)
    {
        var left = 0
        var right = 0
        while left < previous.count, right < fresh.count {
            if precedes(previous[left], fresh[right]) {
                visit(previous[left], nil)
                left += 1
            } else if precedes(fresh[right], previous[left]) {
                visit(nil, fresh[right])
                right += 1
            } else {
                visit(previous[left], fresh[right])
                left += 1
                right += 1
            }
        }
        while left < previous.count {
            visit(previous[left], nil)
            left += 1
        }
        while right < fresh.count {
            visit(nil, fresh[right])
            right += 1
        }
    }
}
