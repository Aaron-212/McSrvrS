#if DEBUG
    import Foundation
    import SwiftData
    import os

    @MainActor
    struct DebugSampleServer {
        static let shared = DebugSampleServer()

        let container: ModelContainer
        let server: Server

        private init?() {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
            do {
                container = try ModelContainer(for: Server.self, ServerStatus.self, configurations: configuration)
                server = Server(name: "Sample Server", address: "sample.invalid", orderIndex: 0)
                container.mainContext.insert(server)
                populateHistory(now: .now, calendar: .current)
                try container.mainContext.save()
            } catch {
                log.error("Could not create the debug sample server: \(error)")
                return nil
            }
        }

        private func populateHistory(now: Date, calendar: Calendar) {
            // Keep older days sparse while varying the weekly and monthly peaks.
            let today = calendar.startOfDay(for: now)
            for daysAgo in 2...365 where daysAgo % 31 != 3 {
                guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
                let month = calendar.component(.month, from: day)
                let peak = 12 + (month * 7) % 20 + (daysAgo * 5) % 13
                record(at: day.addingTimeInterval(4 * 3600), players: daysAgo % 6)
                record(at: day.addingTimeInterval(19 * 3600), players: peak)
            }

            // Include an empty hour, a failed check, and a real zero in the recent history.
            let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            let minutes = Int(now.timeIntervalSince(yesterday) / 60)
            for minutesAgo in stride(from: minutes - minutes % 5, through: 0, by: -5) {
                let date = now.addingTimeInterval(-Double(minutesAgo * 60))
                let hour = calendar.component(.hour, from: date)
                if minutesAgo >= 120 {
                    guard minutesAgo.isMultiple(of: 30), hour != 6 else { continue }
                    if hour == 7 {
                        record(at: date, players: nil)
                        continue
                    }
                }
                let activity = max(0, 15 - abs(19 - hour))
                let count = hour == 5 ? 0 : activity * 2 + (minutesAgo / 5 * 7) % 9
                record(at: date, players: count)
            }
            server.lastSeenDate = now
            server.lastUpdatedDate = now
        }

        private func record(at date: Date, players: Int?) {
            let state: ServerStatus.StatusState
            if let players {
                state = .success(
                    .init(
                        version: .init(name: "1.21", protocol: 769),
                        players: .init(max: 64, online: UInt32(players), sample: nil),
                        motd: nil,
                        favicon: nil,
                        latency: 24
                    )
                )
            } else {
                state = .error("Connection failed")
            }
            let status = ServerStatus(server: server, state: state)
            status.timestamp = date
            container.mainContext.insert(status)
        }
    }
#endif
