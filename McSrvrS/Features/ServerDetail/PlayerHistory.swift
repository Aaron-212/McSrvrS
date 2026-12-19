import Foundation

struct PlayerHistory: Identifiable {
    struct Reading: Identifiable {
        let date: Date
        let interval: Range<Date>?
        var counts: ClosedRange<Int>?
        var failed = false

        var id: Date { date }

        mutating func include(_ status: ServerStatus) {
            switch status.state {
            case .loading: break
            case .error: failed = true
            case .success(let data):
                guard let players = data.players else { return }
                let count = Int(players.online)
                include(count...count)
            }
        }

        mutating func include(_ range: ClosedRange<Int>) {
            let low = min(counts?.lowerBound ?? range.lowerBound, range.lowerBound)
            let high = max(counts?.upperBound ?? range.upperBound, range.upperBound)
            counts = low...high
        }
    }

    var id: Int { page }

    let page: Int
    let span: PlayerHistorySpan
    let interval: Range<Date>
    let readings: [Reading]
    let summary: Reading

    // The query supplies completed and in-flight checks in ascending time order.
    // Consume each check once, keeping empty intervals available for inspection.
    init(
        page: Int, span: PlayerHistorySpan, interval: Range<Date>, calendar: Calendar,
        statuses: ArraySlice<ServerStatus>
    ) {
        self.page = page
        self.span = span
        self.interval = interval
        var readings: [Reading] = []
        if span == .hour {
            for status in statuses where !status.isLoading {
                var reading = Reading(date: status.timestamp, interval: nil)
                reading.include(status)
                readings.append(reading)
            }
        } else {
            var remaining = statuses
            for bucket in span.buckets(in: interval, calendar: calendar) {
                let duration = bucket.upperBound.timeIntervalSince(bucket.lowerBound)
                let midpoint = bucket.lowerBound.addingTimeInterval(duration / 2)
                var reading = Reading(date: midpoint, interval: bucket)
                while let status = remaining.first, status.timestamp < bucket.upperBound {
                    reading.include(status)
                    remaining = remaining.dropFirst()
                }
                readings.append(reading)
            }
        }
        var summary = Reading(date: interval.lowerBound, interval: interval)
        for reading in readings {
            if let counts = reading.counts { summary.include(counts) }
            if reading.failed { summary.failed = true }
        }
        self.readings = readings
        self.summary = summary
    }

    // Give each calendar period exactly one chart unit, even across DST and leap years.
    func x(for date: Date) -> Double {
        Double(page) + date.timeIntervalSince(interval.lowerBound)
            / interval.upperBound.timeIntervalSince(interval.lowerBound)
    }

    func date(at x: Double) -> Date {
        let duration = interval.upperBound.timeIntervalSince(interval.lowerBound)
        return interval.lowerBound.addingTimeInterval((x - Double(page)) * duration)
    }

    func reading(at date: Date?) -> Reading? {
        guard let date, interval.contains(date) else { return nil }
        if span == .hour {
            return readings.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }
        return readings.first { $0.interval?.contains(date) == true }
    }

    var ticks: [Date] {
        let step: Int
        switch span {
        case .hour:
            return (0..<4).map { interval.lowerBound.addingTimeInterval(Double($0) * 900) }
        case .day: step = 6
        case .week: return readings.map(\.date)
        case .month: step = 7
        case .quarter, .year: step = 3
        }
        // Leave space for the first label of the next period at the page boundary.
        return stride(from: 0, to: readings.count, by: step).prefix(4).compactMap { readings[$0].interval?.lowerBound }
    }

    var countTicks: [Int] {
        let peak = summary.counts?.upperBound ?? 0
        var scale = 1
        while peak > scale * 25 { scale *= 10 }
        let step = [1, 2, 5].map { $0 * scale }.first { $0 * 5 >= peak } ?? 5 * scale
        let divisions = max(2, (peak + step - 1) / step)
        return (0...divisions).map { $0 * step }
    }
}
