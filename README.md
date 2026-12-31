<h1 id="viperbar" align="center">
  <img src="docs/banner.jpg" width="100%" alt="ViperBar">
</h1>

<p align="center"><strong>Your mouse battery, at a glance.</strong><br>
See your Razer Viper V4 Pro’s battery and charging status in the Mac menu bar, Windows tray or Linux desktop panel.</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases"><img src="https://img.shields.io/github/v/release/kaonis/viperbar?style=flat-square&color=168466&logo=github&label=release" alt="Latest release"></a>
  <a href="https://github.com/kaonis/viperbar/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/kaonis/viperbar/ci.yml?branch=main&style=flat-square&logo=githubactions&logoColor=white&label=macOS" alt="macOS tests and packaging"></a>
  <a href="https://github.com/kaonis/viperbar/actions/workflows/windows.yml"><img src="https://img.shields.io/github/actions/workflow/status/kaonis/viperbar/windows.yml?branch=main&style=flat-square&label=Windows" alt="Windows tests and packaging"></a>
  <a href="https://github.com/kaonis/viperbar/actions/workflows/linux.yml"><img src="https://img.shields.io/github/actions/workflow/status/kaonis/viperbar/linux.yml?branch=main&style=flat-square&logo=linux&logoColor=white&label=Linux" alt="Linux tests and packaging"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-476171?style=flat-square" alt="GPL-3.0-only license"></a>
  <a href="docs/adding-a-mouse.md"><img src="https://img.shields.io/badge/mouse_drivers-PRs_welcome-8b5cc7?style=flat-square&logo=swift&logoColor=white" alt="Mouse driver contributions welcome"></a>
</p>

<p align="center">
  <a href="https://github.com/kaonis/viperbar/releases/download/macos-v1.1.0/ViperBar-universal.zip"><strong>Mac ↓</strong></a> (Universal 2)
  · <a href="https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-Setup-x64-1.1.0-beta.1.exe"><strong>Windows ↓</strong></a> (x64 beta)
  · <a href="docs/linux.md"><strong>Linux &amp; SteamOS</strong></a> (preview)
</p>

<p align="center">
  <a href="docs/windows.md">Windows ARM64, portable ZIPs &amp; setup</a>
  · <a href="docs/cli.md">CLI downloads</a>
  · <a href="#bring-your-mouse">Add a mouse</a>
  · <a href="#support-the-project">Sponsor</a>
</p>

<p align="center"><img src="docs/header.png" width="286" alt="ViperBar showing a mouse charging over USB at 46%"></p>

## Get playing

- **Mac** · Unzip and move ViperBar to Applications. Apple Silicon and Intel, macOS 13+. [Ad hoc signed, not notarized](docs/mac.md#verify-a-download).
- **Windows** · Run Setup or [grab a portable ZIP](docs/windows.md). The beta is unsigned. The [Microsoft Store build](docs/windows.md#microsoft-store) is in testing.
- **Linux** · [Get the tray preview](docs/linux.md), unpack it and run `./ViperBar`. Use Desktop Mode on Steam Deck. Real mouse tests are welcome.

Plug in the cable or HyperSpeed receiver and click the mouse icon. In **Settings**, pick a black or white shell, add grip tape or swap the mouse for a number. [Mac can show both](docs/mac.md#match-your-setup).

Prefer the terminal? [Run the CLI](docs/cli.md) with `--json` for one reading.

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

Ever had to hunt for a cable mid-match? A coffee helps me test more mice and receivers. You’ll also find both links in **About ViperBar** in the GitHub builds.

ViperBar is [GPL-3.0-only](LICENSE). New packages include the matching source. The original [Mac v1.0.0](https://github.com/kaonis/viperbar/releases/tag/v1.0.0) and [earlier MIT builds](https://github.com/kaonis/viperbar/blob/8e97555/LICENSE) keep their original terms.

Thanks to the [OpenRazer community](https://github.com/openrazer/openrazer/issues/2760) for documenting the protocol. ViperBar is independent of Razer.
