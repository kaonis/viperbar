# Contributing to ViperBar

Have another mouse? [Request a model or volunteer to test](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml). To contribute code, start with [Add a mouse](docs/adding-a-mouse.md).

Use a branch and open a pull request. Include a short description of the behavior and how you tested it. If you have no mouse, the unit tests and packaging checks still work. On macOS run the following commands.

```sh
swift test
./scripts/build.sh
./scripts/verify.sh
```

On Linux, run `./scripts/test-linux.sh` to cover Swift, sysfs fixtures and the C hidraw bridge. Build the Qt shell with `./scripts/build-linux-tray.sh --tests`. Run `./scripts/test-linux-tray.sh` in an isolated Linux test environment with no USB devices. See the [Linux guide](docs/linux.md#build-and-test) for build dependencies and the [hardware checklist](docs/linux.md#help-verify-hardware).

Keep USB parsing independent of AppKit and add fixtures for new response shapes. Keep hardware reads off the main actor. For changes to scheduling, explain the effect on idle wakeups and show what happens when the device is absent. New hardware IDs need evidence for both the protocol and the interface.

## Keep the README useful

When behavior, downloads or platform support change, update the README in the same PR. Keep it short, friendly and easy to skim. Write like you’re helping a teammate before a match. Link to the [Mac guide](docs/mac.md), [CLI reference](docs/cli.md) and [Linux preview](docs/linux.md) for details. Label previews and distinguish hardware tests from simulations.

## macOS manual checklist

- Compare the CLI and menu while charging over USB and while using the HyperSpeed receiver.
- Switch USB away and back. Check that offline state replaces the old level and the first fresh reading restores it.
- Power the mouse off with its receiver attached. Verify that link loss cannot become a low battery alert.
- Open the menu. Dismiss it by clicking the icon again, clicking elsewhere and pressing Escape. Reopen it after each dismissal.
- Change the shell, grip tapes and percentage. Close Settings with ⌘W and the close button, reopen it and confirm the app is still running.
- Test all three menu bar styles. With only the percentage showing, unplug the mouse and check that the offline icon takes its place. Reopen About, check the project links and reveal the bundled source in Finder.
- Let a full interval elapse, then compare the displayed time and percentage. Check idle CPU time and idle wakeups in Activity Monitor with the menu closed.
- Check display sleep, wake, session switching, opting in and out of login items, and notification permission denial on a test account.

Report issues with the build version, operating system, CPU architecture and connection type. A CLI error or the four fields from `viper-battery --json` are usually enough. Omit serial numbers, credentials and unrelated USB logs.

## Release checklist

Follow the [code signing policy](docs/code-signing.md) and [Windows signing checklist](packaging/windows/signpath/README.md). Link the policy from Windows release notes and state whether the published files are signed.

Contributions to ViperBar are under GPL-3.0-only. Preserve third-party notices. Build distribution packages from a clean Git checkout so the bundled `ViperBar-source.zip` matches the binaries. The archive is generated from HEAD. To repackage from an extracted source archive, initialize Git and commit the source tree first.

Update `Sources/ViperCore/Version.swift` and the changelog. Run the tests and both scripts on the reviewed commit. Verify the app bundle and executable locally. Tag the merged commit, attach both ZIPs and `SHA256SUMS` to one release, and verify fresh downloads against the checksums. State the signing and notarization status in the release notes.

The Linux workflow publishes temporary test artifacts from main. Only promote verified desktop and CLI pairs from the same commit, with matching source and checksums. Label Linux builds as previews pending wired and wireless testing on Linux and SteamOS.
