# Code signing policy

**Windows v1.1.0-beta.1 is unsigned.** ViperBar is seeking support from the [SignPath Foundation](https://signpath.org/). Signing is not active. The published beta and ordinary Actions previews have no ViperBar Authenticode signature.

For future Windows releases approved and signed through the Foundation, the attribution will be “Free code signing provided by [SignPath.io](https://signpath.io/), certificate by [SignPath Foundation](https://signpath.org/)”. The Foundation will appear as the publisher. A future signature does not apply to earlier downloads.

Check the release notes for each version, then compare the downloaded file with its SHA256SUMS entry. This detects a file mismatch. It does not identify a publisher. For signed builds, also check **Properties → Digital Signatures** for a valid publisher and timestamp.

## Responsibilities

ViperBar is maintained independently. The following roles are assigned to the same maintainer.

| Role | Maintainer | Responsibility |
| --- | --- | --- |
| Author and committer | [@kaonis](https://github.com/kaonis) | Maintain source, dependencies, packaging and workflows. |
| Reviewer | [@kaonis](https://github.com/kaonis) | Review external contributions, including changes to scripts and CI, before merging. |
| Signing approver | [@kaonis](https://github.com/kaonis) | Check the revision, build origin, test results and files before manually approving each signing request. |

All participants with these roles must use MFA on GitHub and SignPath before signing is enabled. No signing credentials belong in the repository or in pull request builds.

## Release scope

Only ViperBar-owned executables built from the [public repository](https://github.com/kaonis/viperbar) on GitHub-hosted runners are candidates for signing. The Windows application, CLI and per-user Setup must share a product name and version. Bundled third-party files keep their own licenses and any existing signatures. Never submit them to be signed as ViperBar.

Signed releases must pass the [Windows package checks](windows.md#test-matrix) and signature verification on both supported architectures. Publish checksums computed after signing and matching source. Report suspected problems with a link to the release, file name and SHA-256 through [GitHub issues](https://github.com/kaonis/viperbar/issues). Omit personal data and device identifiers.

## Privacy policy

ViperBar and its command-line tool read your mouse battery locally. They work without an account. They do not record mouse or keyboard input, collect usage analytics, or send device identifiers or readings to the developer, advertisers or other servers.

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

### Mac and Linux

The Mac menu bar app uses IOKit. The Linux tray uses sysfs, udev and the matching hidraw interface. Both watch for USB and desktop power events to decide when to check the mouse. Neither keeps a history of readings.

Appearance, the refresh interval and alert preferences stay in your Mac user defaults or your [Linux settings file](linux.md#setup-and-removal). A saved flag prevents repeat alerts. Your desktop may keep delivered notifications. You can turn off alerts and login startup in **Settings**. On Linux, enabling a launcher or login entry saves the path to the app in a per-user desktop file. Choose **Quit ViperBar** to stop monitoring.

### What the Windows app accesses

- **Finding your mouse.** Windows supplies device interface paths and USB device identifiers when ViperBar checks connected devices. These can distinguish individual devices. ViperBar uses them in memory to match the vendor, model and interface and open the supported mouse or receiver. It does not log the paths, save a device list or include these identifiers in command output.
- **Showing the battery.** ViperBar requests the battery level and charging state. The tray displays the latest reading, connection type and check time. The command-line tool writes its result to your terminal. Neither keeps a history. If you enable alerts, Windows receives the low battery notification for display and may retain it in Notification Center.
- **Scheduling checks.** The app uses Windows device changes, display and power state, and session events such as lock and unlock to pause or resume checks. These events are not logged.

### Storage and controls

The Windows app saves appearance, refresh interval, alert preferences and a flag to avoid duplicate alerts in the current user's registry settings. Windows controls access through your user profile. The Microsoft Store edition uses a Windows startup task if you enable it. Your own Windows backup settings may apply.

Open the tray panel to inspect the reading and **Settings** to review or change preferences and turn alerts off. Use **Startup apps** in Windows to manage sign-in for the Store edition. Choose **Exit** to stop monitoring and release the in-memory reading. You can dismiss notifications in Windows. To clear Store app data, use **Reset** in the app's advanced options if available, or uninstall the Store app. For other Windows downloads, see the [removal instructions](windows.md).

### Links and support

Opening a project or support link is optional. Your browser contacts the selected website, which can receive ordinary web request information such as your IP address. ViperBar does not attach battery data or device identifiers to links. See the privacy policies for [GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) and, for downloads that offer donations, [Ko-fi](https://ko-fi.com/privacy). Donations are optional and unlock no features.

For questions about this policy, contact the maintainer through [ViperBar issues](https://github.com/kaonis/viperbar/issues). Issues are public. Keep personal information, serial numbers and device paths out of reports.
