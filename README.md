# Logitech Switcher

Move your Logitech MX Keys S keyboard and MX Master 4 mouse to your next Mac by
pressing **Scroll Lock**. It works over Bluetooth, for up to three Macs, without
Logi Options+.

The mouse goes first and the keyboard follows. Your Easy-Switch keys keep working
as usual.

## Get it

[Download the latest release](https://github.com/Code-Assembly/logitech-switcher/releases/latest)
and pick one for each Mac:

- **`logitech-switcher-menu.zip`**: a menu bar app with an icon that shows it's
  running. Start here if you're not sure.
- **`logitech-switcher.zip`**: the same thing in the background, with no icon.

For the menu bar app:

1. Unzip it, move `Logitech Switcher.app` to `/Applications` and open it.
2. macOS will warn you, because the app isn't notarized. Click **Done**, then
   **Open Anyway** in System Settings > Privacy & Security.
3. Allow Input Monitoring when asked.
4. Click the keyboard icon and turn on **Open at Login**.

Do the same on your other Macs, then press Scroll Lock.

Upgrading, using the background version or stuck on a step? See the
[install guide](docs/install.md).

## You'll need

- macOS 13 or later, on Apple silicon or Intel
- An MX Keys S and an MX Master 4, paired to each Mac over Bluetooth (not a USB
  receiver)
- The same Easy-Switch number for a Mac on both devices

## More

- [Install guide](docs/install.md): both versions, updates, removal and building
  it yourself
- [Reference](docs/reference.md): settings, commands, logs and exit codes
- [Architecture](docs/architecture.md): how it works, and how to adapt it to other
  devices or systems
- [AGENTS.md](AGENTS.md): rules for coding agents and contributors

## Good to know

This is an independent project, not affiliated with or supported by Logitech.
Logitech, MX Keys and MX Master are trademarks of Logitech. It was built and tested
with one MX Keys S and one MX Master 4, so other firmware may behave differently.
It switches your devices between Macs, turns on reporting for the Scroll Lock key
and updates this Mac's name on each device. It never deletes a pairing. Use it at
your own risk.

[MIT licence](LICENSE)
