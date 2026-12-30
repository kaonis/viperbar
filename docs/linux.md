# Linux and SteamOS Desktop Mode

The experimental `viper-battery` CLI reads once and exits. It shares the macOS app's Viper V4 Pro battery driver, connection priority, JSON output and error codes. It installs no service and starts no polling loop. The Linux transport still needs testing with a physical mouse and receiver. There is no Linux tray app or Steam Gaming Mode overlay in this preview.

## Try a build

1. On a Steam Deck, choose **Steam → Power → Switch to Desktop** and open Konsole. On other Linux machines, open a terminal. Check the CPU with `uname -m`. Steam Deck uses `x86_64`. An ARM64 machine uses `aarch64`.
2. While signed in to GitHub, open the [Linux CLI workflow](https://github.com/kaonis/viperbar/actions/workflows/linux.yml?query=branch%3Amain). Choose a successful **main** run and download the matching **viper-battery-linux-…-preview** artifact. Main builds are kept for 14 days. The macOS ZIPs on the Releases page cannot run on Linux.
3. Extract the GitHub ZIP into a new folder. From that folder, verify the archive, unpack it and run the CLI as your regular user.

```sh
arch=$(uname -m)
name="viper-battery-linux-$arch-preview"
sha256sum -c SHA256SUMS && tar -xzf "$name.tar.gz" && ./"$name"/viper-battery --json
```

If the checksum fails, stop and get a fresh artifact. The binary includes the Swift runtime. Keep it under your home directory. There is no need to change the SteamOS system image, install a kernel module or replace a driver.

A typical successful reading looks like this.

```json
{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}
```

Run `./viper-battery` from the extracted directory for text output. The CLI reports one device and prefers a working cable. An unreadable charging flag is `null`. It never turns an offline receiver into a zero-percent reading.

| Exit code | Meaning | Next step |
| --- | --- | --- |
| 0 | Reading, help or version | Compare a reading with a trusted source |
| 1 | Busy, sleeping, denied, unavailable or invalid reply | Check stderr, wake the mouse and retry once |
| 2 | No supported endpoint visible | Check USB routing and the cable or receiver |
| 64 | Invalid or unavailable arguments | Check the options with `./viper-battery --help` |

If a restricted shell reports “Cannot read the command line”, try a regular desktop terminal. The static build needs access to its own process information under `/proc`. It exits before USB discovery if it can't tell which command you ran.

## If USB access is denied

The CLI searches sysfs for a matching USB interface and opens only the corresponding `/dev/hidrawN`. The two battery queries use HID feature reports, which can require read and write access to that specific node. No input events are read.

For a **systemd desktop** using udev and logind, the included [optional rule](https://github.com/kaonis/viperbar/blob/main/packaging/linux/70-viperbar.rules) requests access for the active local seat to interface 03 of `1532:00e5` and `1532:00e6`. This grants other processes in that user's session raw access to that interface too. Review the file and only install it if needed. If your system is managed or the directory is read-only, ask the administrator. Keep SteamOS read-only protection enabled.

From the extracted folder on a machine you administer, first check that the destination file is unused. Then install only the rule and reload udev.

```sh
rule=/etc/udev/rules.d/70-viperbar.rules
if [ -e "$rule" ]; then
    echo "An existing rule needs review. No changes made."
else
    sudo install -m 0644 70-viperbar.rules "$rule" && sudo udevadm control --reload-rules
fi
```

Unplug and reconnect the cable or receiver. Run the CLI again **without sudo**. Avoid blanket hidraw permissions, `chmod 666`, or adding your user to a group that can read all input devices. To undo your own installation, remove only that file with `sudo rm /etc/udev/rules.d/70-viperbar.rules`, reload with `sudo udevadm control --reload-rules` and reconnect.

## Build and test

For a native development build, use a Swift 6 Linux toolchain with Clang and Linux UAPI headers. The tests use fake sysfs entries and a simulated feature endpoint. They need no attached hardware.

```sh
git clone https://github.com/kaonis/viperbar.git
cd viperbar
./scripts/test-linux.sh
swift run viper-battery --json
```

For a portable tarball use the matching [Swift Static Linux SDK](https://www.swift.org/documentation/articles/static-linux-getting-started.html) and GNU binutils. The [Linux workflow](https://github.com/kaonis/viperbar/blob/main/.github/workflows/linux.yml) pins the toolchain image, SDK and checksum. Run `./scripts/package-linux.sh` inside that builder after installing the SDK. It verifies the extracted binary and writes `dist/linux-$(uname -m)/`. The package includes the project license, the toolchain license and the [musl 1.2.5 notice](https://musl.libc.org/releases/musl-1.2.5.tar.gz).

## Help verify hardware

- Compare the cable during charging and the receiver on battery. Try both attached, then unplug the cable and run the command again.
- Switch USB to another computer. Expect exit 2 with empty stdout once both devices are gone. Switch back, wait a moment, then rerun the CLI.
- With only the receiver attached, turn the mouse off and check for a read error. Wake the mouse and check the next fresh reading. Record anything unexpected.
- On Steam Deck, include the SteamOS version, Desktop Mode and whether you used a dock. For any Linux system, include `uname -m`, `uname -r`, the build's `REVISION`, connection type, exit code and sanitized output in a [hardware report](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). Leave out serial numbers, full system logs and unrelated devices.

See [Valve's Desktop Mode guidance](https://help.steampowered.com/en/faqs/view/671a-4453-e8d2-323c), the [Linux hidraw interface](https://docs.kernel.org/hid/hidraw.html) and [udev rules](https://www.freedesktop.org/software/systemd/man/latest/udev.html).
