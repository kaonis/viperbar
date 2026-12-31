# ViperBar on macOS

[Download the Mac app](https://github.com/kaonis/viperbar/releases/download/macos-v1.1.0/ViperBar-universal.zip) for macOS 13 or later. Apple Silicon and Intel use the same ZIP. Unzip it, move ViperBar to Applications and open it. Connect your Viper V4 Pro by USB or with the HyperSpeed receiver.

The app lives in your menu bar, so it won’t show up in the Dock. Click its icon to see the last reading and timestamp. Click again, click outside or press Escape to close the menu. If both connections work, ViperBar uses the cable.

Battery checks run locally through IOKit. ViperBar never reads mouse movement or keystrokes. Project links open in your browser only when clicked.

<p align="center"><img src="states.png" width="642" alt="Menu bar symbols for wireless, wired, charging, full, low battery and offline"></p>

## Match your setup

Open **Settings…** from the menu or reopen the running app in Finder. Pick **Black** or **White** and turn **Show grip tapes** on or off. In **Menu bar**, choose **Mouse**, **Mouse + %** or **Percent**. The mouse returns if a reading is unavailable. Upgrading keeps your old display preference.

<p align="center"><img src="variants.png" width="642" alt="Black and white shells with and without grip tape"></p>

**Open at login** and low battery alerts start off. Pick an alert threshold between 10% and 30%. Charging or recovering five points above your threshold resets the warning. The orange icon always means 20% or less on battery.

<p align="center"><img src="settings.png" width="377" alt="Settings with three menu bar styles, launch, energy and notification controls"></p>

## About ViperBar

Open **About ViperBar** to check your version, report an issue or read the privacy policy. **Source &amp; license** opens the app’s bundled files in Finder. GitHub Sponsors and Ko-fi are optional. Everything works without a donation.

<p align="center"><img src="about-mac.png" width="360" alt="About ViperBar with GitHub Sponsors and Ko-fi buttons"></p>

## Battery checks

| Refresh option | Running on battery or full | Charging |
| --- | ---: | ---: |
| 5 minutes | 5 min | 2 min |
| **10 minutes (default)** | **10 min** | **3 min** |
| 30 minutes | 30 min | 5 min |

Low Power Mode doubles these intervals. **Refresh Now** runs a check on demand. Switching back to your Mac starts a fresh read after the USB connection settles. A sleeping mouse may leave its receiver connected. If reads fail, ViperBar waits 1, 5, 15 and then 30 minutes between retries. [How scheduling works](architecture.md#macos-scheduling)

## Troubleshooting

- **Can’t find the icon?** Look in the menu bar and confirm that ViperBar is running. It works without Synapse.
- **Using a USB switch?** Route the receiver to your Mac and give it a moment to reconnect.
- **Receiver connected but no reading?** Wake the mouse, then choose **Refresh Now**. A failed read never appears as a flat battery.
- **Busy or invalid replies?** Try a direct USB port and close other mouse configuration tools. Include your connection type, macOS version and [CLI error](cli.md) in a [bug report](https://github.com/kaonis/viperbar/issues/new). Leave out serial numbers and unrelated USB logs.
- **Gatekeeper blocked the download?** The app and CLI are ad hoc signed and not notarized by Apple. You can [build locally](#build-from-source).
- **Removing ViperBar?** Turn off **Open at login**, quit the app and remove it from Applications. Delete any standalone CLI copy separately.

## Verify a download

Save [SHA256SUMS](https://github.com/kaonis/viperbar/releases/download/macos-v1.1.0/SHA256SUMS) from the same release alongside the ZIP. Run the command for your ZIP in that folder and look for `OK`.

```sh
grep ' ViperBar-universal.zip$' SHA256SUMS | shasum -a 256 -c -
grep ' viper-battery-universal.zip$' SHA256SUMS | shasum -a 256 -c -
```

## Build from source

Use Xcode with Swift 6. The project has no third-party package dependencies.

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

[Back to ViperBar](../README.md) · [Command line](cli.md) · [Contributing](../CONTRIBUTING.md)
