<h1 id="viperbar" align="center">
  <img src="docs/banner.jpg" width="100%" alt="ViperBar">
</h1>

<p align="center"><strong>Check your mouse battery before you queue.</strong><br>
See your Razer Viper V4 Pro’s battery level and charging status in the macOS menu bar.</p>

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
  · <a href="https://github.com/kaonis/viperbar/releases/latest/download/viper-battery-universal.zip">Mac CLI ↓</a>
  · <a href="docs/linux.md">Linux &amp; SteamOS preview</a>
  · <a href="#bring-your-mouse">Add a mouse</a>
  · <a href="#support-the-project">Sponsor</a>
</p>

<p align="center"><img src="docs/header.png" width="286" alt="ViperBar showing a mouse charging over USB at 46%"></p>

## Get playing

1. Unzip the Mac app and move **ViperBar** to **Applications**.
2. Connect your USB cable or HyperSpeed receiver and open ViperBar.
3. Click the mouse icon to see the last reading. In [**Settings…**](docs/mac.md#match-your-setup), pick your shell color, add grip tape or set a low battery alert.

Both Mac downloads run on Apple Silicon and Intel with macOS 13+. They’re **ad hoc signed and not notarized by Apple**. [Verify a download](docs/mac.md#verify-a-download) or [build from source](docs/mac.md#build-from-source).

**Prefer Terminal?** Run `./viper-battery --json` for [one reading](docs/cli.md) or `--help` for options. On Linux or a Steam Deck in Desktop Mode, [try the preview](docs/linux.md) and tell us how it goes.

## Easy on your MacBook

ViperBar checks every **10 minutes** by default, or every **3 minutes** while charging. Low Power Mode doubles those intervals. Checks pause when your Mac or display sleeps and stop when you disconnect the hardware. For an update between checks, choose **Refresh Now**.

Readings stay on your Mac. No Synapse, account or telemetry. Your DPI and polling rate stay exactly where you set them.

## Bring your mouse

The Viper V4 Pro is our first supported mouse. Got another Razer or a different wireless mouse? [Tell us what’s on your desk](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). You can help by testing a build, even if you’ve never written Swift.

[Add a driver](docs/adding-a-mouse.md) · [Contribute](CONTRIBUTING.md) · [How it works](docs/architecture.md) · [Troubleshooting](docs/mac.md#troubleshooting) · [Changelog](CHANGELOG.md)

## Support the project

<!-- funding:start -->
[![Sponsor @kaonis on GitHub](https://img.shields.io/badge/Sponsor-kaonis-db61a2?style=flat-square&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/kaonis)
[![Support ViperBar on Ko-fi](https://img.shields.io/badge/Ko--fi-Support_ViperBar-ff5e5b?style=flat-square&logo=kofi&logoColor=white)](https://ko-fi.com/harrykaonis)
<!-- funding:end -->

Ever had to hunt for a cable mid-match? If ViperBar saved you the scramble, a coffee helps me test more mice and receivers.

Thanks to the [OpenRazer community](https://github.com/openrazer/openrazer/issues/2760) for documenting the protocol. ViperBar is [MIT licensed](LICENSE) and independent of Razer.
