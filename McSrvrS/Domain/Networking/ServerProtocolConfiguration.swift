import Network

nonisolated struct ServerProtocolConfiguration: Sendable {
    let defaultPort: UInt16
    let defaultIPv6Port: UInt16
    let srvService: String?

    init(defaultPort: UInt16, defaultIPv6Port: UInt16? = nil, srvService: String? = nil) {
        self.defaultPort = defaultPort
        self.defaultIPv6Port = defaultIPv6Port ?? defaultPort
        self.srvService = srvService
    }

    func defaultPort(for host: String) -> UInt16 {
        IPv6Address(host) == nil ? defaultPort : defaultIPv6Port
    }

    func srvQueryName(for address: ServerAddress) -> String? {
        guard address.shouldResolveSRV, let srvService else {
            return nil
        }
        return "\(srvService).\(address.host)"
    }
}
