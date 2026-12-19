import Charts
import SwiftUI

struct PlayerHistoryChart<Controls: View>: View {
    let history: PlayerHistory
    @Binding var selection: Date?
    let controls: Controls

    @State private var hoverDate: Date?

    private var selected: PlayerHistory.Reading? { history.reading(at: hoverDate ?? selection) }

    var body: some View {
        let reading = selected ?? history.summary
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        summary(for: reading).fixedSize(horizontal: true, vertical: false)
                        Spacer()
                        controls
                    }
                    VStack(alignment: .leading) {
                        summary(for: reading)
                        controls
                    }
                }
                Text(label(for: reading))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            chart
                .frame(height: 240)
        }
    }

    private func summary(for reading: PlayerHistory.Reading) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(reading.title)
                .font(.caption)
                .fontWeight(.semibold)
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(reading.value)
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                if let counts = reading.counts {
                    Text(counts == 1...1 ? LocalizedStringResource("player") : LocalizedStringResource("players"))
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let ticks = history.countTicks
        let inspected = selected?.date
        return Chart {
            if let inspected {
                RuleMark(x: .value("Time", inspected))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            ForEach(history.readings) { reading in
                if let counts = reading.counts {
                    mark(for: reading, counts: counts)
                        .foregroundStyle(Color.accentColor)
                        .opacity(inspected == nil || inspected == reading.date ? 1 : 0.25)
                        .accessibilityLabel(label(for: reading))
                        .accessibilityValue(reading.value)
                }
            }
        }
        .chartXScale(
            domain: history.interval.lowerBound...history.interval.upperBound,
            range: .plotDimension(padding: history.span == .hour ? 4 : 0)
        )
        .chartYScale(domain: 0...(ticks.last ?? 4), range: .plotDimension(padding: 7))
        .chartXAxis {
            AxisMarks(values: history.ticks) { _ in
                AxisGridLine(stroke: StrokeStyle(dash: [3, 3]))
                AxisValueLabel(format: history.span.axisFormat, centered: false)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: ticks) {
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let frame = proxy.plotFrame {
                    let plot = geometry[frame]
                    interaction(proxy: proxy)
                        .frame(width: plot.width, height: plot.height)
                        .position(x: plot.midX, y: plot.midY)
                }
            }
        }
    }

    @ChartContentBuilder
    private func mark(for reading: PlayerHistory.Reading, counts: ClosedRange<Int>) -> some ChartContent {
        let x = PlottableValue.value("Time", reading.date)
        if counts.lowerBound == counts.upperBound {
            PointMark(x: x, y: .value("Player Count", counts.lowerBound))
                .symbolSize(diameter * diameter)
        } else {
            RuleMark(
                x: x,
                yStart: .value("Minimum", counts.lowerBound),
                yEnd: .value("Maximum", counts.upperBound)
            )
            .lineStyle(StrokeStyle(lineWidth: diameter, lineCap: .round))
        }
    }

    private var diameter: CGFloat {
        switch history.span {
        case .hour, .month: 5
        case .day: 7
        case .week, .quarter, .year: 11
        }
    }

    private func interaction(proxy: ChartProxy) -> some View {
        Rectangle()
            .fill(.clear)
            .contentShape(Rectangle())
            .onTapGesture { location in
                let date = history.reading(at: proxy.value(atX: location.x))?.date
                selection = selection == date ? nil : date
            }
            #if os(macOS)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location): hoverDate = proxy.value(atX: location.x)
                    case .ended: hoverDate = nil
                    }
                }
            #else
                .gesture(
                    LongPressGesture(minimumDuration: 0.3)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { phase in
                            if case .second(true, let drag?) = phase {
                                selection = history.reading(at: proxy.value(atX: drag.location.x))?.date
                            }
                        }
                )
            #endif
    }

    private func label(for reading: PlayerHistory.Reading) -> String {
        guard let interval = reading.interval else {
            return reading.date.formatted(date: .abbreviated, time: .standard)
        }
        let start = interval.lowerBound
        let last = interval.upperBound.addingTimeInterval(-1)
        if history.span == .hour || (history.span == .day && interval != history.interval) {
            return (start..<interval.upperBound).formatted(.interval.month().day().hour().minute())
        }
        if history.span == .year {
            return (start..<last).formatted(.interval.month().year())
        }
        return (start..<last).formatted(.interval.month().day().year())
    }
}

extension PlayerHistory.Reading {
    fileprivate var title: LocalizedStringResource {
        guard let counts else { return failed ? "Connection Failed" : "No Data" }
        return counts.lowerBound == counts.upperBound ? "Online" : "Range"
    }

    fileprivate var value: String {
        guard let counts else { return "—" }
        if counts.lowerBound == counts.upperBound { return counts.lowerBound.formatted() }
        return "\(counts.lowerBound.formatted())–\(counts.upperBound.formatted())"
    }
}
