import Foundation
import LogiCore
import LogiHID

public final class Agent {
    public let devices: [String]
    public private(set) var granted = false
    public var onChange: () -> Void = {}
    // A grant given while this process runs does not reach its device opens, so a
    // new process is needed. Under launchd, exiting is enough (KeepAlive).
    public var restart: () -> Void = { exit(Exit.tccDenied.rawValue) }

    private let settings: SwitchSettings
    private let system: System
    private var watchers: [AnyObject] = []
    private var links: [String: Link] = [:]
    private var present: Set<String> = []
    private var failures: [String: String] = [:]
    private var busy = false
    private var quietUntil = Date.distantPast

    public init(system: System = .live) throws {
        self.system = system
        settings = try system.settings()
        devices = switchOrder(try system.names())
    }

    public func start() throws {
        rotateLog()
        granted = system.requestAccess()
        watchers = try devices.map { name in
            try system.watch(name) { [unowned self] arrived in
                logEvent(arrived ? "arrived" : "left", ["device": name])
                if arrived {
                    present.insert(name)
                    link(name)
                } else {
                    present.remove(name)
                    links[name] = nil
                    failures[name] = nil
                }
                onChange()
            }
        }
        logEvent("agent_ready", [
            "trigger": controlLabel(settings.trigger), "binary": CommandLine.arguments[0],
            "version": version, "inputMonitoring": granted ? "granted" : "missing",
        ])
        if !granted {
            system.notify("logitech-switcher", "Allow Input Monitoring for logitech-switcher in System Settings, then press Scroll Lock")
        }
    }

    public func slot(_ name: String) -> Int? { links[name]?.report.currentHost }

    public func failure(_ name: String) -> String? { failures[name] }

    // Linked handles also receive input during a switch's own exchanges, so a
    // press arriving then, or within a second after, is dropped.
    public func fire() {
        if busy || system.clock.now() < quietUntil {
            logEvent("trigger_ignored")
            return
        }
        busy = true
        logEvent("trigger", ["linked": links.keys.sorted()])
        let result = performSwitch(nil, [], links: links, system: system)
        logEvent("switch_done", ["exit": Int(result.rawValue)])
        quietUntil = system.clock.now().addingTimeInterval(1)
        busy = false
    }

    // Devices reconnect on every return to this Mac, and the keyboard forgets the
    // analytics setting with the old link, so linking and arming repeat on arrival.
    private func link(_ name: String) {
        guard present.contains(name), links[name] == nil else { return }
        do {
            let link = try system.connect(name, 2.0)
            if name == "keyboard" {
                let cid = settings.trigger
                let index = try armTrigger(cid) { try link.device.exchange($0, timeout: 2.0) }
                link.device.onReport = { [unowned self] bytes in
                    if isPress(bytes, featureIndex: index, cid: cid) { fire() }
                }
                logEvent("trigger_armed", ["control": controlLabel(cid)])
            }
            if !settings.hostName.isEmpty {
                do {
                    if let written = try syncHostName(settings.hostName, report: link.report, { try link.device.exchange($0, timeout: 2.0) }) {
                        logEvent("host_name_set", ["device": name, "name": written])
                    }
                } catch {
                    logEvent("host_name_failed", ["device": name, "reason": classify(error).1])
                }
            }
            link.device.onRemoved = { [unowned self] in
                links[name] = nil
                logEvent("link_lost", ["device": name])
                onChange()
            }
            links[name] = link
            failures[name] = nil
            granted = true
            logEvent("linked", ["device": name, "current": link.report.currentHost])
        } catch {
            if case TransportError.open(0xE00002E2) = error, system.hasAccess() {
                logEvent("restart_for_grant")
                restart()
            }
            let reason = classify(error).1
            if failures[name] != reason {
                logEvent("link_failed", ["device": name, "reason": reason, "retryEvery": 5])
                failures[name] = reason
            }
            rotateLog()
            system.after(5) { [weak self] in self?.link(name) }
        }
        onChange()
    }
}
