# logitech-switcher

Moves a Logitech MX Keys S keyboard and MX Master 4 mouse between up to three
Macs with one key press, over Bluetooth, without Logi Options+.

Press Scroll Lock on the keyboard. The Mac the devices are on sends both of them
to the next paired Mac, cycling through Easy-Switch slots 1, 2, 3, 1, ... and
skipping empty ones. The keyboard's Easy-Switch keys and the mouse's button keep
working as usual.

The mouse goes first, and the keyboard only follows once the mouse is confirmed
gone. If the mouse can't move, both stay where they are. If the mouse moves and
the keyboard then can't, use the Easy-Switch keys to bring them back together.
Either way you get a notification.

## Two versions

Both do the same switching from the same code. Install one per Mac, not both.

| | Background agent | Menu bar app |
|---|---|---|
| Shows it is running | no | keyboard icon, dimmed when the devices are on another Mac |
| Starts at login | always | optional: **Open at Login** in its menu, or System Settings > General > Login Items |
| Stop it | `scripts/uninstall.sh` | **Quit** in its menu, or Cmd-drag the icon off the menu bar |
| Download | `logitech-switcher.zip` | `logitech-switcher-menu.zip` |
| Build | `scripts/build.sh` | `scripts/build.sh logitech-switcher-menu` |

The menu also shows each device's connection and the version, and has a
**Switch to Next Mac** item.

