# Install guide

Install one version on each Mac. Do not install the two versions on the same Mac.

| | Menu bar app | Background agent |
|---|---|---|
| File | `logitech-switcher-menu.zip` | `logitech-switcher.zip` |
| Shows that it runs | Yes, with a keyboard icon | No |
| Starts at login | If you turn on **Open at Login** | Always |
| How to stop it | Click **Quit** in the menu | Run `uninstall.sh` |

The icon is dim when a device is not connected to this Mac.

## Before you start

1. Pair the keyboard and the mouse with each Mac through Bluetooth.
2. Use the same Easy-Switch number for a Mac on the two devices.
3. Quit Logi Options+. It can change the same keyboard settings.

## Install the menu bar app

1. If this Mac has the background agent or the older `logi-switch`, [remove it](#remove-the-background-agent). The app does not start if the agent is loaded.
2. Unzip `logitech-switcher-menu.zip`.
3. Move `Logitech Switcher.app` to `/Applications`.
4. Open the app. macOS shows a warning, because Apple did not notarize the app.
5. Click **Done**.
6. Open **System Settings > Privacy & Security** and click **Open Anyway**.
7. Allow Input Monitoring. The app then opens again automatically.
8. If you want the app to start at login, click **Open at Login** in its menu.

If macOS tells you that the app is damaged, remove the download mark. Then open the app again.

```bash
xattr -dr com.apple.quarantine "/Applications/Logitech Switcher.app"
```

## Install the background agent

1. Connect the keyboard and the mouse to this Mac.
2. If the menu bar app runs, turn off **Open at Login** and click **Quit**.
3. Unzip `logitech-switcher.zip`.
4. In Terminal, go to the folder that contains the unzipped folder.
5. Run the install script:

   ```bash
   bash logitech-switcher/install.sh
   ```

6. Allow Input Monitoring for `logitech-switcher`.

The script copies the program to `~/.local/bin/logitech-switcher`. It also adds a LaunchAgent with the name `local.logitech-switcher.agent`.

## Update

- **Menu bar app:** Quit the app. Replace it in `/Applications` with the new version.
- **Background agent:** Run the new `install.sh`. The Input Monitoring permission stays.

## Remove the menu bar app

1. Turn off **Open at Login** in the menu.
2. Click **Quit**.
3. Delete the app from `/Applications`.

## Remove the background agent

If you have the script, run it:

```bash
bash logitech-switcher/uninstall.sh          # agent and program
bash logitech-switcher/uninstall.sh --all    # also the config and the log
```

If you do not have the script, run these commands. They also remove the older `logi-switch`. If macOS shows "No such process", that agent did not run.

```bash
launchctl bootout gui/$(id -u)/local.logitech-switcher.agent
launchctl bootout gui/$(id -u)/local.logi-switch.agent
rm -f ~/.local/bin/logitech-switcher ~/.local/bin/logi-switch
rm -f ~/Library/LaunchAgents/local.logitech-switcher.agent.plist ~/Library/LaunchAgents/local.logi-switch.agent.plist
```

Then remove the entry in **System Settings > Privacy & Security > Input Monitoring**.

## Build it yourself

You need Swift 5.9 or later. Xcode includes Swift.

1. Make the signing certificate. Do this one time on the Mac that builds.

   ```bash
   scripts/make-signing-cert.sh
   ```

2. Build one version or the two versions:

   ```bash
   scripts/build.sh                          # background agent
   scripts/build.sh logitech-switcher-menu   # menu bar app
   ```

The script writes the results to `dist/`. Each build operates on Apple silicon and on Intel.

> **CAUTION:** Keep the same certificate for all builds. If the certificate changes, macOS removes the Input Monitoring permission.

## Scripts

| Script | Function |
|---|---|
| `make-signing-cert.sh` | Makes a self-signed certificate in your login keychain |
| `build.sh` | Builds, signs and zips one version |
| `install.sh` | Installs and starts the background agent. Also removes an older `logi-switch` |
| `uninstall.sh` | Stops and removes the background agent. Also removes an older `logi-switch` |

The menu bar app does not use `install.sh` or `uninstall.sh`.
