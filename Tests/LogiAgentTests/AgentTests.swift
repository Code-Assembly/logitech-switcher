import LogiCore
import LogiHID
import XCTest
@testable import LogiAgent

final class AgentTests: XCTestCase {
    private func started(_ mac: FakeMac) throws -> Agent {
        let agent = try Agent(system: mac.system)
        agent.restart = { XCTFail("restart not expected") }
        try agent.start()
        return agent
    }

    func testArrivalLinksAndArmsKeyboardOnly() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        XCTAssertNil(agent.slot("mouse"))
        mac.arrive("mouse")
        mac.arrive("keyboard")
        XCTAssertEqual(agent.slot("mouse"), 1)
        XCTAssertEqual(agent.slot("keyboard"), 1)
        XCTAssertEqual(mac.devices["keyboard"]?.armed, true)
        XCTAssertEqual(mac.devices["mouse"]?.armed, false)
    }

    func testScrollLockSwitchesOverExistingLinks() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.arrive("mouse")
        mac.arrive("keyboard")
        mac.devices["keyboard"]?.onReport?(FakeDevice.press)
        XCTAssertEqual(mac.moves, ["mouse to 0", "keyboard to 0"])
        XCTAssertEqual(mac.connected, ["mouse", "keyboard"])
        withExtendedLifetime(agent) {}
    }

    func testPressWithinASecondOfASwitchIsDropped() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.devices["mouse"]?.stuck = true
        mac.arrive("mouse")
        mac.arrive("keyboard")
        agent.fire()
        agent.fire()
        XCTAssertEqual(mac.moves, ["mouse to 0"])
        mac.now += 1.5
        agent.fire()
        XCTAssertEqual(mac.moves, ["mouse to 0", "mouse to 0"])
    }

    func testPressDuringASwitchIsDropped() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.arrive("mouse")
        mac.arrive("keyboard")
        mac.devices["mouse"]?.onSetHost = { slot in
            mac.moves.append("mouse to \(slot)")
            if mac.moves.count == 1 { agent.fire() }
        }
        agent.fire()
        XCTAssertEqual(mac.moves, ["mouse to 0", "keyboard to 0"])
    }

    func testFailedLinkRetriesUntilItWorks() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.connectErrors["mouse"] = DiscoveryError.noAnswer
        mac.arrive("mouse")
        XCTAssertNil(agent.slot("mouse"))
        XCTAssertNotNil(agent.failure("mouse"))
        XCTAssertEqual(mac.retries.map(\.delay), [5])

        mac.connectErrors = [:]
        mac.retries.removeFirst().run()
        XCTAssertEqual(agent.slot("mouse"), 1)
        XCTAssertNil(agent.failure("mouse"))
        XCTAssertEqual(mac.retries.count, 0)
    }

    func testRetryStopsOnceDeviceLeaves() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.connectErrors["mouse"] = DiscoveryError.noAnswer
        mac.arrive("mouse")
        mac.leave("mouse")
        XCTAssertNil(agent.failure("mouse"))
        mac.retries.removeFirst().run()
        XCTAssertEqual(mac.connected, ["mouse"])
        XCTAssertEqual(mac.retries.count, 0)
    }

    func testReturningKeyboardIsArmedAgain() throws {
        let mac = try FakeMac()
        let agent = try started(mac)
        mac.arrive("keyboard")
        mac.devices["keyboard"]?.onRemoved?()
        XCTAssertNil(agent.slot("keyboard"))
        mac.devices["keyboard"]?.armed = false
        mac.arrive("keyboard")
        XCTAssertEqual(mac.devices["keyboard"]?.armed, true)
        XCTAssertEqual(agent.slot("keyboard"), 1)
    }

    func testDeniedOpenRestartsOnlyOnceAccessIsGranted() throws {
        let mac = try FakeMac()
        mac.access = false
        mac.connectErrors["mouse"] = TransportError.open(0xE00002E2)
        let agent = try Agent(system: mac.system)
        var restarts = 0
        agent.restart = { restarts += 1 }
        try agent.start()
        XCTAssertFalse(agent.granted)
        XCTAssertEqual(mac.notes.count, 1)
        mac.arrive("mouse")
        XCTAssertEqual(restarts, 0)
        mac.access = true
        mac.retries.removeFirst().run()
        XCTAssertEqual(restarts, 1)
    }

    func testBadConfigStopsTheAgent() throws {
        let mac = try FakeMac()
        mac.settingsError = ConfigError.badValue(field: "trigger", value: "zz")
        XCTAssertThrowsError(try Agent(system: mac.system)) { XCTAssertEqual(classify($0).0, .badValue) }
    }
}
