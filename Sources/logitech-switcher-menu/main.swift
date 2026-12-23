import AppKit
import LogiAgent
import LogiCore
import ServiceManagement

private let logPath = NSString(string: "~/Library/Logs/logitech-switcher.log").expandingTildeInPath
private let restarted = "--restarted"

private func loaded(_ label: String) -> Bool {
    let launchctl = Process()
    launchctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    launchctl.arguments = ["print", "gui/\(getuid())/\(label)"]
    launchctl.standardOutput = FileHandle.nullDevice
    launchctl.standardError = FileHandle.nullDevice
    do { try launchctl.run() } catch { return false }
    launchctl.waitUntilExit()
    return launchctl.terminationStatus == 0
}

private func stop(_ title: String, _ detail: String) -> Never {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = detail
    alert.runModal()
    exit(Exit.usage.rawValue)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private var agent: Agent!

    func applicationDidFinishLaunching(_: Notification) {
        // local.logi-switch.agent is the same agent from before the rename.
        if loaded("local.logitech-switcher.agent") || loaded("local.logi-switch.agent") {
            stop("logitech-switcher already runs in the background",
                 "Two copies would switch twice per press. Run scripts/uninstall.sh, then open this app again.")
        }
        do {
            agent = try Agent()
        } catch {
            stop("logitech-switcher config is not valid", classify(error).1)
        }

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        // Dragging the icon off the menu bar quits, so the app never runs unseen.
        item.behavior = [.removalAllowed, .terminationOnRemoval]
        item.isVisible = true
        item.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "logitech-switcher")
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu

        agent.onChange = { [unowned self] in refreshIcon() }
        // After one restart a still-denied open means a stale grant; restarting again would loop.
        agent.restart = {
            if CommandLine.arguments.contains(restarted) { return }
            let reopen = Process()
            reopen.executableURL = URL(fileURLWithPath: "/bin/sh")
            reopen.arguments = ["-c", "sleep 1; exec /usr/bin/open \"$0\" --args \"$1\"", Bundle.main.bundlePath, restarted]
            do { try reopen.run() } catch { return }
            exit(Exit.ok.rawValue)
        }
        refreshIcon()
        do {
            try agent.start()
        } catch {
            stop("logitech-switcher config is not valid", classify(error).1)
        }
        refreshIcon()
    }

    private var linked: Bool { agent.devices.allSatisfy { agent.slot($0) != nil } }

    private func refreshIcon() {
        item.button?.appearsDisabled = !linked
        // Not a tooltip: one shown while the devices switch can stay on screen for good.
        item.button?.setAccessibilityLabel(linked ? "logitech-switcher: connected" : "logitech-switcher: running, devices not on this Mac")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for name in agent.devices {
            let state = agent.slot(name).map { "connected, Easy-Switch \($0 + 1)" }
                ?? agent.failure(name) ?? "not on this Mac"
            add(menu, "\(name.capitalized): \(state)", nil)
        }
        if !agent.granted { add(menu, "Allow Input Monitoring…", #selector(openInputMonitoring)) }
        menu.addItem(.separator())
        add(menu, "Switch to Next Mac", linked ? #selector(switchNow) : nil)
        menu.addItem(.separator())
        add(menu, "Open at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        add(menu, "Login Items Settings…", #selector(openLoginItems))
        add(menu, "Show Log", #selector(showLog))
        menu.addItem(.separator())
        add(menu, "Version \(LogiCore.version)", nil)
        add(menu, "Quit", #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, key: String = "") -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        entry.isEnabled = action != nil
        return entry
    }

    @objc private func switchNow() { agent.fire() }

    @objc private func toggleLogin() {
        let app = SMAppService.mainApp
        do {
            if app.status == .enabled { try app.unregister() } else { try app.register() }
            if app.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            logEvent("login_item_failed", ["reason": "\(error)"])
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func openLoginItems() { SMAppService.openSystemSettingsLoginItems() }

    @objc private func openInputMonitoring() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    @objc private func showLog() { NSWorkspace.shared.open(URL(fileURLWithPath: logPath)) }

    @objc private func quit() { NSApp.terminate(nil) }
}

freopen(logPath, "a", stderr)
freopen(logPath, "a", stdout)
setvbuf(stdout, nil, _IOLBF, 0)

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
