<p align="center">
  <img src="docs/icon.png" width="104" alt="">
</p>

<h1 align="center">ViperBar</h1>

<p align="center">Battery and charging status for the <strong>Razer Viper V4 Pro</strong> in your Mac’s menu bar and Terminal.</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/actions/workflows/ci.yml"><img src="https://github.com/kaonis/viperbar/actions/workflows/ci.yml/badge.svg?branch=main" alt="macOS tests and packaging"></a>
  <a href="https://github.com/kaonis/viperbar/releases/latest"><img src="https://img.shields.io/github/v/release/kaonis/viperbar?color=23875c" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-476171" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/latest/download/ViperBar-universal.zip"><strong>Download ViperBar.app</strong></a>
  · <a href="https://github.com/kaonis/viperbar/releases/latest/download/viper-battery-universal.zip"><strong>Download the CLI</strong></a>
  · <a href="https://github.com/kaonis/viperbar/releases/latest">Release notes and checksums</a>
</p>

<p align="center"><img src="docs/states.png" width="642" alt="Menu bar symbols for wireless, wired, charging, full, low battery and offline"></p>

Plug in the USB cable or the HyperSpeed receiver. ViperBar reads the mouse directly through macOS and shows a percentage next to its icon. Click once to see the connection, charging state and time of the last reading. Click again, press Escape or click elsewhere to close the menu.

- **macOS 13 or later** on Apple Silicon or Intel. Each download contains both architectures.
- **Two independent tools.** Install either one or both. The menu bar app never launches a shell command.
- **Local and read-only.** No Razer account, Synapse, Homebrew, driver, privileged helper, telemetry or network access required. The GitHub menu item opens the project in your browser.
- **Designed for a laptop.** USB changes trigger a check. A single timer handles occasional updates while the mouse is connected.

## Install

Download the ZIP for the tool you want and extract it. The public builds are **ad hoc signed and not notarized by Apple**. Gatekeeper may block downloaded binaries. You can [build from source](#build-from-source) with Xcode instead.

**Menu bar** · Move `ViperBar.app` to Applications and open it. Look for the mouse in the menu bar. ViperBar stays out of the Dock. Reopen the running app in Finder to show Settings.

**Terminal** · Put `viper-battery` in a directory on your `PATH`. Run it directly from the extracted directory with `./viper-battery` to try it first.

To verify a download, save [SHA256SUMS](https://github.com/kaonis/viperbar/releases/latest/download/SHA256SUMS) from the same release alongside the ZIP and run the matching command in that directory.

```sh
grep ' ViperBar-universal.zip$' SHA256SUMS | shasum -a 256 -c -
grep ' viper-battery-universal.zip$' SHA256SUMS | shasum -a 256 -c -
```

## Make it yours

<p align="center"><img src="docs/variants.png" width="642" alt="Black and white shells with and without grip tape"></p>

Choose **Settings…** in the status menu. Select the black or white shell and toggle grip tapes to match your mouse. The preview, menu and status icon update together. These choices only affect ViperBar.

<p align="center"><img src="docs/settings.png" width="377" alt="ViperBar Settings showing mouse color, grips, percentage, open at login, energy and notifications"></p>

**Open at login** and **low battery notifications** start off. Enable alerts to request notification access and select a threshold from 10% to 30%. A single alert fires per low battery cycle. Charging or recovering five percentage points above the threshold resets it. The orange low-battery icon uses 20% independently of the notification setting.

### How often does it check?

| Setting | On battery or full | Charging |
| --- | ---: | ---: |
| 5 minutes | 5 min | 2 min |
| **10 minutes (default)** | **10 min** | **3 min** |
| 30 minutes | 30 min | 5 min |

Low Power Mode doubles these intervals. macOS can defer a check by another 15% to combine wakeups. Automatic reads pause when the display or Mac sleeps, or the user session becomes inactive. Disconnecting USB stops periodic checks. If only the receiver remains and the mouse stops answering, retries slow to once every 30 minutes, or 60 in Low Power Mode.

<p align="center"><img src="docs/header.png" width="286" alt="Menu header showing 46% battery, charging, USB and the last check time"></p>

Opening the menu shows the cached reading. Choose **Refresh Now** for a fresh one. These checks do **not** change the mouse’s gaming polling rate, DPI or firmware.

## Command line

```console
$ viper-battery
Razer Viper V4 Pro  39%  (100/255)  Not charging  ·  wireless

$ viper-battery --json
{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}
```

The CLI reads once and exits. `charging` is `null` if only the battery query succeeded. Errors go to stderr, leaving stdout empty for scripts.

| Exit | Meaning |
| ---: | --- |
| 0 | Reading, help or version printed |
| 1 | Mouse asleep, busy, unavailable or invalid response |
| 2 | Neither a cable nor a receiver detected |
| 64 | Unsupported arguments |

## Build from source

Use a recent Xcode with Swift 6. The package has no external dependencies.

```sh
git clone https://github.com/kaonis/viperbar.git
cd viperbar
swift test
./scripts/build.sh
./scripts/verify.sh
open dist/ViperBar.app
./dist/viper-battery --json
```

The build produces a complete app bundle, CLI, two Universal 2 ZIPs and checksums under `dist/`. For a local development signature, set `SIGN_IDENTITY` to a valid signing identity when running the build. Use the app bundle for notifications and login items.

## Troubleshooting

- **USB switch** · The receiver must be routed to this Mac. Give USB a moment to settle after switching. ViperBar prefers a working cable if both connections are present.
- **Receiver connected, no reading** · Wake the mouse and choose Refresh Now. An attached receiver can outlive its radio connection. A failed read never appears as a flat battery.
- **Repeated busy or invalid replies** · Close other mouse configuration tools and try a direct USB port. Include the connection type, macOS version and CLI error in a [bug report](https://github.com/kaonis/viperbar/issues/new).
- **Remove** · Disable Open at login, quit ViperBar, then remove the app and any CLI copy you installed.

## Development

[Architecture and power policy](docs/architecture.md) · [Contributing and hardware checks](CONTRIBUTING.md) · [Changelog](CHANGELOG.md)

The Viper V4 Pro is the only supported model. Both wired and wireless reads were tested on physical hardware. The test suite also runs without a mouse. Thanks to the [OpenRazer community](https://github.com/openrazer/openrazer/issues/2760) for documenting the USB protocol.

[MIT licensed](LICENSE). ViperBar is an independent project. Razer, Viper and HyperSpeed are trademarks of their respective owners. There is no affiliation with or endorsement by Razer.