Get either zip from the
[latest release](https://github.com/Code-Assembly/logitech-switcher/releases/latest),
then follow [Install](#install). You only need [Build](#build) to make your own.

## Requirements

- macOS 13 or later, Apple silicon or Intel
- Swift 5.9+ (Xcode or the command line tools), only on a Mac that builds
- Logi Options+ not running: it can change the same keyboard settings
- An MX Keys S and an MX Master 4 paired over Bluetooth to every Mac. Bolt and
  Unifying receivers are not supported.
- Each Mac on the same Easy-Switch number on both devices: if a Mac is
  keyboard channel 2, it must be mouse channel 2 too.

## Build

Builds are signed with a self-signed certificate, so the Input Monitoring grant
survives rebuilds. Create the certificate once:

```bash
scripts/make-signing-cert.sh
```

Then build, sign and package:

```bash
scripts/build.sh
```

This writes `dist/logitech-switcher.zip`, which holds the binary, `install.sh`
and `uninstall.sh`. For the menu bar app, run
`scripts/build.sh logitech-switcher-menu`, which writes
`dist/Logitech Switcher.app` and `dist/logitech-switcher-menu.zip`. Both run on
Apple silicon and Intel, and the zips install on a Mac with no toolchain.

## Install

### Background agent

On each Mac, with the keyboard and mouse connected to it:

```bash
scripts/install.sh                  # from a checkout, after scripts/build.sh
bash logitech-switcher/install.sh   # from the unzipped download
```

This copies the binary to `~/.local/bin/logitech-switcher` and starts a
LaunchAgent (`local.logitech-switcher.agent`) at login. Allow Input Monitoring
for `logitech-switcher` when macOS asks. Running it again upgrades in place and
keeps the grant.

### Menu bar app

You only need `logitech-switcher-menu.zip`. It has no install script.

1. If this Mac has the background agent, or the older `logi-switch`,
   [remove it](#remove-the-background-agent-by-hand) first. The app won't start
   beside it.
2. Unzip, and move `Logitech Switcher.app` to `/Applications`.
3. Open it. The build is not notarized, so macOS warns about a downloaded copy:
   click **Done**, then **Open Anyway** in System Settings > Privacy & Security.
4. Allow Input Monitoring when macOS asks. The app reopens itself once it is
   granted.
5. Turn on **Open at Login** in its menu if you want it.

If macOS says the app is damaged, or there is no **Open Anyway** button, clear the
download mark and open it again:

```bash
xattr -dr com.apple.quarantine "/Applications/Logitech Switcher.app"
```

To update, quit the app and replace it in `/Applications`.

### Host names

Either version also writes this Mac's computer name (System Settings > General >
About > Name) into its slot on each device, since devices keep the name from
the time they were paired.

## Configuration

None is needed. With no target, a press moves to the next slot paired on both
devices. To override anything, create `~/.config/logitech-switcher/config.json`:

```json
{
  "target": "1",
  "hosts": {"work": {"mouse": 0, "keyboard": 0}},
  "trigger": "0x00EA",
  "hostName": "Studio",
  "notify": "failures",
  "timeouts": {"reply": 1.0, "confirm": 8.0, "window": 20.0}
}
```

| Key | Meaning |
|-----|---------|
| `target` | Fixed host instead of cycling: a slot number (0-2, so Easy-Switch 1 is slot 0), a `hosts` alias or a host name |
| `hosts` | Named per-device slot maps |
| `trigger` | Keyboard control that triggers a switch, from `logitech-switcher controls` |
| `hostName` | Name written into this Mac's slot; `""` turns this off |
| `notify` | `all`, `failures` or `off` |
| `timeouts` | Reply wait, confirm budget per device, total send window (seconds) |

Changes to `trigger`, `hostName` and `devices` need a restart: quit and reopen the
menu bar app, or for the agent run

```bash
launchctl kickstart -k gui/$(id -u)/local.logitech-switcher.agent
```

## Commands

```
logitech-switcher to [host] [device...]     switch now
logitech-switcher discover [device...]      list host slots and names as JSON
logitech-switcher name [name] [device...]   write this Mac's name to the devices
logitech-switcher controls [device...]      list programmable controls
logitech-switcher keys [--analytics]        watch key, HID++ and connection events
logitech-switcher ping [device]             check the HID++ link
logitech-switcher version                   print the version
```

Run from a terminal, the terminal app needs Input Monitoring too.

## Logs and exit codes

Both versions log to `~/Library/Logs/logitech-switcher.log`. Past 5 MB the log
moves to `logitech-switcher.log.1`. Every
failure has its own exit code and a one-line reason on stderr.

| Code | Meaning |
|------|---------|
| 2 | Usage |
| 10 | Input Monitoring not granted to the responsible process |
| 11 | Open needs root (not seen with these devices) |
| 12, 13 | Device absent or not connected to this Mac |
| 14 | Open failed for another reason |
| 15-17 | Config unreadable, unknown device, bad 16-bit hex value |
| 40 | Write to the device failed |
| 41 | Device did not answer |
| 42 | Device refused a request (HID++ error) |
| 50 | Host unknown or ambiguous, or no next slot |
| 51 | Target slot not paired |
| 52 | The mouse never left; nothing moved |
| 53 | The Mac slept mid-switch or the send window passed |
| 54 | Stranded: the mouse moved, the keyboard did not |

## Uninstall

For the menu bar app, turn off **Open at Login**, quit it and delete it. For the
background agent, use the script:

```bash
scripts/uninstall.sh          # agent and binary
scripts/uninstall.sh --all    # also config and log
```

### Remove the background agent by hand

Without the script, this removes the agent under its current name and its old one,
`logi-switch`. "No such process" means that one was not running.

```bash
launchctl bootout gui/$(id -u)/local.logitech-switcher.agent
launchctl bootout gui/$(id -u)/local.logi-switch.agent
rm -f ~/.local/bin/logitech-switcher ~/.local/bin/logi-switch
rm -f ~/Library/LaunchAgents/local.logitech-switcher.agent.plist ~/Library/LaunchAgents/local.logi-switch.agent.plist
```

Then remove its entry in System Settings > Privacy & Security > Input Monitoring.

## Scripts

| Script | What it does | Needed for |
|--------|--------------|------------|
| `make-signing-cert.sh` | Creates the self-signed certificate in your login keychain. Run once per Mac that builds | Building |
| `build.sh` | Builds, signs and zips the background agent into `dist/` | Building |
| `build.sh logitech-switcher-menu` | The same for the menu bar app | Building |
| `install.sh` | Copies the agent to `~/.local/bin`, starts it now and at every login, and removes an old `logi-switch` | Background agent |
| `uninstall.sh` | Stops and removes the agent, including an old `logi-switch`. Keeps config and log unless you pass `--all` | Background agent |

`install.sh` and `uninstall.sh` are also in `logitech-switcher.zip`. The menu bar
app uses neither.

## Adapting it

Only macOS with the two devices above is supported. If you want to change that in
a fork:

- **Other Logitech devices over Bluetooth:** set `devices` in the config, keeping
  the names `mouse` and `keyboard`. Find the product ID in System Information >
  Bluetooth, then check the device with `discover` and pick a `trigger` with
  `controls`. It must support HID++ 2.0 ChangeHost (`0x1814`), and the trigger
  control must list `analyticsKeyEvents`.

  ```json
  {"devices": {"mouse": {"vid": "0x046D", "pid": "0xB042", "usagePage": "0xFF43", "usage": "0x0202"}}}
  ```

- **Bolt or Unifying receivers:** these use short `0x10` reports and per-device
  indexes, so the framing in `HIDPP.swift` and the device matching need work.
- **Linux or Windows:** the protocol and switch logic in `Sources/LogiCore` uses
  only Foundation and is the part to reuse, though it has never been compiled
  elsewhere. Replace `Sources/LogiHID` (IOKit) with hidraw or hidapi, and
  `Sources/LogiAgent` where it uses `osascript` and the macOS run loop.

[AGENTS.md](AGENTS.md) has the code layout and the protocol facts found so far.

## Disclaimer

This is an independent project. It is not affiliated with, endorsed by or
supported by Logitech. Logitech, MX Keys and MX Master are trademarks of
Logitech.

It talks to the devices over HID++ 2.0, which Logitech does not publicly
document for this use. The behaviour here was worked out on one MX Keys S and
one MX Master 4, and other firmware may differ. It writes to the devices: it
switches their host, turns on key reporting for the trigger key, and renames
this Mac's pairing slot. It never deletes or re-pairs hosts, and the Easy-Switch
keys always keep working as a fallback, but you use it at your own risk.

## License

MIT, see [LICENSE](LICENSE).
