import SwiftData
import SwiftUI

struct ServerDetailPlayersChartSection: View {
    let serverID: UUID

    @Environment(\.calendar) private var calendar
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Query private var earliest: [ServerStatus]
    @State private var span: PlayerHistorySpan = .day
    @State private var page: Int? = 0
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
        return ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(first...0, id: \.self) { index in
                    PlayerHistoryPage(
                        serverID: serverID,
                        span: span,
                        interval: span.interval(page: index, now: now, calendar: calendar),
                        selection: $selection
                    ) {
                        if horizontalSizeClass == .regular {
                            navigation(index: index, first: first)
                        }
                    }
                    .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .defaultScrollAnchor(.trailing)
        .scrollPosition(id: $page, anchor: .trailing)
        .id(span)
        .onChange(of: page) { selection = nil }
        .onChange(of: span) { oldSpan, newSpan in
            let oldWindow = oldSpan.interval(page: page ?? 0, now: now, calendar: calendar)
            let anchor = selection ?? oldWindow.upperBound.addingTimeInterval(-1)
            page = max(first, newSpan.page(containing: anchor, now: now, calendar: calendar))
            selection = nil
        }
    }

    private func navigation(index: Int, first: Int) -> some View {
        HStack(spacing: 0) {
            Button {
                page = index - 1
            } label: {
                Label("Previous period", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(index <= first)
            Button {
                page = 0
            } label: {
                Text("Latest")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(index == 0)
            Button {
                page = index + 1
            } label: {
                Label("Next period", systemImage: "chevron.forward")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(index >= 0)
        }
        .buttonStyle(.borderless)
    }
}

private struct PlayerHistoryPage<Controls: View>: View {
    @Environment(\.calendar) private var calendar
    @Query private var statuses: [ServerStatus]
    let span: PlayerHistorySpan
    let interval: Range<Date>
    @Binding var selection: Date?
    let controls: Controls

    init(
        serverID: UUID,
        span: PlayerHistorySpan,
        interval: Range<Date>,
        selection: Binding<Date?>,
        @ViewBuilder controls: () -> Controls
    ) {
        let start = interval.lowerBound
        let end = interval.upperBound
        _statuses = Query(
            filter: #Predicate { status in
                status.server?.id == serverID && status.timestamp >= start && status.timestamp < end
            },
            sort: \.timestamp
        )
        self.span = span
        self.interval = interval
        _selection = selection
        self.controls = controls()
    }

    var body: some View {
        let history = PlayerHistory(span: span, interval: interval, calendar: calendar, statuses: statuses)
        PlayerHistoryChart(history: history, selection: $selection, controls: controls)
    }
}
