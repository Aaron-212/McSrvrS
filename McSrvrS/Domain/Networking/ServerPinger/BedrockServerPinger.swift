import Foundation
import Network

actor BedrockServerPinger: ServerPinger {
    static let shared = BedrockServerPinger()

    nonisolated static let configuration = ServerProtocolConfiguration(
        defaultPort: 19132,
        defaultIPv6Port: 19133,
        srvService: "_minecraft._udp"
    )

    private init() {}

    func openConnectionAndPing(resolvedAddress: ResolvedServerAddress) async -> PingResult {
        let connection = NWConnection(
            host: .init(resolvedAddress.host),
            port: .init(integerLiteral: resolvedAddress.port),
            using: .udp
        )
        let state = PingConnectionState()
        let timeout = DispatchWorkItem {
            state.resume(returning: .failure(.timedOut))
            connection.cancel()
        }
        defer {
            timeout.cancel()
            connection.cancel()
        }

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                state.setContinuation(continuation)
                connection.stateUpdateHandler = { connectionStatus in
                    switch connectionStatus {
                    case .ready:
                        connection.stateUpdateHandler = nil
                        Task {
                            do {
                                let status = try await self.performPing(connection: connection)
                                state.resume(returning: .success(status))
                            } catch let error as ServerPingerError {
                                state.resume(returning: .failure(error))
                            } catch {
                                state.resume(returning: .failure(.dataError(error.localizedDescription)))
                            }
                        }
                    case .failed(let error):
                        state.resume(returning: .failure(.connectionFailed(error)))
                    case .cancelled:
                        state.resume(returning: .failure(.cancelled))
                    default:
                        break
                    }
                }

                guard !Task.isCancelled else {
                    state.resume(returning: .failure(.cancelled))
                    return
                }

                DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
                connection.start(queue: .global())
            }
        } onCancel: {
            state.resume(returning: .failure(.cancelled))
            connection.cancel()
        }
    }

    private func performPing(connection: NWConnection) async throws -> ServerStatus.StatusData {
        let timestamp = UInt64(Date().timeIntervalSince1970 * 1_000)
        let packet = BedrockProtocolCodec.unconnectedPing(
            timestamp: timestamp,
            clientGUID: UInt64.random(in: .min ... .max)
        )
        let startedAt = DispatchTime.now().uptimeNanoseconds
        try await sendPing(connection: connection, packet: packet)
        let pong = try await receivePong(connection: connection)
        let latency = (DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
        let response = try BedrockProtocolCodec.parsePong(pong, timestamp: timestamp)
        return response.toStatusData(latency: latency)
    }

    private func sendPing(connection: NWConnection, packet: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(
                content: packet,
                completion: .contentProcessed { error in
                    if let error {
                        continuation.resume(throwing: ServerPingerError.connectionFailed(error))
                    } else {
                        continuation.resume()
                    }
                })
        }
    }

    private func receivePong(connection: NWConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            connection.receiveMessage { data, _, _, error in
                if let error {
                    continuation.resume(throwing: ServerPingerError.connectionFailed(error))
                } else if let data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(throwing: ServerPingerError.dataError("Empty pong received."))
                }
            }
        }
    }
}

nonisolated enum BedrockProtocolCodec {
    static let magic = Data([
        0x00, 0xFF, 0xFF, 0x00, 0xFE, 0xFE, 0xFE, 0xFE,
        0xFD, 0xFD, 0xFD, 0xFD, 0x12, 0x34, 0x56, 0x78,
    ])

    static func unconnectedPing(timestamp: UInt64, clientGUID: UInt64) -> Data {
        var packet = Data([0x01])
        append(timestamp, to: &packet)
        packet.append(magic)
        append(clientGUID, to: &packet)
        return packet
    }

    static func parsePong(_ data: Data, timestamp: UInt64) throws -> BedrockServerStatusResponse {
        // ID + timestamp + server GUID + magic + UTF-8 byte length.
        let bytes = Array(data)
        guard bytes.count >= 35, bytes[0] == 0x1C else {
            throw ServerPingerError.dataError("Invalid unconnected pong header.")
        }
        let echoedTimestamp = bytes[1..<9].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard echoedTimestamp == timestamp else {
            throw ServerPingerError.dataError("Pong timestamp does not match the ping.")
        }
        guard Data(bytes[17..<33]) == magic else {
            throw ServerPingerError.dataError("Invalid RakNet magic in pong.")
        }
        let length = (Int(bytes[33]) << 8) | Int(bytes[34])
        guard bytes.count == 35 + length else {
            throw ServerPingerError.dataError("Pong status length does not match the datagram.")
        }
        guard let status = String(bytes: bytes[35...], encoding: .utf8) else {
            throw ServerPingerError.encodingError
        }
        return try BedrockServerStatusResponse.parse(status)
    }

    private static func append(_ value: UInt64, to data: inout Data) {
        var bigEndianValue = value.bigEndian
        withUnsafeBytes(of: &bigEndianValue) { data.append(contentsOf: $0) }
    }
}

nonisolated struct BedrockServerStatusResponse {
    let versionName: String
    let protocolVersion: Int
    let onlinePlayers: UInt32
    let maxPlayers: UInt32
    let motd: String

    static func parse(_ status: String) throws -> Self {
        let fields = status.split(separator: ";", omittingEmptySubsequences: false)
        guard
            fields.count >= 6,
            fields[0] == "MCPE",
            let protocolVersion = Int(fields[2]), protocolVersion >= 0,
            !fields[3].isEmpty,
            let onlinePlayers = UInt32(fields[4]),
            let maxPlayers = UInt32(fields[5])
        else {
            throw ServerPingerError.dataError("Invalid Bedrock server status fields.")
        }

        // Older servers may omit the fields after the player counts.
        var motd = String(fields[1])
        if fields.count > 7, !fields[7].isEmpty {
            if !motd.isEmpty { motd.append("\n") }
            motd.append(contentsOf: fields[7])
        }

        return Self(
            versionName: String(fields[3]),
            protocolVersion: protocolVersion,
            onlinePlayers: onlinePlayers,
            maxPlayers: maxPlayers,
            motd: motd
        )
    }

    func toStatusData(latency: UInt64) -> ServerStatus.StatusData {
        ServerStatus.StatusData(
            version: .init(name: versionName, protocol: protocolVersion),
            players: .init(max: maxPlayers, online: onlinePlayers, sample: nil),
            motd: motd,
            favicon: nil,
            latency: latency
        )
    }
}
