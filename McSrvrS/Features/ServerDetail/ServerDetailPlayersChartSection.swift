import SwiftData
import SwiftUI

struct ServerDetailPlayersChartSection: View {
    let serverID: UUID

    @Environment(\.calendar) private var calendar
    @Query private var earliest: [ServerStatus]
    @State private var span: PlayerHistorySpan = .day
    @State private var scroll = PlayerHistoryScroll()
    @State private var selection: Date?

    init(serverID: UUID) {
        self.serverID = serverID
        var query = FetchDescriptor<ServerStatus>(
            predicate: #Predicate { $0.server?.id == serverID },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        query.fetchLimit = 1
        _earliest = Query(query)
    }

    var body: some View {
        SectionView {
            Label("Players Online", systemImage: "chart.bar.fill")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        } content: {
            VStack(spacing: 12) {
                Picker("Select Span", selection: $span) {
                    ForEach(PlayerHistorySpan.allCases, id: \.self) { option in
                        Text(option.abbreviation)
                            .accessibilityLabel(Text(option.title))
                            .tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .buttonSizing(.flexible)

                TimelineView(.everyMinute) { context in
                    history(now: context.date)
                }
            }
        }
        .padding()
    }

    private func history(now: Date) -> some View {
        let first = span.page(containing: earliest.first?.timestamp ?? now, now: now, calendar: calendar)
        let current = max(first, scroll.page)
        return PlayerHistoryWindow(
            serverID: serverID,
            span: span,
            calendar: calendar,
            now: now,
            first: first,
            current: current,
            scroll: scroll,
            selection: $selection
        )
        .id(span)
        .onChange(of: span) { oldSpan, newSpan in
            let oldWindow = oldSpan.interval(page: scroll.page, now: now, calendar: calendar)
            let anchor = selection ?? oldWindow.upperBound.addingTimeInterval(-1)
            scroll.position = Double(max(first, newSpan.page(containing: anchor, now: now, calendar: calendar)))
            selection = nil
        }
    }
}

// The query depends only on the nearest page. The chart tracks fractional positions during a swipe.
@Observable
final class PlayerHistoryScroll {
    private(set) var page = 0
    var position = 0.0 {
        didSet {
            guard position.isFinite else { return }
            let nearest = min(0, Int(position.rounded()))
            if nearest != page { page = nearest }
        }
    }
}

// Keep the full scroll domain stable, but only fetch data for the visible period and its neighbors.
private struct PlayerHistoryWindow: View {
    @Query private var statuses: [ServerStatus]
    let span: PlayerHistorySpan
    let calendar: Calendar
    let first: Int
    let current: Int
    let pages: ClosedRange<Int>
    let intervals: [Range<Date>]
    let scroll: PlayerHistoryScroll
    @Binding var selection: Date?

    init(
        serverID: UUID,
        span: PlayerHistorySpan,
        calendar: Calendar,
        now: Date,
        first: Int,
        current: Int,
        scroll: PlayerHistoryScroll,
        selection: Binding<Date?>
    ) {
        let pages = max(first, current - 1)...min(0, current + 1)
        let intervals = pages.map { span.interval(page: $0, now: now, calendar: calendar) }
        let start = intervals[0].lowerBound
        let end = intervals[intervals.count - 1].upperBound
        _statuses = Query(
            filter: #Predicate { status in
                status.server?.id == serverID && status.timestamp >= start && status.timestamp < end
            },
            sort: \.timestamp
        )
        self.span = span
        self.calendar = calendar
        self.first = first
        self.current = current
        self.pages = pages
        self.intervals = intervals
        self.scroll = scroll
        _selection = selection
    }

    var body: some View {
        let histories = makeHistories()
        PlayerHistoryChart(
            histories: histories,
            current: histories[current - pages.lowerBound],
            first: first,
            scroll: scroll,
            selection: $selection
        )
    }

    private func makeHistories() -> [PlayerHistory] {
        var remaining = statuses[...]
        return zip(pages, intervals).map { page, interval in
            let end = remaining.firstIndex { $0.timestamp >= interval.upperBound } ?? remaining.endIndex
            let samples = remaining[..<end]
            remaining = remaining[end...]
            return PlayerHistory(page: page, span: span, interval: interval, calendar: calendar, statuses: samples)
        }
    }
}
