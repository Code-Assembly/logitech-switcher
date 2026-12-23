import Foundation
@testable import LogiAgent
@testable import LogiCore

// Answers from traffic recorded on the real keyboard and mouse. Both sit on slot 1;
// slot 0 is paired on both; slot 2 is paired on the mouse only.
final class FakeDevice: Device {
    static let controlsIndex: UInt8 = 9
    static let press: [UInt8] = [0x11, 0xFF, controlsIndex, 0x20, 0x00, 0xEA, 0x01] + Array(repeating: 0, count: 13)

    let name: String
    var onReport: (([UInt8]) -> Void)?
    var onRemoved: (() -> Void)?
    var present = true
    var stuck = false
    var armed = false
    var onSetHost: (UInt8) -> Void = { _ in }
    private let table: [String: String]

    init(_ name: String) throws {
        self.name = name
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../LogiCoreTests/Fixtures/mx-keys-s-master-4.jsonl")
        var table: [String: String] = [:]
        for line in try String(contentsOf: url, encoding: .utf8).split(separator: "\n") {
            let entry = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            if entry?["device"] as? String == name, let tx = entry?["tx"] as? String { table[tx] = entry?["rx"] as? String }
        }
        self.table = table
    }

    func exchange(_ request: Request, timeout: TimeInterval) throws -> Inbound {
        if let rx = table[hexString(request.encode())] { return try Inbound.decode(bytes(rx)).get() }
        let isControlsLookup = request == .getFeature(deviceIndex: 0xFF, id: FeatureID.reprogControls)
        if isControlsLookup { return reply(to: request, [Self.controlsIndex, 0, 5]) }
        if request.featureIndex == Self.controlsIndex, request.function == 3 {
            armed = true
            return reply(to: request, request.params)
        }
        onSetHost(request.params[0])
        if !stuck { present = false }
        throw ExchangeTimeout(seconds: timeout)
    }

    private func reply(to request: Request, _ params: [UInt8]) -> Inbound {
        let raw = [HIDPP.reportID, request.deviceIndex, request.featureIndex, request.header] + params
        guard case let .success(inbound) = Inbound.decode(raw + Array(repeating: 0, count: HIDPP.reportLength - raw.count)) else {
            fatalError("reply does not decode")
        }
        return inbound
    }

    private func bytes(_ hex: String) -> [UInt8] {
        stride(from: 0, to: hex.count, by: 2).compactMap { UInt8(hex.dropFirst($0).prefix(2), radix: 16) }
    }
}

final class FakeMac {
    var devices: [String: FakeDevice]
    var settings = SwitchSettings(hosts: [:], target: nil, reply: 1, confirm: 8, window: 20, notify: .all, trigger: defaultTrigger, hostName: "")
    var settingsError: Error?
    var connectErrors: [String: Error] = [:]
    var access = true
    var now = Date(timeIntervalSince1970: 1_700_000_000)
    var moves: [String] = []
    var connected: [String] = []
    var notes: [String] = []
    var retries: [(delay: TimeInterval, run: () -> Void)] = []
    private var watchers: [String: (Bool) -> Void] = [:]

    init() throws {
        devices = ["mouse": try FakeDevice("mouse"), "keyboard": try FakeDevice("keyboard")]
        for (name, device) in devices { device.onSetHost = { [unowned self] in moves.append("\(name) to \($0)") } }
    }

    func connect(_ name: String) throws -> Link {
        connected.append(name)
        if let error = connectErrors[name] { throw error }
        let device = devices[name]!
        return Link(device: device, report: try discoverDevice { try device.exchange($0, timeout: 1) }, isPresent: { device.present })
    }

    func arrive(_ name: String) { watchers[name]?(true) }

    func leave(_ name: String) { watchers[name]?(false) }

    var system: System {
        System(
            settings: { [unowned self] in
                if let settingsError { throw settingsError }
                return settings
            },
            names: { [unowned self] in devices.keys.sorted() },
            connect: { [unowned self] name, _ in try connect(name) },
            watch: { [unowned self] name, onChange in
                watchers[name] = onChange
                return self
            },
            hasAccess: { [unowned self] in access },
            requestAccess: { [unowned self] in access },
            notify: { [unowned self] title, body in notes.append("\(title): \(body)") },
            clock: Clock(now: { [unowned self] in now }, sleep: { [unowned self] in now += $0 }),
            after: { [unowned self] delay, run in retries.append((delay, run)) })
    }
}
