import XCTest
@testable import LogiCore

final class HostNameTests: XCTestCase {
    func testCutKeepsWholeCharacters() {
        // ’ is 3 bytes; a 24-byte cut through it must drop it entirely.
        XCTAssertEqual(String(decoding: hostNameBytes("Leela\u{2019}s MacBook Pro (2)", capacity: 24), as: UTF8.self),
                       "Leela\u{2019}s MacBook Pro (2")
        XCTAssertEqual(hostNameBytes("abcdefghijklmnopqrstuvw\u{2019}", capacity: 24).count, 23)
        XCTAssertEqual(hostNameBytes("Planet Express", capacity: 24).count, 14)
    }

    func testRenameChunksAndPadsOverOldTail() {
        let requests = renameRequests(deviceIndex: 0xFF, featureIndex: 0x0B, slot: 1,
                                      bytes: Array("Planet Express".utf8), oldLength: 24)
        XCTAssertEqual(requests.map(\.function), [4, 4])
        XCTAssertEqual(requests[0].params.prefix(2), [1, 0])
        XCTAssertEqual(requests[1].params.prefix(2), [1, 14])
        XCTAssertEqual(requests.flatMap { $0.params.dropFirst(2) }, Array("Planet Express".utf8) + Array(repeating: 0, count: 10))
        XCTAssertTrue(requests.allSatisfy { $0.params.count <= HIDPP.maxParams })
    }

    func testShorterNameReplacesOnlyThisMacsSlot() throws {
        let device = FakeDevice()
        device.hosts[1].name = "Leela's MacBook Pro 16"
        XCTAssertEqual(try syncHostName("Nimbus", report: discoverDevice(device.exchange), device.exchange), "Nimbus")
        XCTAssertEqual(device.hosts.map(\.name), ["Planet Express", "Nimbus", ""])
        XCTAssertEqual(device.writtenSlots, [1])
    }

    func testMatchingNameWritesNothing() throws {
        let device = FakeDevice()
        XCTAssertNil(try syncHostName("Nimbus", report: discoverDevice(device.exchange), device.exchange))
        XCTAssertEqual(device.writtenSlots, [])
    }
}
