import XCTest
@testable import LogiCore

final class HIDPPTests: XCTestCase {
    func testPingEncodesLongReport() {
        let bytes = Request.ping(deviceIndex: 0xFF, data: 0xA5).encode()
        XCTAssertEqual(bytes.count, 20)
        XCTAssertEqual(Array(bytes.prefix(7)), [0x11, 0xFF, 0x00, 0x15, 0x00, 0x00, 0xA5])
        XCTAssertTrue(bytes.dropFirst(7).allSatisfy { $0 == 0 })
    }

    func testRejectsBadLengthAndReportID() {
        XCTAssertEqual(Inbound.decode([0x11, 0xFF]), .failure(.length(2)))
        XCTAssertEqual(Inbound.decode([0x10] + Array(repeating: 0, count: 19)), .failure(.reportID(0x10)))
    }

    func testReplyAnswersOnlyTheSameDeviceAndSoftwareID() {
        let request = Request.ping(deviceIndex: 0xFF, data: 0xA5)
        func pong(deviceIndex: UInt8 = 0xFF, softwareID: UInt8 = 5) -> Inbound {
            .reply(Reply(deviceIndex: deviceIndex, featureIndex: 0, function: 1, softwareID: softwareID, params: [4, 5, 0xA5]))
        }
        XCTAssertTrue(pong().answers(request))
        XCTAssertFalse(pong(deviceIndex: 0x00).answers(request))
        XCTAssertFalse(pong(softwareID: 3).answers(request))
    }

    func testErrorAnswersOnlyTheRequestItNames() throws {
        let request = Request.ping(deviceIndex: 0xFF, data: 1)
        let mine = try Inbound.decode([0x11, 0xFF, 0xFF, 0x00, 0x15, 0x02] + Array(repeating: 0, count: 14)).get()
        let theirs = try Inbound.decode([0x11, 0xFF, 0xFF, 0x07, 0x15, 0x02] + Array(repeating: 0, count: 14)).get()
        XCTAssertEqual(mine, .error(ErrorReply(deviceIndex: 0xFF, featureIndex: 0, function: 1, softwareID: 5, code: 0x02)))
        XCTAssertTrue(mine.answers(request))
        XCTAssertFalse(theirs.answers(request))
    }

    func testNextSoftwareIDNeverUsesZero() {
        XCTAssertEqual(HIDPP.nextSoftwareID(5), 6)
        XCTAssertEqual(HIDPP.nextSoftwareID(14), 15)
        XCTAssertEqual(HIDPP.nextSoftwareID(15), 1)
    }

    func testHexOver16BitsIsRejected() {
        XCTAssertEqual(try parseHex("trigger", "0x00EA"), 0x00EA)
        for value in ["0x100D1", "-1"] {
            XCTAssertThrowsError(try parseHex("trigger", value)) { XCTAssertEqual(($0 as? ConfigError)?.exit, .badValue) }
        }
    }

    func testNormalizePrependsMissingReportID() {
        let stripped = Array(repeating: UInt8(0), count: 19)
        XCTAssertEqual(HIDPP.normalize(reportID: 0x11, bytes: stripped).first, 0x11)
        let whole = [0x11] + stripped
        XCTAssertEqual(HIDPP.normalize(reportID: 0x11, bytes: whole), whole)
    }

    func testOpenClassification() {
        XCTAssertEqual(classifyOpen(0xE00002E2).0, .tccDenied)
        XCTAssertEqual(classifyOpen(0xE00002C1).0, .notPrivileged)
        XCTAssertEqual(classifyOpen(0xE00002C0).0, .deviceAbsent)
        XCTAssertEqual(classifyOpen(0).0, .ok)
        XCTAssertEqual(classifyOpen(0xDEADBEEF).0, .openFailed)
    }

    func testEnvOverridesConfigAndRejectsBadHex() throws {
        let device = try resolveDevice("mouse", env: ["LOGITECH_CONFIG": "/nonexistent", "LOGITECH_PID": "0xB999"])
        XCTAssertEqual(device.pid, 0xB999)
        XCTAssertThrowsError(try resolveDevice("mouse", env: ["LOGITECH_CONFIG": "/nonexistent", "LOGITECH_PID": "zz"]))
    }
}
