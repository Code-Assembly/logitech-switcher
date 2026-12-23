import LogiCore
import LogiHID
import XCTest
@testable import LogiAgent

final class PerformSwitchTests: XCTestCase {
    func testNextMovesMouseThenKeyboard() throws {
        let mac = try FakeMac()
        XCTAssertEqual(performSwitch(nil, [], system: mac.system), .ok)
        XCTAssertEqual(mac.moves, ["mouse to 0", "keyboard to 0"])
        XCTAssertEqual(mac.notes, ["logitech-switcher: Mouse and keyboard moved to Nibbler Book Pro"])
    }

    func testLinksAreReusedInsteadOfReconnecting() throws {
        let mac = try FakeMac()
        let links = ["mouse": try mac.connect("mouse"), "keyboard": try mac.connect("keyboard")]
        mac.connected = []
        XCTAssertEqual(performSwitch(nil, [], links: links, system: mac.system), .ok)
        XCTAssertEqual(mac.connected, [])
    }

    func testMissingKeyboardMovesNothing() throws {
        let mac = try FakeMac()
        mac.connectErrors["keyboard"] = TransportError.noMatch("046D:B378")
        XCTAssertEqual(performSwitch(nil, [], system: mac.system), .noMatch)
        XCTAssertEqual(mac.moves, [])
        XCTAssertTrue(try XCTUnwrap(mac.notes.first).hasSuffix("nothing moved"))
    }

    func testStuckMouseKeepsKeyboardHere() throws {
        let mac = try FakeMac()
        mac.devices["mouse"]?.stuck = true
        XCTAssertEqual(performSwitch(nil, [], system: mac.system), .stayed)
        XCTAssertEqual(mac.moves, ["mouse to 0"])
    }

    func testStuckKeyboardIsStranded() throws {
        let mac = try FakeMac()
        mac.devices["keyboard"]?.stuck = true
        XCTAssertEqual(performSwitch(nil, [], system: mac.system), .stranded)
        XCTAssertEqual(mac.moves, ["mouse to 0", "keyboard to 0"])
    }

    func testDevicesOnDifferentSlotsMoveNothing() throws {
        let mac = try FakeMac()
        let mouse = try mac.connect("mouse")
        var report = mouse.report
        report.currentHost = 0
        let links = ["mouse": Link(device: mouse.device, report: report, isPresent: mouse.isPresent)]
        XCTAssertEqual(performSwitch(nil, [], links: links, system: mac.system), .unknownHost)
        XCTAssertEqual(mac.moves, [])
    }

    func testUnreadSlotIsReadAgainBeforeSwitching() throws {
        let mac = try FakeMac()
        let mouse = try mac.connect("mouse")
        var report = mouse.report
        report.slots[0].status = nil
        let links = ["mouse": Link(device: mouse.device, report: report, isPresent: mouse.isPresent)]
        XCTAssertEqual(performSwitch(nil, [], links: links, system: mac.system), .ok)
        XCTAssertEqual(mac.moves, ["mouse to 0", "keyboard to 0"])
    }

    func testTargetFromSettingsAndSingleDevice() throws {
        let mac = try FakeMac()
        mac.settings.target = "2"
        XCTAssertEqual(performSwitch(nil, ["mouse"], system: mac.system), .ok)
        XCTAssertEqual(mac.moves, ["mouse to 2"])
        XCTAssertEqual(performSwitch(nil, ["keyboard"], system: mac.system), .unpaired)
    }

    func testNotifyLevels() throws {
        let expected: [(NotifyLevel, success: Int, failure: Int)] = [(.all, 1, 1), (.failures, 0, 1), (.off, 0, 0)]
        for (level, success, failure) in expected {
            let mac = try FakeMac()
            mac.settings.notify = level
            _ = performSwitch(nil, [], system: mac.system)
            XCTAssertEqual(mac.notes.count, success, "\(level) on success")
            mac.notes = []
            mac.connectErrors["mouse"] = TransportError.noMatch("046D:B042")
            _ = performSwitch(nil, [], system: mac.system)
            XCTAssertEqual(mac.notes.count, failure, "\(level) on failure")
        }
    }

    func testBadConfigIsReported() throws {
        let mac = try FakeMac()
        mac.settingsError = ConfigError.badValue(field: "trigger", value: "zz")
        XCTAssertEqual(performSwitch(nil, [], system: mac.system), .badValue)
        XCTAssertEqual(mac.moves, [])
        XCTAssertEqual(mac.notes.count, 1)
    }
}
