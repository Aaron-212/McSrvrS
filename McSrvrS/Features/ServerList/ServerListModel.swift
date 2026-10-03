import Foundation
import SwiftUI

struct ServerListFilter: Equatable {
    enum OnlineStatus: String, CaseIterable, Identifiable {
        case all
        case online
        case offline

        var id: Self { self }

        var description: LocalizedStringResource {
            switch self {
            case .all:
                "All"
            case .online:
                "Online"
            case .offline:
                "Offline"
            }
        }

        func matches(_ server: Server) -> Bool {
            switch self {
            case .all:
                true
            case .online:
                server.isOnline
            case .offline:
                if case .error = server.currentState { true } else { false }
            }
        }
    }

    var searchText: String
    var onlineStatus: OnlineStatus = .all
    var protocolType: Server.ProtocolType?

    var hasActiveFilters: Bool {
        onlineStatus != .all || protocolType != nil
    }

    func apply(to servers: [Server]) -> [Server] {
        servers.filter { server in
            let matchesSearch =
                searchText.isEmpty
                || server.name.localizedCaseInsensitiveContains(searchText)
                || server.addressDescription.localizedCaseInsensitiveContains(searchText)

            return matchesSearch && onlineStatus.matches(server)
                && (protocolType == nil || server.protocolType == protocolType)
        }
    }

    func unavailableContentTitle(hasServers: Bool) -> LocalizedStringResource {
        if !hasServers {
            return "No Servers Added"
        } else if searchText.isEmpty && protocolType == nil {
            switch onlineStatus {
            case .all:
                return "No Results"
            case .online:
                return "No Online Servers"
            case .offline:
                return "No Offline Servers"
            }
        } else {
            return "No Results"
        }
    }

    func unavailableContentDescription(hasServers: Bool) -> LocalizedStringResource {
        if !hasServers {
            return "Add your first Minecraft server to get started"
        } else if hasActiveFilters && !searchText.isEmpty {
            return "No servers matching \"\(searchText)\" with the selected filters"
        } else if hasActiveFilters {
            return "No servers match the selected filters"
        } else {
            return "No servers matching \"\(searchText)\""
        }
    }
}

enum ServerListOrdering {
    static func reorderedServers(
        all servers: [Server],
        visibleServers: [Server],
        source: IndexSet,
        destination: Int
    ) -> [Server] {
        var reorderedVisibleServers = visibleServers
        reorderedVisibleServers.move(fromOffsets: source, toOffset: destination)

        let visibleServerIDs = Set(visibleServers.map(\.id))
        var visibleServerIterator = reorderedVisibleServers.makeIterator()

        return servers.map { server in
            visibleServerIDs.contains(server.id)
                ? (visibleServerIterator.next() ?? server)
                : server
        }
    }
}
