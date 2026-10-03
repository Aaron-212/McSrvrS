import Foundation

protocol ServerPinger: Actor {
    typealias PingResult = Result<ServerStatus.StatusData, ServerPingerError>

    nonisolated static var configuration: ServerProtocolConfiguration { get }

    func openConnectionAndPing(resolvedAddress: ResolvedServerAddress) async -> PingResult
}

extension ServerPinger {
    func ping(address: String) async -> PingResult {
        guard !Task.isCancelled else {
            return .failure(.cancelled)
        }
        guard let address = ServerAddress(address) else {
            return .failure(.dataError("Invalid server address."))
        }

        let resolvedAddress = await MinecraftSRVResolver.resolve(address, configuration: Self.configuration)
        guard !Task.isCancelled else {
            return .failure(.cancelled)
        }
        return await openConnectionAndPing(resolvedAddress: resolvedAddress)
    }
}

extension Server.ProtocolType {
    var pinger: any ServerPinger {
        switch self {
        case .java:
            JavaServerPinger.shared
        case .bedrock:
            BedrockServerPinger.shared
        }
    }
}
