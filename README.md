<h1 id="viperbar" align="center">
  <img src="docs/banner.jpg" width="100%" alt="ViperBar">
</h1>

<p align="center"><strong>Your mouse battery, at a glance.</strong><br>
See your Razer Viper V4 Pro’s battery and charging status in the Mac menu bar or Windows tray.</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/latest"><img src="https://img.shields.io/github/v/release/kaonis/viperbar?style=flat-square&color=168466&logo=github&label=release" alt="Latest release"></a>
  <a href="https://github.com/kaonis/viperbar/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/kaonis/viperbar/ci.yml?branch=main&style=flat-square&logo=githubactions&logoColor=white&label=tests" alt="macOS tests and packaging"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-263342?style=flat-square&logo=apple" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Universal_2-Apple_Silicon_%2B_Intel-316c97?style=flat-square" alt="Universal 2 for Apple Silicon and Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-476171?style=flat-square" alt="GPL-3.0-only license"></a>
  <a href="docs/adding-a-mouse.md"><img src="https://img.shields.io/badge/mouse_drivers-PRs_welcome-8b5cc7?style=flat-square&logo=swift&logoColor=white" alt="Mouse driver contributions welcome"></a>
</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/latest/download/ViperBar-universal.zip"><strong>Download the Mac app ↓</strong></a>
  · <a href="https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-Setup-x64-1.1.0-beta.1.exe"><strong>Download for Windows ↓</strong></a> (x64 beta)
</p>

<p align="center">
  <a href="docs/windows.md">Windows ARM64, portable ZIPs &amp; setup</a>
  · <a href="https://github.com/kaonis/viperbar/releases/latest/download/viper-battery-universal.zip">Mac CLI ↓</a>
  · <a href="docs/linux.md">Linux &amp; SteamOS preview</a>
  · <a href="#bring-your-mouse">Add a mouse</a>
  · <a href="#support-the-project">Sponsor</a>
</p>

<p align="center"><img src="docs/header.png" width="286" alt="ViperBar showing a mouse charging over USB at 46%"></p>

## Get playing

1. **Mac** — Unzip the app and move **ViperBar** to **Applications**. **Windows** — Run **ViperBar Setup** or [go portable](docs/windows.md). The [Windows beta](https://github.com/kaonis/viperbar/releases/tag/v1.1.0-beta.1) is unsigned. A [Microsoft Store build](docs/windows.md#microsoft-store) is in testing.
2. Plug in your cable or HyperSpeed receiver and click the mouse icon for the last reading. On Windows, either mouse button opens the panel.
3. Make it yours in **Settings**. Pick a black or white mouse, add grip tape or switch to just the battery number. On Mac you can [show both](docs/mac.md#match-your-setup).

Both Mac downloads run on Apple Silicon and Intel with macOS 13+. They’re **ad hoc signed and not notarized by Apple**. [Verify a download](docs/mac.md#verify-a-download) or [build from source](docs/mac.md#build-from-source).

**Prefer Terminal?** Run `./viper-battery --json` for [one reading](docs/cli.md) or `--help` for options. On Linux or a Steam Deck in Desktop Mode, [try the preview](docs/linux.md) and tell us how it goes.

## Between matches

ViperBar checks every **10 minutes**, or every **3 minutes** while charging. Energy saving doubles those intervals. Checks pause during sleep and stop when you unplug. Need a quick check? Hit **Refresh Now**.

Readings stay on your computer. No Synapse, account or telemetry required. Your DPI and polling rate stay exactly where you set them.

[Code signing policy](docs/code-signing.md) · [Privacy policy](docs/code-signing.md#privacy-policy)

## Bring your mouse

The Viper V4 Pro is our first supported mouse. Got another Razer or a different wireless mouse? [Tell us what’s on your desk](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). You can help by testing a build, even if you’ve never written Swift.

[Add a driver](docs/adding-a-mouse.md) · [Contribute](CONTRIBUTING.md) · [How it works](docs/architecture.md) · [Troubleshooting](docs/mac.md#troubleshooting) · [Changelog](CHANGELOG.md)

## Support the project

<!-- funding:start -->
[![Sponsor @kaonis on GitHub](https://img.shields.io/badge/Sponsor-kaonis-db61a2?style=flat-square&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/kaonis)
[![Support ViperBar on Ko-fi](https://img.shields.io/badge/Ko--fi-Support_ViperBar-ff5e5b?style=flat-square&logo=kofi&logoColor=white)](https://ko-fi.com/harrykaonis)
<!-- funding:end -->

Ever had to hunt for a cable mid-match? A coffee helps me test more mice and receivers. You’ll also find both links in **About ViperBar** on Mac and in the Windows GitHub builds.

ViperBar is [GPL-3.0-only](LICENSE). New packages include the matching source. The original [Mac v1.0.0](https://github.com/kaonis/viperbar/releases/tag/v1.0.0) and [earlier MIT builds](https://github.com/kaonis/viperbar/blob/8e97555/LICENSE) keep their original terms.

Thanks to the [OpenRazer community](https://github.com/openrazer/openrazer/issues/2760) for documenting the protocol. ViperBar is independent of Razer.
