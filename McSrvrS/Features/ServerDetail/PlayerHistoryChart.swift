import Charts
import SwiftUI

#if os(iOS)
    import UIKit
#endif

struct PlayerHistoryChart: View {
    let histories: [PlayerHistory]
    let current: PlayerHistory
    let first: Int
    @Bindable var scroll: PlayerHistoryScroll
    @Binding var selection: Date?

    @State private var hoverDate: Date?
    @State private var plotFrame = CGRect.zero
    @State private var scrollingTicks: [Int]?

    var body: some View {
        let inspected = current.reading(at: hoverDate ?? selection)
        VStack(alignment: .leading, spacing: 12) {
            PlayerHistoryHeader(
                reading: inspected ?? current.summary,
                history: current,
                first: first,
                position: $scroll.position
            )
            chart(inspected: inspected?.date)
                .frame(height: 240)
        }
    }

    private func chart(inspected: Date?) -> some View {
        let ticks = scrollingTicks ?? current.countTicks
        let timeTicks = histories.flatMap { history in history.ticks.map { history.x(for: $0) } }
        return Chart {
            if let inspected {
                RuleMark(x: .value("Time", current.x(for: inspected)))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            ForEach(histories) { history in
                ForEach(history.readings) { reading in
                    if let counts = reading.counts {
                        mark(at: history.x(for: reading.date), counts: counts)
                            .foregroundStyle(Color.accentColor)
                            .opacity(inspected == nil || inspected == reading.date ? 1 : 0.25)
                            .accessibilityLabel(reading.label(for: history.span, in: history.interval))
                            .accessibilityValue(reading.value)
                    }
                }
            }
        }
        .chartXScale(domain: Double(first)...1.0, range: .plotDimension(padding: 0))
        .chartScrollableAxes(.horizontal)
        .chartXVisibleDomain(length: 1.0)
        .chartScrollPosition(x: $scroll.position)
        .chartScrollTargetBehavior(.paging)
        .chartYScale(domain: 0...(ticks.last ?? 4), range: .plotDimension(padding: 7))
        .chartXAxis {
            AxisMarks(preset: current.span == .week ? .aligned : .automatic, values: timeTicks) { value in
                AxisGridLine(stroke: StrokeStyle(dash: [3, 3]))
                if let x = value.as(Double.self), let history = histories.first(where: { $0.page == Int(floor(x)) }) {
                    AxisValueLabel(centered: false) {
                        Text(history.date(at: x), format: history.span.axisFormat)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: ticks) {
                AxisGridLine()
                AxisValueLabel()
            }
        }
        // The scrolling plot includes the time labels, so clip only at the chart's outer bounds.
        .clipped()
        .chartOverlay { proxy in
            // Measure the visible plot without intercepting touches intended for the chart's scroll view.
            Color.clear
                .allowsHitTesting(false)
                .onGeometryChange(for: CGRect.self) { geometry in
                    guard let frame = proxy.plotContainerFrame else { return .zero }
                    return geometry[frame]
                } action: {
                    plotFrame = $0
                }
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle {
                scrollingTicks = nil
            } else if scrollingTicks == nil {
                scrollingTicks = current.countTicks
            }
        }
        .onChange(of: scroll.position) {
            selection = nil
            hoverDate = nil
        }
        .simultaneousGesture(
            SpatialTapGesture().onEnded { tap in
                let date = readingDate(at: tap.location)
                selection = selection == date ? nil : date
            }
        )
        #if os(macOS)
            .onContinuousHover { phase in
                switch phase {
                case .active(let location): hoverDate = readingDate(at: location)
                case .ended: hoverDate = nil
                }
            }
        #elseif os(iOS)
            .gesture(
                ChartInspectionGesture { location in
                    selection = readingDate(at: location)
                }
            )
        #endif
    }

    private func readingDate(at point: CGPoint) -> Date? {
        guard plotFrame.contains(point), plotFrame.width > 0 else { return nil }
        let x = scroll.position + (point.x - plotFrame.minX) / plotFrame.width
        return current.reading(at: current.date(at: x))?.date
    }

    @ChartContentBuilder
    private func mark(at position: Double, counts: ClosedRange<Int>) -> some ChartContent {
        let x = PlottableValue.value("Time", position)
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
        switch current.span {
        case .hour, .month: 5
        case .day: 7
        case .week, .quarter, .year: 11
        }
    }
}

#if os(iOS)
    // A pan that begins before the hold succeeds belongs to the enclosing scroll views.
    private struct ChartInspectionGesture: UIGestureRecognizerRepresentable {
        let inspect: (CGPoint) -> Void

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let press = UILongPressGestureRecognizer()
            press.minimumPressDuration = 0.3
            return press
        }

        func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
            if press.state == .began || press.state == .changed {
                inspect(context.converter.location(in: .local))
            }
        }
    }
#endif
