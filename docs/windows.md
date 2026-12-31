# ViperBar for Windows · preview

Check the Viper V4 Pro from the system tray or PowerShell. Use the same folder for both. The preview is unsigned. No installer, service, driver, Synapse or separate Swift installation is required.

## Download and run

1. Sign in to GitHub. Open [Windows preview builds](https://github.com/kaonis/viperbar/actions/workflows/windows.yml?query=branch%3Amain) and choose a successful **main** run. Download **ViperBar-windows-x64-preview** for Intel or AMD, or **ViperBar-windows-arm64-preview** for Windows on Arm. Check **Settings → System → About → System type** if unsure. Artifacts expire after 14 days.
2. Extract GitHub’s outer ZIP. In that folder, open PowerShell and run the following. Stop if the hash differs. A checksum checks the download against the included file. It does not authenticate the publisher.

```powershell
$hash, $name = (Get-Content .\SHA256SUMS -Raw).Trim() -split '\s+', 2
if ((Get-FileHash -LiteralPath $name).Hash -ne $hash) { throw 'Checksum mismatch' }
Expand-Archive -LiteralPath $name -DestinationPath .\ViperBar
Set-Location .\ViperBar
.\viper-battery.exe --json
.\ViperBar.exe
```

3. Keep the DLLs beside the two programs. Check the hidden icons under **^**. Click the mouse or press **Win+B**, use the arrow keys and press Enter. The menu shows the last level, connection, charging state and local check time. Click again, click outside or press Escape to dismiss. **Refresh Now** requests a reading. [CLI options and exit codes](https://github.com/kaonis/viperbar/blob/main/docs/cli.md)

## Make it yours

In **Settings**, choose a black or white shell and grip tapes. **Start at sign-in** and **Low battery alerts** start off. Pick a threshold from 10% to 30%. Charging or recovering five points above it rearms the alert. Windows notification settings can silence alerts.

Checks default to 10 minutes on battery or full, 3 while charging. The 5 and 30 minute options use 2 and 5 minutes while charging. Energy saver doubles intervals. The tray pauses on sleep, display off or session lock. With the receiver still present, failed checks retry after 1, 5, 15 and then 30 minutes. With both endpoints gone, polling stops. Switching back schedules a check after a second of quiet.

## Troubleshooting and removal

- **No reading?** Check USB routing and use a data cable. Wake the mouse and choose **Refresh Now**. The cable wins if both links work. An unknown charge state keeps a valid level.
- **Busy or access denied?** Retry after a moment. Test a direct USB port as a regular user. Leave drivers, Synapse and security settings alone.
- **Blocked or missing a DLL?** Check the architecture and extract the complete verified ZIP. If your PC blocks unsigned software, use a local build or ask your administrator.
- **Remove or move** — Turn off **Start at sign-in**, choose **Exit**, then delete or move the folder. Preferences are stored under `HKEY_CURRENT_USER\Software\ViperBar`. Remove that key only if you want to reset them. The optional login value is `ViperBar` in the current user's Windows Run key.

## Test matrix

| Check | Evidence |
| --- | --- |
| Cable and HyperSpeed separately | Physical x64 PC, wired charging and wireless on battery. Both had USB parent MI_03 and a 91-byte unnumbered feature buffer. CLI and Synapse Web both showed 62% on HyperSpeed. |
| Both visible at once | Simulated wired priority and receiver fallback. Simultaneous enumeration still needs a hardware check. |
| Receiver without an active link | Observed a wake prompt during switching. Deliberate mouse sleep and wake still need confirmation. |
| USB switch to another computer and back | Physical disconnect returned CLI exit 2 with empty stdout. Tray text changed from 62% to a connection prompt and back to 62% with a new timestamp. One check per transition. |
| Second click, Escape and outside click | User tested tray dismissal on x64. Keyboard navigation and a real Explorer restart need a manual check. |
| Suspend, resume, session changes, stale reads | Automated events and Swift tests. Physical PC sleep and wake remain open. |
| ARM64 | Native CI and package checks only. Physical mouse testing remains open. |

For a [hardware report](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml), include the build's `REVISION`, Windows version, architecture, connection and CLI result. Leave out usernames, serial numbers, device paths and unrelated logs.

## Build from source

Use [Swift for Windows](https://www.swift.org/install/windows/) with the matching Visual Studio C++ tools, Windows SDK and PowerShell 7. CI uses Swift 6.4.4. From the repository root, run `./scripts/test-windows.ps1` and `./scripts/package-windows.ps1`. The latter downloads pinned runtime notices and writes an archive and SHA-256 file under `dist/windows-<arch>`. On a fresh Windows host with no supported mouse attached, run `./scripts/verify-windows.ps1 <artifact-directory>` to test the extracted package with a system-only PATH.

[Back to ViperBar](https://github.com/kaonis/viperbar)
