import Testing

@testable import McSrvrS

struct ServerProtocolConfigurationTests {
    @Test func usesEditionSpecificSRVQueries() throws {
        let address = try #require(ServerAddress("play.example.net"))
        #expect(JavaServerPinger.configuration.srvQueryName(for: address) == "_minecraft._tcp.play.example.net")
        #expect(BedrockServerPinger.configuration.srvQueryName(for: address) == "_minecraft._udp.play.example.net")
    }

    @Test func skipsSRVForExplicitPortsAndIPAddresses() throws {
        for configuration in [JavaServerPinger.configuration, BedrockServerPinger.configuration] {
            for value in ["play.example.net:12345", "192.0.2.1", "[2001:db8::1]"] {
                let address = try #require(ServerAddress(value))
                #expect(configuration.srvQueryName(for: address) == nil)
            }
        }
    }

    @Test func resolvesDirectAddressesWithEditionSpecificPorts() async throws {
        for (configuration, ipv4Port, ipv6Port) in [
            (JavaServerPinger.configuration, UInt16(25565), UInt16(25565)),
            (BedrockServerPinger.configuration, UInt16(19132), UInt16(19133)),
        ] {
            let ipv4 = try #require(ServerAddress("192.0.2.1"))
            let ipv6 = try #require(ServerAddress("[2001:db8::1]"))
            let explicit = try #require(ServerAddress("play.example.net:12345"))
            let resolvedIPv4 = await MinecraftSRVResolver.resolve(ipv4, configuration: configuration)
            let resolvedIPv6 = await MinecraftSRVResolver.resolve(ipv6, configuration: configuration)
            let resolvedExplicit = await MinecraftSRVResolver.resolve(explicit, configuration: configuration)
            #expect(resolvedIPv4.host == "192.0.2.1")
            #expect(resolvedIPv4.port == ipv4Port)
            #expect(resolvedIPv6.host == "2001:db8::1")
            #expect(resolvedIPv6.port == ipv6Port)
            #expect(resolvedExplicit.host == "play.example.net")
            #expect(resolvedExplicit.port == 12345)
        }
    }

    @Test func supportsAdditionalServicesAndProtocolsWithoutSRV() async throws {
        let address = try #require(ServerAddress("play.example.net"))
        let custom = ServerProtocolConfiguration(defaultPort: 12345, srvService: "_custom._udp")
        #expect(custom.srvQueryName(for: address) == "_custom._udp.play.example.net")

        let direct = ServerProtocolConfiguration(defaultPort: 23456)
        #expect(direct.srvQueryName(for: address) == nil)
        let resolved = await MinecraftSRVResolver.resolve(address, configuration: direct)
        #expect(resolved.host == "play.example.net")
        #expect(resolved.port == 23456)
    }

    @Test func selectsPingerForSavedProtocol() {
        #expect(Server.ProtocolType.java.pinger is JavaServerPinger)
        #expect(Server.ProtocolType.bedrock.pinger is BedrockServerPinger)
    }
}
