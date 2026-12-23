import Foundation
import LogiAgent
import LogiCore
import LogiHID

func die(_ code: Exit, _ reason: String) -> Never {
    FileHandle.standardError.write(Data("logitech-switcher: \(reason)\n".utf8))
    exit(code.rawValue)
}

func agent() -> Never {
    setvbuf(stdout, nil, _IOLBF, 0)
    do {
        let agent = try Agent()
        try agent.start()
        withExtendedLifetime(agent) { CFRunLoopRun() }
    } catch {
        // launchd restarts the agent at once, so exiting here would repeat the
        // notification forever. Exit once the config has been edited.
        let (code, reason) = classify(error)
        notify("logitech-switcher stopped", reason)
        warn("\(reason), waiting for the config to change")
        let edited = configEdited()
        while configEdited() == edited { Thread.sleep(forTimeInterval: 5) }
        exit(code.rawValue)
    }
    exit(Exit.ok.rawValue)
}

func ping(_ name: String) -> Never {
    do {
        let device = try open(name)
        guard let (index, answer) = try findDeviceIndex({ try device.exchange($0, timeout: 1.0) }) else {
            die(.timeout, "\(name): \(DiscoveryError.noAnswer)")
        }
        let at = String(format: "0x%02X", index)
        switch answer {
        case let .reply(reply):
            let pong = Pong(reply)
            emitJSON([
                "device": name, "kind": "reply", "deviceIndex": at,
                "protocol": pong.map { "\($0.major).\($0.minor)" } ?? "unparsed",
                "echoOK": pong?.echo == 0xA5,
                "params": hexString(reply.params),
            ])
            exit(Exit.ok.rawValue)
        case let .error(error):
            emitJSON(["device": name, "kind": "error", "deviceIndex": at, "code": error.code, "reason": HIDPP.errorName(error.code)])
            exit(Exit.deviceError.rawValue)
        }
    } catch {
        let (code, reason) = classify(error)
        die(code, "\(name): \(reason)")
    }
}

func discover(_ args: [String]) -> Never {
    var args = args
    var recordPath: String?
    if let i = args.firstIndex(of: "--record") {
        guard i + 1 < args.count else { die(.usage, "--record needs a file path") }
        recordPath = args[i + 1]
        args.removeSubrange(i...(i + 1))
    }

    let names: [String]
    do {
        names = args.isEmpty ? try deviceNames() : args
    } catch {
        let (code, reason) = classify(error)
        die(code, reason)
    }

    var recorder: FileHandle?
    if let path = recordPath {
        FileManager.default.createFile(atPath: path, contents: nil)
        recorder = FileHandle(forWritingAtPath: path)
    }

    var results: [[String: Any]] = []
    var firstFailure: Exit?
    for name in names {
        do {
            let device = try open(name)
            device.onExchange = { tx, rx in
                let line: [String: Any] = ["device": name, "tx": hexString(tx), "rx": rx.map(hexString) ?? NSNull()]
                if let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) {
                    recorder?.write(data + Data("\n".utf8))
                }
            }
            let report = try discoverDevice { try device.exchange($0, timeout: 1.0) }
            results.append(report.json(name: name))
        } catch {
            let (code, reason) = classify(error)
            results.append(["device": name, "error": reason, "exit": Int(code.rawValue)])
            firstFailure = firstFailure ?? code
        }
    }
    emitJSON(["host": ProcessInfo.processInfo.hostName, "devices": results])
    exit((firstFailure ?? .ok).rawValue)
}

func name(_ args: [String]) -> Never {
    var results: [[String: Any]] = []
    var firstFailure: Exit?
    do {
        let settings = try switchSettings()
        let wanted = args.first ?? settings.hostName
        guard !wanted.isEmpty else { die(.usage, "no host name: pass one or set \"hostName\" in config") }
        for device in args.count > 1 ? Array(args.dropFirst()) : try deviceNames() {
            do {
                let link = try connect(device, reply: settings.reply)
                let before = link.report.slots.first { $0.slot == link.report.currentHost }?.name
                let written = try syncHostName(wanted, report: link.report) { try link.device.exchange($0, timeout: settings.reply) }
                results.append(["device": device, "slot": link.report.currentHost, "before": before as Any,
                                "after": written ?? before as Any, "changed": written != nil])
            } catch {
                let (code, reason) = classify(error)
                results.append(["device": device, "error": reason])
                firstFailure = firstFailure ?? code
            }
        }
    } catch {
        let (code, reason) = classify(error)
        die(code, reason)
    }
    emitJSON(["devices": results])
    exit((firstFailure ?? .ok).rawValue)
}

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "ping": ping(args.dropFirst().first ?? "mouse")
case "discover": discover(Array(args.dropFirst()))
case "to": exit(performSwitch(args.dropFirst().first, Array(args.dropFirst(2))).rawValue)
case "agent": agent()
case "keys": keys(Array(args.dropFirst()))
case "controls": controls(Array(args.dropFirst()))
case "name": name(Array(args.dropFirst()))
case "version": print(version)
default: die(.usage, "usage: logitech-switcher ping [device] | discover [--record file] [device...] | to [host] [device...] | agent | keys [--analytics] | controls [device...] | name [name] [device...] | version")
}
