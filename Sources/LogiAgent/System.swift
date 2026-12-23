import Foundation
import LogiCore
import LogiHID

public protocol Device: AnyObject {
    var onReport: (([UInt8]) -> Void)? { get set }
    var onRemoved: (() -> Void)? { get set }
    func exchange(_ request: Request, timeout: TimeInterval) throws -> Inbound
}

extension HIDPPDevice: Device {}

// Everything switching and the agent need from the Mac, so tests can replace it.
public struct System {
    public var settings: () throws -> SwitchSettings
    public var names: () throws -> [String]
    public var connect: (_ name: String, _ reply: TimeInterval) throws -> Link
    // The returned watcher reports arrivals and departures for as long as it is kept.
    public var watch: (_ name: String, _ onChange: @escaping (Bool) -> Void) throws -> AnyObject
    public var hasAccess: () -> Bool
    public var requestAccess: () -> Bool
    public var notify: (_ title: String, _ body: String) -> Void
    public var clock: Clock
    public var after: (TimeInterval, @escaping () -> Void) -> Void

    public static var live: System {
        System(
            settings: { try switchSettings() },
            names: { try deviceNames() },
            connect: { try LogiAgent.connect($0, reply: $1) },
            watch: { Presence(try resolveDevice($0), onChange: $1) },
            hasAccess: HIDPPDevice.hasAccess,
            requestAccess: HIDPPDevice.requestAccess,
            notify: LogiAgent.notify,
            clock: .wall,
            after: { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) })
    }
}
