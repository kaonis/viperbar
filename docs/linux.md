# ViperBar on Linux and SteamOS

Click the mouse in your system tray to see the last battery reading. The native Qt 6 app works with the same Swift reader as the command line. This preview targets **Desktop Mode** on Steam Deck. It has no Gaming Mode overlay. We still need feedback from real Linux hardware.

## Download the preview

| Computer | Tray app and CLI | CLI only |
| --- | --- | --- |
| Steam Deck, Intel or AMD PC | [x86-64 ↓](https://github.com/kaonis/viperbar/releases/download/linux-v1.1.0-preview.1/ViperBar-linux-x86_64-preview.tar.gz) | [x86-64 ↓](https://github.com/kaonis/viperbar/releases/download/linux-v1.1.0-preview.1/viper-battery-linux-x86_64-preview.tar.gz) |
| ARM64 Linux | [aarch64 ↓](https://github.com/kaonis/viperbar/releases/download/linux-v1.1.0-preview.1/ViperBar-linux-aarch64-preview.tar.gz) | [aarch64 ↓](https://github.com/kaonis/viperbar/releases/download/linux-v1.1.0-preview.1/viper-battery-linux-aarch64-preview.tar.gz) |

1. On Steam Deck, choose **Steam → Power → Switch to Desktop** and open Konsole. On other Linux machines, open a terminal. Check the CPU with `uname -m`.
2. Save your archive and [SHA256SUMS](https://github.com/kaonis/viperbar/releases/download/linux-v1.1.0-preview.1/SHA256SUMS) in the same folder. These are unsigned preview builds. Check the filename and checksum before launching.
3. In that folder, run the commands below as your regular user. Keep the extracted folder under your home directory.

```sh
name="ViperBar-linux-$(uname -m)-preview"
grep -F "  $name.tar.gz" SHA256SUMS | sha256sum -c - &&
  tar -xzf "$name.tar.gz" && ./"$name"/ViperBar
```

For the CLI-only download, replace `ViperBar-linux` with `viper-battery-linux` and the final `ViperBar` with `viper-battery --json`. A failed checksum means you should stop and download a fresh copy. Both packages include their Swift runtime and matching source.

## Check your battery

Left-click for the battery panel. Click again, click outside or use Escape to dismiss it. Right-click for your desktop’s menu. If there’s no tray host, ViperBar opens a small window instead. Opening the panel uses the cached reading. Choose **Refresh Now** or press F5 for a fresh one.

<p align="center"><img src="tray-linux.png" width="344" alt="Linux tray panel showing a simulated 46 percent reading while charging"></p>

In **Settings**, choose a shell color, grip tapes or a number in place of the mouse. The offline mouse returns when no reading is available. You can add an applications menu shortcut, open at login or enable low battery alerts. All three are opt-in. Charging or recovering five points above your threshold resets the alert. **About** includes project links, source, GitHub Sponsors and Ko-fi.

<p align="center"><img src="settings-linux.png" width="365" alt="Linux settings for appearance, shortcuts, energy and low battery alerts"></p>

ViperBar checks every 10 minutes by default, or 3 while charging. The 5 and 30 minute options use 2 and 5 minutes while charging. System power saver or **Always double the intervals** doubles the delay once. Checks pause on supported sleep and lock signals. With no cable or receiver, there is no polling timer. A sleeping mouse with its receiver attached gets retries after 1, 5, 15 and then 30 minutes.

## Setup and removal

- **Requirements** · We build the tray on Ubuntu 24.04. The binaries need glibc 2.38+, Qt 6.4+ (Widgets, D-Bus and the Wayland or X11 platform plugin) and libudev. A desktop with StatusNotifierItem support, such as KDE Plasma, gives the full tray experience. Your desktop controls notification delivery and panel placement.
- **Missing a library?** Run `./ViperBar` in a terminal to see the error. Use your distribution’s packages, build locally or try the standalone CLI, which needs no Qt. Keep SteamOS read-only protection enabled.
- **No icon?** Check your hidden tray items. Run `./ViperBar --settings` or `./ViperBar --about` to reach an existing instance. If USB events are unavailable, use **Refresh Now**.
- **Moving or uninstalling?** Turn off the launcher and login entries first, quit ViperBar and move or delete its folder. Settings stay in `$XDG_CONFIG_HOME/kaonis/ViperBar.conf` (normally `~/.config/kaonis/ViperBar.conf`). Delete that file only to reset your preferences.
- **One reading** · From the extracted directory, run `./viper-battery --json`. [CLI reference](https://github.com/kaonis/viperbar/blob/main/docs/cli.md). If a restricted shell cannot read the command line, try a normal terminal with access to the process’s own `/proc` entries.

## If USB access is denied

ViperBar searches sysfs for a matching USB interface and opens only the corresponding `/dev/hidrawN`. The two battery queries use HID feature reports, which can require read and write access to that specific node. No input events are read.

For a **systemd desktop** using udev and logind, the included [optional rule](https://github.com/kaonis/viperbar/blob/main/packaging/linux/70-viperbar.rules) requests access for the active local seat to interface 03 of `1532:00e5` and `1532:00e6`. This grants other processes in that user's session raw access to that interface too. Review the file and only install it if needed. If your system is managed or the directory is read-only, ask the administrator. Keep SteamOS read-only protection enabled.

From the extracted folder on a machine you administer, first check that the destination file is unused. Then install only the rule and reload udev.

```sh
rule=/etc/udev/rules.d/70-viperbar.rules
if [ -e "$rule" ] || [ -L "$rule" ]; then
    echo "An existing rule needs review. No changes made."
else
    sudo install -m 0644 70-viperbar.rules "$rule" && sudo udevadm control --reload-rules
fi
```

Unplug and reconnect the cable or receiver. Run the CLI again **without sudo**. Avoid blanket hidraw permissions, `chmod 666`, or adding your user to a group that can read all input devices. To undo your own installation, remove only that file with `sudo rm /etc/udev/rules.d/70-viperbar.rules`, reload with `sudo udevadm control --reload-rules` and reconnect.

## Build and test

For the CLI, use a Swift 6 Linux toolchain with Clang and Linux UAPI headers. To build the tray, also install CMake, Ninja, pkg-config, Qt 6 base development files and libudev development headers. The [builder](https://github.com/kaonis/viperbar/blob/main/packaging/linux/Dockerfile) lists Ubuntu packages for building and testing.

```sh
git clone https://github.com/kaonis/viperbar.git
cd viperbar
./scripts/test-linux.sh
./scripts/build-linux-tray.sh
./.build/linux-tray/ViperBar
```

The [Linux workflow](https://github.com/kaonis/viperbar/blob/main/.github/workflows/linux.yml) builds x86-64 and ARM64 natively. It tests the Qt controls, a simulated HID endpoint, the tray and its D-Bus menu on isolated X11 and Wayland desktops. Development artifacts from [main](https://github.com/kaonis/viperbar/actions/workflows/linux.yml?query=branch%3Amain) are kept for 14 days.

For release archives, install the matching [Swift Static Linux SDK](https://www.swift.org/documentation/articles/static-linux-getting-started.html) for the standalone CLI. From a clean Git checkout, run `./scripts/package-linux.sh --desktop` for both archives or omit `--desktop` for the CLI alone. See `dist/linux-tray-$(uname -m)/` and `dist/linux-$(uname -m)/`. Each package includes project notices, the Swift license and the [musl notice](https://musl.libc.org/releases/musl-1.2.5.tar.gz).

## Help verify hardware

- Compare the cable during charging and the receiver on battery. Try both attached, then unplug the cable and run the command again.
- Switch USB to another computer. Check that the old percentage disappears and that the CLI exits 2 with empty stdout. Switch back and watch for a fresh reading after one second of quiet.
- Check the tray panel, shortcuts and alerts. Try locking, sleeping and waking the desktop. Mention whether you use X11 or Wayland.
- With only the receiver attached, turn the mouse off and check for a read error. Wake the mouse and check the next fresh reading. Record anything unexpected.
- On Steam Deck, include the SteamOS version, Desktop Mode and whether you used a dock. For any Linux system, include `uname -m`, `uname -r`, the build's `REVISION`, connection type, exit code and sanitized output in a [hardware report](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). Leave out serial numbers, full system logs and unrelated devices.

See [Valve's Desktop Mode guidance](https://help.steampowered.com/en/faqs/view/671a-4453-e8d2-323c), the [Linux hidraw interface](https://docs.kernel.org/hid/hidraw.html) and [udev rules](https://www.freedesktop.org/software/systemd/man/latest/udev.html).
