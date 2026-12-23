# Reference

## Settings

You do not need a config file. If you want to change a setting, make `~/.config/logitech-switcher/config.json`. All keys are optional.

```json
{
  "target": "0",
  "hosts": {"work": {"mouse": 0, "keyboard": 0}},
  "trigger": "0x00EA",
  "hostName": "Studio",
  "notify": "failures",
  "timeouts": {"reply": 1.0, "confirm": 8.0, "window": 20.0}
}
```

| Key | Function |
|---|---|
| `target` | Always moves to this Mac. The value is a slot number, a name from `hosts`, or the name of a Mac |
| `hosts` | Gives a name to a set of slots, one slot for each device |
| `trigger` | The keyboard control that starts a switch. The `controls` command shows the values |
| `hostName` | The name that the tool writes to the devices for this Mac. `""` stops this function |
| `notify` | `all`, `failures` or `off` |
| `timeouts` | Times in seconds: the wait for a reply, the wait for a device to leave, and the time limit to send a switch |
| `devices` | Replaces the IDs of a device. See [Other Logitech devices](architecture.md#other-logitech-devices) |

> **CAUTION:** Slot numbers start at 0. Easy-Switch 1 is slot 0, and Easy-Switch 3 is slot 2.

If you change `trigger`, `hostName` or `devices`, start the tool again. For the menu bar app, quit it and open it. For the background agent, run this command:

```bash
launchctl kickstart -k gui/$(id -u)/local.logitech-switcher.agent
```

## The name of this Mac

A device keeps the name that a Mac had when you paired it. The tool writes the current computer name to the slot of this Mac on each device. It does not change the other slots.

## Commands

The `logitech-switcher` program is in `logitech-switcher.zip`. The menu bar app does not include it.

| Command | Function |
|---|---|
| `to [host] [device...]` | Switches now |
| `discover [device...]` | Shows the slots and the names as JSON |
| `name [name] [device...]` | Writes the name of this Mac to the devices |
| `controls [device...]` | Shows the programmable controls |
| `keys [--analytics]` | Shows key events and connection events |
| `ping [device]` | Tests the connection to a device |
| `version` | Shows the version |

If you run a command in Terminal, Terminal needs the Input Monitoring permission.

## Log

The two versions write to `~/Library/Logs/logitech-switcher.log`. When the log is larger than 5 MB, the tool moves the old text to `logitech-switcher.log.1`.

## Exit codes

Each failure has an exit code and a reason of one line.

| Code | Meaning |
|---|---|
| 0 | No failure |
| 2 | The command is not correct |
| 10 | The program does not have the Input Monitoring permission |
| 11 | The device needs root access. We did not see this with these devices |
| 12, 13 | The device is not connected to this Mac |
| 14 | The device did not open for a different reason |
| 15 | The tool cannot read the config |
| 16 | The config does not contain the device |
| 17 | A value is not a 16-bit hex number |
| 40 | The tool did not send data to the device |
| 41 | The device did not reply |
| 42 | The device refused a request |
| 50 | The target Mac is not known, or no next slot is available |
| 51 | The target slot is not paired |
| 52 | The mouse did not leave. The keyboard also stays |
| 53 | The Mac went to sleep during the switch, or the time limit ended |
| 54 | The mouse moved, but the keyboard did not. Use the Easy-Switch keys to put them together |
