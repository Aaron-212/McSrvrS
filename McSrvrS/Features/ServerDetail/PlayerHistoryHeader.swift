import SwiftUI

struct PlayerHistoryHeader: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let reading: PlayerHistory.Reading
    let history: PlayerHistory
    let first: Int
    @Binding var position: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    summary(for: reading).fixedSize(horizontal: true, vertical: false)
                    Spacer()
                    if horizontalSizeClass == .regular { navigation }
                }
                VStack(alignment: .leading) {
                    summary(for: reading)
                    if horizontalSizeClass == .regular { navigation }
                }
            }
            Text(reading.label(for: history.span, in: history.interval))
                .font(.subheadline)
                .foregroundStyle(.secondary)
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

    private var navigation: some View {
        HStack(spacing: 0) {
            Button {
                position = Double(history.page - 1)
            } label: {
                Label("Previous period", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(history.page <= first)
            Button {
                position = 0
            } label: {
                Text("Latest")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(history.page == 0)
            Button {
                position = Double(history.page + 1)
            } label: {
                Label("Next period", systemImage: "chevron.forward")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(history.page >= 0)
        }
        .buttonStyle(.borderless)
    }
}

extension PlayerHistory.Reading {
    var title: LocalizedStringResource {
        guard let counts else { return failed ? "Connection Failed" : "No Data" }
        return counts.lowerBound == counts.upperBound ? "Online" : "Range"
    }

    var value: String {
        guard let counts else { return "—" }
        if counts.lowerBound == counts.upperBound { return counts.lowerBound.formatted() }
        return "\(counts.lowerBound.formatted())–\(counts.upperBound.formatted())"
    }

    func label(for span: PlayerHistorySpan, in window: Range<Date>) -> String {
        guard let interval else {
            return date.formatted(date: .abbreviated, time: .standard)
        }
        let start = interval.lowerBound
        let last = interval.upperBound.addingTimeInterval(-1)
        if span == .hour || (span == .day && interval != window) {
            return (start..<interval.upperBound).formatted(.interval.month().day().hour().minute())
        }
        if span == .year {
            return (start..<last).formatted(.interval.month().year())
        }
        return (start..<last).formatted(.interval.month().day().year())
    }
}
