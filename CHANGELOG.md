# Changelog

## Unreleased

- Preview a standalone Linux battery CLI for x86-64 and ARM64, including a SteamOS Desktop Mode test guide. Physical Linux testing is still needed.
- Share device selection and test HID feature framing independently of the operating system.
- Register each mouse once for USB discovery, battery reads and display in the app and CLI.
- Add a driver interface, scripted fixtures, a model request form and a guide for hardware testers.

## 1.1.0 · macOS

- Choose the mouse, percentage or both in the menu bar. A missing reading always shows the mouse. Existing display preferences carry over.
- Open About for GitHub Sponsors, Ko-fi, issues, privacy and the included source and license.
- Skip redundant menu bar redraws when the status hasn't changed. Distribute the app and CLI with matching source under GPL-3.0-only.

## 1.1.0-beta.1 · Windows

- Check your Viper V4 Pro from the Windows tray or PowerShell over wired USB or HyperSpeed.
- Pick a mouse or battery number for the tray. Open the panel with either mouse button.
- Choose per-user setup with optional sign-in or a portable ZIP for x64 and ARM64.
- Include matching source under GPL-3.0-only. Previously distributed MIT copies keep their original terms.

## 1.0.0

- Show Viper V4 Pro battery and charging status in the macOS menu bar or a one-shot CLI with JSON output.
- Read the USB cable and HyperSpeed receiver directly using IOKit.
- Customize shell color, grip tapes, percentage display, refresh intervals, optional low battery alerts and login behavior.
- Pause automatic reads during sleep, follow USB changes and slow down retries for an unavailable mouse.
- Supply separate Universal 2 app and CLI downloads for Apple Silicon and Intel.
