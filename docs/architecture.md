# Architecture

The tool speaks to the keyboard and the mouse with HID++ 2.0, the protocol of Logitech. It does not need Logitech software.

## What occurs when you press Scroll Lock

```mermaid
sequenceDiagram
    participant K as Keyboard
    participant A as Agent
    participant M as Mouse
    K->>A: Scroll Lock event
    A->>A: Find the next slot that is paired on the two devices
    A->>M: ChangeHost
    M--xA: The mouse leaves
    A->>K: ChangeHost
    K--xA: The keyboard leaves
```

1. The keyboard sends an event for Scroll Lock.
2. The agent finds the next slot that is paired on the two devices.
3. The agent tells the mouse to change to that slot.
4. The agent waits until the mouse leaves this Mac.
5. The agent tells the keyboard to change to the same slot.

If the mouse does not leave, the agent does not move the keyboard. If the keyboard then does not leave, the devices are on different Macs. The agent shows a notification for each failure.

The slots go in this sequence: 0, 1, 2, 0. The agent does not use a slot if it cannot confirm that the slot is paired.

## Parts

```mermaid
flowchart TD
    CLI[logitech-switcher<br>commands and background agent] --> Agent
    Menu[logitech-switcher-menu<br>menu bar app] --> Agent
    Agent[LogiAgent<br>connection and switch] --> HID[LogiHID<br>macOS device access]
    Agent --> Core[LogiCore<br>protocol and rules]
    HID --> Core
```

| Part | File | Function |
|---|---|---|
| `LogiCore` | `HIDPP.swift` | Makes requests, reads replies, and matches a reply to its request |
| | `Discovery.swift` | Reads the features, the slots and the names of a device |
| | `Switch.swift` | Selects the target and controls the sequence of the switch |
| | `Controls.swift` | Reads the controls and sets the Scroll Lock event to on |
| | `HostName.swift` | Writes the name of this Mac |
| | `Config.swift` | Reads the config and the `LOGITECH_*` environment variables |
| | `Exit.swift` | Contains the exit codes |
| | `Version.swift` | Contains the version for the two builds |
| `LogiHID` | `HIDPPDevice.swift` | Opens the devices. Only this part uses IOKit |
| `LogiAgent` | `Agent.swift` | Connects to each device when it arrives, and starts a switch |
| | `Switcher.swift` | Does one full switch and shows the notification |
| | `System.swift` | Contains the functions that a test can replace |
| `logitech-switcher` | `main.swift` | Contains the commands |
| | `Experiment.swift` | Contains the `keys` and `controls` commands |
| `logitech-switcher-menu` | `main.swift` | Contains the menu bar app |
| `spike` | `main.swift` | Tests only the permission to open a device |

The two versions use the same `Agent`. Do not run them together, because each version reacts to the same key. The app does not start if the background agent is loaded. `install.sh` stops if the app runs.

## Facts about the devices

We measured these facts on one MX Keys S (`046D:B378`) and one MX Master 4 (`046D:B042`).

- **Connection:** The devices use Bluetooth LE. The HID++ usage page is `0xFF43` and the usage is `0x0202`. A report has the ID `0x11` and a length of 20 bytes.
- **Device index:** The index is `0xFF`. The tool tries some values to find it.
- **Feature index:** The index of a feature is different on each device and can change with the firmware. The tool always asks the device for it.
- **ChangeHost (`0x1814`):** The device usually leaves before it replies. The tool confirms the switch when macOS no longer shows the device. An error reply arrives in about 8 ms.
- **Host names (`0x1815`):** A name has a maximum of 24 bytes. The device cuts a longer name.
- **Scroll Lock (control `0x00EA`):** On a Mac, the key does not send a usual key event. It sends a HID++ event if the tool sets analytics to on (`0x1B04`, function 3). The keyboard loses this setting when it disconnects. The agent sets it again at each connection.
- **Easy-Switch keys (`0x00D1` to `0x00D3`):** Software cannot block these keys or see them.
- **First write:** The first write after the tool opens a device takes 160 ms to 930 ms. Later writes take 15 ms to 30 ms. For this reason, the agent keeps the connection open.

## macOS permission

- The tool needs Input Monitoring to open the devices.
- macOS gives the permission to the program that is responsible. For a command in Terminal, that program is Terminal.
- A program that already runs does not get a new permission. The agent stops, and launchd starts it again. The menu bar app opens itself again one time.
- The permission is related to the path and the certificate of the program. If one of them changes, macOS can ask again.

## Safety rules

- The mouse always moves first.
- The agent does not send a switch more than 20 seconds after the request. If the Mac went to sleep during the switch, the agent stops. Thus a switch does not occur by surprise after sleep.
- The tool writes only the name of this Mac. It does not delete a pairing.
- The Easy-Switch keys always operate. They are the manual alternative.

## Tests

`swift test` does not need the devices. The tests replay data that we recorded from the devices. `System` lets the `LogiAgent` tests use simulated devices, a simulated clock and simulated notifications. GitHub runs the tests on each pull request.

A test cannot show that a real device moves. After you change `LogiHID` or the switch sequence, press Scroll Lock on a Mac with the real devices.

## Change the project for other uses

The project supports only macOS and the two devices in this document. If you want more, make a fork. These notes can help.

### Other Logitech devices

The device must use Bluetooth and support ChangeHost (`0x1814`).

1. Find the product ID in **System Information > Bluetooth**.
2. Put the ID in the config. Keep the names `mouse` and `keyboard`.

   ```json
   {"devices": {"mouse": {"vid": "0x046D", "pid": "0xB042", "usagePage": "0xFF43", "usage": "0x0202"}}}
   ```

3. Run `logitech-switcher discover` and make sure that it shows the slots.
4. If you replace the keyboard, run `logitech-switcher controls`. Select a control that shows `analyticsKeyEvents` and use it as the `trigger`.

### Bolt and Unifying receivers

These receivers use short reports (`0x10`) and a different index for each device. You must change `HIDPP.swift` and the code that finds the devices.

### Linux and Windows

`LogiCore` uses only Foundation, so it is the best part to use again. We did not compile it on other systems. Replace `LogiHID` with hidraw or hidapi. Also replace the macOS functions in `LogiAgent`: the notifications and the run loop.
