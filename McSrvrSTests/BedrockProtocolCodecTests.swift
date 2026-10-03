import Foundation
import Testing

@testable import McSrvrS

struct BedrockProtocolCodecTests {
    @Test func encodesUnconnectedPing() {
        let packet = BedrockProtocolCodec.unconnectedPing(
            timestamp: 0x0102_0304_0506_0708,
            clientGUID: 0x1112_1314_1516_1718
        )
        #expect(
            packet
                == Data([
                    0x01, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
                    0x00, 0xFF, 0xFF, 0x00, 0xFE, 0xFE, 0xFE, 0xFE,
                    0xFD, 0xFD, 0xFD, 0xFD, 0x12, 0x34, 0x56, 0x78,
                    0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18,
                ]))
    }

    @Test func parsesBedrockPong() throws {
        let packet = pong(
            "MCPE;Dedicated Server;527;1.19.1;0;10;13253860892328930865;Bedrock level;Survival;1;19132;19133;")
        let response = try BedrockProtocolCodec.parsePong(packet, timestamp: 42)
        let status = response.toStatusData(latency: 12)
        #expect(status.version.name == "1.19.1")
        #expect(status.version.protocol == 527)
        #expect(status.players?.online == 0)
        #expect(status.players?.max == 10)
        #expect(status.players?.sample == nil)
        #expect(status.motd == "Dedicated Server\nBedrock level")
        #expect(status.favicon == nil)
        #expect(status.latency == 12)
    }

    @Test func preservesEmptyFieldsAndUnicode() throws {
        let response = try BedrockProtocolCodec.parsePong(
            pong("MCPE;;827;1.21.xx;3;20;123;世界;Survival;1;19132;19133;"),
            timestamp: 42
        )
        #expect(response.motd == "世界")
        #expect(response.onlinePlayers == 3)
    }

    @Test func acceptsStatusWithoutOptionalFields() throws {
        let response = try BedrockServerStatusResponse.parse("MCPE;Server;527;1.19.1;0;10;")
        #expect(response.motd == "Server")
    }

    @Test func rejectsInvalidStatusFields() {
        for status in [
            "MCPE;Server", "JAVA;Server;527;1.19.1;0;10;",
            "MCPE;Server;-1;1.19.1;0;10;", "MCPE;Server;527;;0;10;",
            "MCPE;Server;527;1.19.1;-1;10;", "MCPE;Server;527;1.19.1;0;4294967296;",
        ] {
            #expect(throws: ServerPingerError.self) {
                try BedrockServerStatusResponse.parse(status)
            }
        }
    }

    @Test func rejectsMalformedPongs() {
        let valid = pong("MCPE;Server;527;1.19.1;0;10;")
        var wrongID = valid
        wrongID[0] = 0x01
        var wrongTimestamp = valid
        wrongTimestamp[8] = 43
        var wrongMagic = valid
        wrongMagic[17] = 0x01
        var wrongLength = valid
        wrongLength[34] = 0
        var invalidUTF8 = valid
        invalidUTF8[35] = 0xFF

        for packet in [
            Data(), Data(valid.prefix(34)), Data(valid.dropLast()), valid + Data([0]),
            wrongID, wrongTimestamp, wrongMagic, wrongLength, invalidUTF8,
        ] {
            #expect(throws: ServerPingerError.self) {
                try BedrockProtocolCodec.parsePong(packet, timestamp: 42)
            }
        }
    }

    private func pong(_ status: String) -> Data {
        let payload = Data(status.utf8)
        var packet = Data([
            0x1C, 0, 0, 0, 0, 0, 0, 0, 42,
            0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
        ])
        packet.append(BedrockProtocolCodec.magic)
        packet.append(contentsOf: [UInt8(payload.count >> 8), UInt8(payload.count & 0xFF)])
        packet.append(payload)
        return packet
    }
}
