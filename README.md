<h1 id="viperbar" align="center">
  <img src="docs/banner.jpg" width="100%" alt="ViperBar">
</h1>

<p align="center"><strong>Check your mouse battery before you queue.</strong><br>
A lightweight macOS menu bar app and CLI for the Razer Viper V4 Pro.</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/latest"><img src="https://img.shields.io/github/v/release/kaonis/viperbar?style=flat-square&color=168466&logo=github&label=release" alt="Latest release"></a>
  <a href="https://github.com/kaonis/viperbar/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/kaonis/viperbar/ci.yml?branch=main&style=flat-square&logo=githubactions&logoColor=white&label=tests" alt="macOS tests and packaging"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-263342?style=flat-square&logo=apple" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Universal_2-Apple_Silicon_%2B_Intel-316c97?style=flat-square" alt="Universal 2 for Apple Silicon and Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-476171?style=flat-square" alt="MIT license"></a>
  <a href="docs/adding-a-mouse.md"><img src="https://img.shields.io/badge/mouse_drivers-PRs_welcome-8b5cc7?style=flat-square&logo=swift&logoColor=white" alt="Mouse driver contributions welcome"></a>
</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/latest/download/ViperBar-universal.zip"><strong>Download the Mac app ↓</strong></a>
  · <a href="https://github.com/kaonis/viperbar/releases/latest/download/viper-battery-universal.zip"><strong>Mac CLI ↓</strong></a>
  · <a href="https://github.com/kaonis/viperbar/releases/latest">Release notes</a>
  · <a href="#bring-your-mouse">Add a mouse</a>
  · <a href="#support-the-project">Sponsor</a>
</p>

<p align="center">
  <a href="docs/linux.md"><img src="https://img.shields.io/badge/Linux_CLI-preview-276a76?style=flat-square&logo=linux&logoColor=white" alt="Linux CLI preview"></a><br>
  <a href="docs/linux.md">Test the standalone CLI on Linux or SteamOS Desktop Mode</a> · x86-64 and ARM64
</p>

<p align="center"><img src="docs/states.png" width="642" alt="Menu bar symbols for wireless, wired, charging, full, low battery and offline"></p>

## Get playing

