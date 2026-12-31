# Changelog

## Unreleased

- Switch new ViperBar builds to GPL-3.0-only and include their matching source. Previously distributed MIT copies keep their original terms.

- Preview a standalone Linux battery CLI for x86-64 and ARM64, including a SteamOS Desktop Mode test guide. Physical Linux testing is still needed.
- Share device selection and test HID feature framing independently of the operating system.
- Register each mouse once for USB discovery, battery reads and display in the app and CLI.
- Add a driver interface, scripted fixtures, a model request form and a guide for hardware testers.

## 1.0.0

- Show Viper V4 Pro battery and charging status in the macOS menu bar or a one-shot CLI with JSON output.
- Read the USB cable and HyperSpeed receiver directly using IOKit.
- Customize shell color, grip tapes, percentage display, refresh intervals, optional low battery alerts and login behavior.
- Pause automatic reads during sleep, follow USB changes and slow down retries for an unavailable mouse.
- Supply separate Universal 2 app and CLI downloads for Apple Silicon and Intel.
