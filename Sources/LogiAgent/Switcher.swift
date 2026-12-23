import Foundation
import LogiCore
import LogiHID

public func classify(_ error: Error) -> (Exit, String) {
    switch error {
    case let e as ConfigError: return (e.exit, e.description)
    case let e as TransportError: return (e.exit, e.description)
    case let e as DiscoveryError: return (e.exit, e.description)
    case let e as SwitchError: return (e.exit, e.description)
    case let e as HostNameError: return (.deviceError, e.description)
    case let e as ExchangeTimeout: return (.timeout, e.description)
    default: return (.openFailed, "\(error)")
    }
}

public func open(_ name: String) throws -> HIDPPDevice {
    try HIDPPDevice(try resolveDevice(name))
}

func describe(_ outcome: Outcome) -> [String: Any] {
    switch outcome {
    case let .moved(after): return ["result": "moved", "seconds": after]
    case .already: return ["result": "already"]
    case let .stayed(after): return ["result": "stayed", "seconds": after]
    case let .unsent(reason): return ["result": "unsent", "reason": reason]
    case let .refused(code): return ["result": "refused", "code": Int(code), "reason": HIDPP.errorName(code)]
    case let .slept(seconds): return ["result": "slept", "seconds": seconds]
    case let .late(after): return ["result": "late", "seconds": after]
    case .skipped: return ["result": "skipped"]
    }
}

// osascript, not UNUserNotificationCenter: that needs an app bundle and a CLI binary has none.
public func notify(_ title: String, _ body: String) {
    let script = Process()
    script.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    script.arguments = ["-e", "on run argv", "-e", "display notification (item 2 of argv) with title (item 1 of argv)", "-e", "end run", title, body]
    do {
        try script.run()
        script.waitUntilExit()
    } catch {
        logEvent("notify_failed", ["reason": "\(error)"])
    }
}

public func warn(_ reason: String) {
    FileHandle.standardError.write(Data("logitech-switcher: \(reason)\n".utf8))
}

func open(_ spec: ResolvedDevice) throws -> HIDPPDevice {
    try retrying([0.25, 0.5, 1, 2], sleep: Clock.wall.sleep, when: {
        if case TransportError.noMatch = $0 { return true }
        return false
    }) { try HIDPPDevice(spec) }
}

public struct Link {
    public let spec: ResolvedDevice
    public let device: HIDPPDevice
    public let report: DeviceReport
}

// The first write on a freshly opened BLE handle costs 160-930ms, so the agent
// connects on arrival and hands its links in; the CLI connects per run.
public func connect(_ name: String, reply: TimeInterval) throws -> Link {
    let spec = try resolveDevice(name)
    let device = try open(spec)
    let report = try discoverDevice { try device.exchange($0, timeout: reply) }
    return Link(spec: spec, device: device, report: report)
}

public func performSwitch(_ arg: String?, _ only: [String], links: [String: Link] = [:]) -> Exit {
    let started = Date()
    var notifyLevel = NotifyLevel.all
    func fail(_ code: Exit, _ reason: String) -> Exit {
        if notifyLevel != .off { notify("logitech-switcher failed", reason) }
        warn(reason)
        return code
    }

    let settings: SwitchSettings
    let names: [String]
    do {
        settings = try switchSettings()
        names = switchOrder(only.isEmpty ? try deviceNames() : only)
    } catch {
        let (code, reason) = classify(error)
        return fail(code, reason)
    }
    notifyLevel = settings.notify
    var target = Target(arg ?? settings.target, hosts: settings.hosts)

    var devices: [(name: String, spec: ResolvedDevice, device: HIDPPDevice, report: DeviceReport)] = []
    for name in names {
        do {
            let link = try links[name] ?? connect(name, reply: settings.reply)
            let report = link.report.complete ? link.report : try discoverDevice { try link.device.exchange($0, timeout: settings.reply) }
            devices.append((name, link.spec, link.device, report))
        } catch {
            let (code, reason) = classify(error)
            return fail(code, "\(name): \(reason), nothing moved")
        }
    }
    if target == .next {
        do {
            target = .slot(try nextSlot(devices.map(\.report)))
        } catch {
            let (code, reason) = classify(error)
            return fail(code, "\(reason), nothing moved")
        }
    }

    var pushes: [Push] = []
    for (name, spec, device, report) in devices {
        do {
            let leg = try plan(target, device: name, report: report)
            logEvent("plan", ["device": name, "from": leg.current, "to": leg.slot, "host": leg.hostName as Any])
            // The link drops before ChangeHost is answered; only an error reply (~15ms) matters.
            let send: Exchange = { try device.exchange($0, timeout: 0.1) }
            pushes.append(Push(device: name, leg: leg, exchange: send, isPresent: {
                let present = HIDPPDevice.isPresent(spec)
                logEvent("presence", ["device": name, "present": present])
                return present
            }))
        } catch {
            let (code, reason) = classify(error)
            return fail(code, "\(name): \(reason), nothing moved")
        }
    }

    let outcomes = run(pushes, started: started, backoff: Backoff(budget: settings.confirm, window: settings.window))
    emitJSON([
        "host": ProcessInfo.processInfo.hostName,
        "target": arg ?? settings.target ?? "next",
        "devices": zip(pushes, outcomes).map { push, outcome in
            describe(outcome).merging([
                "device": push.device, "from": push.leg.current, "to": push.leg.slot,
                "name": push.leg.hostName as Any,
            ]) { a, _ in a }
        },
    ])
    let (code, reason) = verdict(names, outcomes)
    if code != .ok { return fail(code, reason) }
    if settings.notify == .all { notify("logitech-switcher", switchedMessage(pushes, outcomes)) }
    return .ok
}