1. **Download** the [Mac app](https://github.com/kaonis/viperbar/releases/latest/download/ViperBar-universal.zip), unzip it and move ViperBar to Applications.
2. **Connect** the cable or HyperSpeed receiver to your Mac. Open ViperBar and look for the mouse in the menu bar.
3. **Click** for the last reading. Choose **Refresh Now** to check immediately, or **Settings…** to customize the icon and get a warning before your next match.

The [standalone CLI](#command-line) works independently. Each ZIP includes Apple Silicon and Intel builds for macOS 13+. The downloads are **ad hoc signed and not notarized by Apple**. If Gatekeeper blocks a download, you can [build from source](#build-from-source).

<details>
<summary>Verify a download with SHA-256</summary>

Save [SHA256SUMS](https://github.com/kaonis/viperbar/releases/latest/download/SHA256SUMS) from the same release alongside the ZIP. Run the matching command in that folder.

```sh
grep ' ViperBar-universal.zip$' SHA256SUMS | shasum -a 256 -c -
grep ' viper-battery-universal.zip$' SHA256SUMS | shasum -a 256 -c -
```

</details>

## Easy on your MacBook

The default schedule checks the mouse **once every ten minutes** on battery. You can refresh sooner, and reconnecting triggers a fresh check. It stops periodic checks when USB disconnects and pauses while the display or Mac sleeps. A single timer gives macOS room to group wakeups. No continuous input monitoring, animations or background helper.

**Your gaming polling rate stays untouched.** ViperBar asks for battery data over USB. Your DPI, buttons and firmware stay as you set them.

| Refresh option | Running on battery or full | Charging |
| --- | ---: | ---: |
| 5 minutes | 5 min | 2 min |
| **10 minutes (default)** | **10 min** | **3 min** |
| 30 minutes | 30 min | 5 min |

Low Power Mode doubles both intervals. Opening the menu shows a cached reading with its timestamp. If the receiver stays attached while the mouse is asleep, failed reads back off to 30 minutes, or 60 in Low Power Mode. [Read about scheduling and USB access](docs/architecture.md).

<p align="center"><img src="docs/header.png" width="286" alt="Menu showing 46% battery, charging, USB and the last check time"></p>

## Match your setup

<p align="center"><img src="docs/variants.png" width="642" alt="Black and white shells with and without grip tape"></p>

Pick **Black** or **White**, toggle **Show grip tapes**, or hide the percentage. The preview, menu and status icon update together. The app lives in the menu bar and stays out of the Dock. Click the icon again, press Escape or click elsewhere to close the menu.

<details>
<summary>Settings, login and low battery alerts</summary>

<p align="center"><img src="docs/settings.png" width="377" alt="Settings showing color, grips, percentage, open at login, energy and notifications"></p>

Reopen the running app in Finder to show Settings. **Open at login** and **notifications** start off. Enable alerts and pick a threshold from 10% to 30%. Charging or recovering five points above that threshold resets the one-time warning. The orange icon always indicates 20% or less on battery.

</details>

## Bring your mouse

| Model | Cable | Receiver | Verification |
| --- | --- | --- | --- |
| Razer Viper V4 Pro | USB `1532:00E5` | HyperSpeed `1532:00E6` | Both tested on macOS. [Linux testing needed](docs/linux.md#help-verify-hardware) |

**Got a different wireless mouse?** We welcome other Razer models and other brands. Each device needs its own verified USB IDs and battery protocol. Bluetooth-only models need another transport. The table above lists what works today.

- 🎮 **Have the hardware?** [Request a mouse or volunteer to test](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). No Swift experience needed.
- 🛠 **Write Swift?** [Add a profile or battery driver](docs/adding-a-mouse.md). The app and CLI share the same catalog, scheduling stays in the app, and tests can replay responses without a mouse.
- 🧪 **Have a USB switch?** [Help test someone’s model](https://github.com/kaonis/viperbar/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22mouse%20support%22) through charging, sleep and reconnects.

## Support the project

<!-- funding:start -->
[![Sponsor @kaonis on GitHub](https://img.shields.io/badge/Sponsor-kaonis-db61a2?style=flat-square&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/kaonis)
[![Support ViperBar on Ko-fi](https://img.shields.io/badge/Ko--fi-Support_ViperBar-ff5e5b?style=flat-square&logo=kofi&logoColor=white)](https://ko-fi.com/harrykaonis)
<!-- funding:end -->

ViperBar is free and open source. Tips and sponsorships help me test more mice and receivers and keep the app and CLI working across macOS releases.

You can also star the repo, share it with a teammate, or [test a mouse](#bring-your-mouse).

## Command line

Extract the [macOS CLI ZIP](https://github.com/kaonis/viperbar/releases/latest/download/viper-battery-universal.zip) or follow the [Linux and SteamOS preview instructions](docs/linux.md). Run `./viper-battery` in the extracted folder or move it to a directory on your `PATH`.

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
| 1 | Mouse asleep, busy, unavailable, access denied or invalid response |
| 2 | Neither a cable nor a receiver detected |
| 64 | Unsupported arguments |

## Build from source

On macOS, use a recent Xcode with Swift 6. The package has no external dependencies. For Linux, see [build and test](docs/linux.md#build-and-test).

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

## Privacy

Battery reads are local, using IOKit on macOS and hidraw on Linux. No Synapse, Razer account, telemetry, Homebrew runtime or network connection is required. ViperBar never reads mouse motion or keystrokes. The GitHub menu item opens the project in your browser.

## Troubleshooting

- **USB switch** · The receiver must be routed to this Mac. Give USB a moment to settle after switching. ViperBar prefers a working cable if both connections are present.
- **Receiver connected, no reading** · Wake the mouse and choose Refresh Now. An attached receiver can outlive its radio connection. A failed read never appears as a flat battery.
- **Repeated busy or invalid replies** · Close other mouse configuration tools and try a direct USB port. Include the connection type, macOS version and CLI error in a [bug report](https://github.com/kaonis/viperbar/issues/new).
- **Remove** · Disable Open at login, quit ViperBar, then remove the app and any CLI copy you installed.

## Development

[Architecture and power policy](docs/architecture.md) · [Contributing and hardware checks](CONTRIBUTING.md) · [Changelog](CHANGELOG.md)

The Viper V4 Pro is the only supported model. Both connections were tested on a physical mouse under macOS. The test suite also runs without a mouse. Thanks to the [OpenRazer community](https://github.com/openrazer/openrazer/issues/2760) for documenting the USB protocol.

[MIT licensed](LICENSE). ViperBar is an independent project. Razer, Viper and HyperSpeed are trademarks of their respective owners. There is no affiliation with or endorsement by Razer.
