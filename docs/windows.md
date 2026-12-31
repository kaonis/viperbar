# ViperBar for Windows · 1.1.0-beta.1

Check the Viper V4 Pro from the system tray or PowerShell. Both downloads include the Swift runtime. No service, driver, Synapse or GitHub account required.

## Download and run

Choose your processor under **Settings → System → About → System type**.

| Windows PC | Per-user installer | Portable ZIP |
| --- | --- | --- |
| Intel or AMD (x64) | [Download Setup ↓](https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-Setup-x64-1.1.0-beta.1.exe) | [Download ZIP ↓](https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-windows-x64-1.1.0-beta.1.zip) |
| Windows on Arm (ARM64) | [Download Setup ↓](https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-Setup-arm64-1.1.0-beta.1.exe) | [Download ZIP ↓](https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/ViperBar-windows-arm64-1.1.0-beta.1.zip) |

This beta is unsigned. Windows may show a SmartScreen warning. We are applying to the SignPath Foundation for future releases. See our [Code signing policy](https://github.com/kaonis/viperbar/blob/main/docs/code-signing.md).

Compare the SHA-256 from PowerShell with the entry for your file in [SHA256SUMS](https://github.com/kaonis/viperbar/releases/download/v1.1.0-beta.1/SHA256SUMS). Stop if they differ. The checksum verifies file integrity, not the publisher's identity.

```powershell
# In the download folder, substitute your file name if you chose ARM64 or the ZIP.
Get-FileHash -Algorithm SHA256 .\ViperBar-Setup-x64-1.1.0-beta.1.exe
```

[All beta files and release notes](https://github.com/kaonis/viperbar/releases/tag/v1.1.0-beta.1) are public. Only the separate [development builds on GitHub Actions](https://github.com/kaonis/viperbar/actions/workflows/windows.yml?query=branch%3Amain) require sign-in and expire after 14 days.

### Setup

Exit any running copy first. If you used a portable copy, turn off its **Start at sign-in** before exiting. To update an installed preview, uninstall the old one first. Double-click the downloaded installer.

Setup puts both programs in `%LOCALAPPDATA%\Programs\ViperBar` and adds **ViperBar** to Start. Choose **Start ViperBar at sign-in** if you want it to open automatically. The optional GitHub Sponsors and Ko-fi links on the last page open only when clicked.

### Portable

Extract the complete ZIP into its own folder. Open PowerShell there to check your battery or launch the tray app.

```powershell
.\viper-battery.exe --json
.\ViperBar.exe
```

Keep the DLLs beside the two programs. [CLI options and exit codes](https://github.com/kaonis/viperbar/blob/main/docs/cli.md)

## Make it yours

Check the hidden icons under **^**. Click the mouse or press **Win+B**, use the arrow keys and press Enter. The panel shows the last level, connection, charging state and local check time. Click again, click outside or press Escape to dismiss. **Refresh Now** or F5 requests a reading.

![Windows panel and Settings with sign-in enabled, plus the two tray options at three sizes](windows-panel.png)

The tray shows the Viper by default. In **Settings**, choose **Show number instead of mouse** for digits in the same slot. The tooltip and panel include the percent sign. When a reading is unavailable, the mouse replaces the number.

Left-click and right-click open the same panel. Use Tab or the arrow keys to move, Enter or Space to select and Backspace to return. The classic menu opens automatically in high contrast or when the panel cannot fit on screen.

**About** shows the version and license. **View on GitHub**, **GitHub Sponsors** and **Ko-fi** open in your default browser only when selected. Both packages include the matching source in `ViperBar-source.zip`.

In **Settings**, choose a black or white shell and grip tapes. **Start at sign-in** and **Low battery alerts** are opt-in. Pick a threshold from 10% to 30%. Charging or recovering five points above it rearms the alert. Windows notification settings can silence alerts.

Checks default to 10 minutes on battery or full, 3 while charging. The 5 and 30 minute options use 2 and 5 minutes while charging. Energy saver doubles intervals. The tray pauses on sleep, display off or session lock. With the receiver still present, failed checks retry after 1, 5, 15 and then 30 minutes. With both endpoints gone, polling stops. Switching back schedules a check after a second of quiet.

## Troubleshooting and removal

- **No reading?** Check USB routing and use a data cable. Wake the mouse and choose **Refresh Now**. The cable wins if both links work. An unknown charge state keeps a valid level.
- **Busy or access denied?** Retry after a moment. Test a direct USB port as a regular user. Leave drivers, Synapse and security settings alone.
- **Blocked or missing a DLL?** Check the architecture and extract the complete verified ZIP. If your PC blocks unsigned software, use a local build or ask your administrator.
- **Installed with Setup?** Choose **Exit**, then **Settings → Apps → Installed apps → ViperBar (Windows preview) → Uninstall**. This removes its Start shortcut and matching sign-in entry. Preferences and unrelated files stay in place.
- **Portable copy?** Turn off **Start at sign-in**, choose **Exit**, then delete or move the folder. Either version stores preferences under `HKEY_CURRENT_USER\Software\ViperBar`. Remove that key only if you want to reset them.

## Test matrix

| Check | Evidence |
| --- | --- |
| Cable and HyperSpeed separately | Physical x64 PC, wired charging and wireless on battery. Both had USB parent MI_03 and a 91-byte unnumbered feature buffer. CLI and Synapse Web both showed 62% on HyperSpeed. |
| Both visible at once | Simulated wired priority and receiver fallback. Simultaneous enumeration still needs a hardware check. |
| Receiver without an active link | Observed a wake prompt during switching. Deliberate mouse sleep and wake still need confirmation. |
| USB switch to another computer and back | Physical disconnect returned CLI exit 2 with empty stdout. Tray text changed from 62% to a connection prompt and back to 62% with a new timestamp. One check per transition. |
| Tray controls | Manual x64 checks of the classic menu. Automated panel tests cover cached data, Settings, About, Backspace, Escape, second click and simulated loss of focus. Full keyboard navigation and a real Explorer restart still need a manual check. |
| Suspend, resume, session changes, stale reads | Automated events and Swift tests. Physical PC sleep and wake remain open. |
| ARM64 | Native CI and package checks only. Physical mouse testing remains open. |

For a [hardware report](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml), include the build's `REVISION`, Windows version, architecture, connection and CLI result. Leave out usernames, serial numbers, device paths and unrelated logs.

## Microsoft Store

The Store build is in testing. For now, use the GitHub downloads above. The Store edition uses **Settings → Manage startup in Windows**. Launch the app once, then switch ViperBar on in **Startup apps** if you want it to start at sign-in. Its **About** panel links to the repository, privacy policy and issue tracker. The GitHub builds keep the optional support links.

The MSIX targets Windows 10 version 2004 or later and Windows 11 on x64 and ARM64. It includes the tray app and the `viper-battery.exe` command alias. See [Store packaging and validation](https://github.com/kaonis/viperbar/tree/main/packaging/windows/store) for build instructions.

## Build from source

Use [Swift for Windows](https://www.swift.org/install/windows/) with the matching Visual Studio C++ tools, Windows SDK and PowerShell 7. CI uses Swift 6.4.4. From the repository root, run `./scripts/test-windows.ps1` and `./scripts/package-windows.ps1`. Packaging checks the pinned runtime notices and [NSIS](https://nsis.sourceforge.io/Download) 3.13 archive and writes the installer, ZIP and their SHA-256 files under `dist/windows-<arch>`.

On a fresh Windows host with no supported mouse attached, run `./scripts/verify-windows.ps1 <artifact-directory>` to test the extracted package with a system-only PATH. Disposable CI runners also exercise both installer choices, compare every installed payload file with the ZIP and check removal.

[Back to ViperBar](https://github.com/kaonis/viperbar)
