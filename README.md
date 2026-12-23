# Logitech Switcher

Switch your Logitech MX Keys S keyboard and MX Master 4 mouse between Macs with a
single key. Press **Scroll Lock** and both devices move to your next Mac.

It works over Bluetooth with up to three Macs, and you don't need Logi Options+.
The Easy-Switch buttons on both devices still work as usual.

## Before you start

You'll need:

- macOS 13 or later, on an Apple silicon or Intel Mac
- An MX Keys S and an MX Master 4, both paired with each Mac over Bluetooth. USB
  receivers aren't supported.
- The same Easy-Switch number for each Mac on both devices. For example, if a Mac
  is number 2 on the keyboard, it must be number 2 on the mouse.

## Install

There are two versions. Choose one for each Mac and download it from the
[latest release](https://github.com/Code-Assembly/logitech-switcher/releases/latest):

- **Menu bar app** (`logitech-switcher-menu.zip`): shows an icon while it's running.
  This is the best choice for most people.
- **Background agent** (`logitech-switcher.zip`): does the same job without an icon.

To install the menu bar app:

1. Unzip the download and move `Logitech Switcher.app` to your `/Applications`
   folder.
2. Open the app. macOS will show a warning because the app isn't notarized by Apple.
   Click **Done**, then go to **System Settings > Privacy & Security** and click
   **Open Anyway**.
3. Allow Input Monitoring when macOS asks for it.
4. To start the app automatically, click its keyboard icon in the menu bar and turn
   on **Open at Login**.

Repeat these steps on your other Macs, then press Scroll Lock to try it out.

The [install guide](docs/install.md) covers the background agent, updating,
uninstalling and fixing common problems.

## Learn more

- [Install guide](docs/install.md): set up, update, remove or build either version
- [Reference](docs/reference.md): settings, commands, logs and exit codes
- [Architecture](docs/architecture.md): how it works and how to adapt it
- [AGENTS.md](AGENTS.md): guidelines for contributors and coding agents

## Disclaimer

This is an independent project. It isn't affiliated with, endorsed by or supported
by Logitech. Logitech, MX Keys and MX Master are trademarks of Logitech.

The project has only been tested with one MX Keys S and one MX Master 4, so devices
with different firmware may behave differently. It changes three things on your
devices: which Mac they're connected to, whether the keyboard reports Scroll Lock
presses, and the name stored for each Mac. It never removes a pairing. Use it at your
own risk.

## Licence

Released under the [MIT licence](LICENSE).
