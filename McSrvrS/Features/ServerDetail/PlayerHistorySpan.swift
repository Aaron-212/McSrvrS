import Foundation

enum PlayerHistorySpan: CaseIterable {
    case hour, day, week, month, quarter, year

    var title: LocalizedStringResource {
        switch self {
        case .hour: "Hour"
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .quarter: "Quarter"
        case .year: "Year"
        }
    }

    var abbreviation: LocalizedStringResource {
        switch self {
        case .hour: "H"
        case .day: "D"
        case .week: "W"
        case .month: "M"
        case .quarter: "3M"
        case .year: "Y"
        }
    }

    // Page zero contains the present. Older pages have negative indices.
    private var length: (unit: Calendar.Component, count: Int) {
        switch self {
        case .hour: (.minute, 60)
        case .day: (.day, 1)
        case .week: (.day, 7)
        case .month: (.day, 30)
        case .quarter: (.day, 91)
        case .year: (.month, 12)
        }
    }

    func page(containing date: Date, now: Date, calendar: Calendar) -> Int {
        let (unit, count) = length
        guard let start = calendar.dateInterval(of: unit, for: date)?.start,
            let end = calendar.dateInterval(of: unit, for: now)?.start
        else { return 0 }
        let distance = calendar.dateComponents([unit], from: start, to: end).value(for: unit) ?? 0
        return -max(0, distance) / count
    }

    func interval(page: Int, now: Date, calendar: Calendar) -> Range<Date> {
        let (unit, count) = length
        let latestEnd = calendar.dateInterval(of: unit, for: now)?.end ?? now
        let end = calendar.date(byAdding: unit, value: page * count, to: latestEnd) ?? latestEnd
        let start = calendar.date(byAdding: unit, value: -count, to: end) ?? end
        return start..<end
    }

    func buckets(in interval: Range<Date>, calendar: Calendar) -> [Range<Date>] {
        guard self != .hour else { return [] }
        let unit: Calendar.Component = self == .day ? .hour : self == .year ? .month : .day
        let step = self == .quarter ? 7 : 1
        var result: [Range<Date>] = []
        var start = interval.lowerBound
        while start < interval.upperBound,
            let next = calendar.date(byAdding: unit, value: step, to: start), next > start
        {
            let end = min(next, interval.upperBound)
            result.append(start..<end)
            start = end
        }
        return result
    }

    var axisFormat: Date.FormatStyle {
        switch self {
        case .hour: .dateTime.hour().minute()
        case .day: .dateTime.hour()
        case .week: .dateTime.weekday(.abbreviated)
        case .month, .quarter: .dateTime.month(.abbreviated).day()
        case .year: .dateTime.month(.abbreviated)
        }
    }
}
