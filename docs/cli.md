# Read a mouse battery from Terminal

On Windows, [get the preview](windows.md) and keep the DLLs beside the executable. Run `.\viper-battery.exe --json` in PowerShell. The options and exit codes below apply on all platforms.

[Download the macOS CLI](https://github.com/kaonis/viperbar/releases/download/macos-v1.1.0/viper-battery-universal.zip) or [try the Linux and SteamOS preview](linux.md). Extract the archive and run `./viper-battery` in the extracted folder. The CLI works on its own. You can move the executable to a directory on your `PATH`.

```console
$ ./viper-battery
Razer Viper V4 Pro  39%  (100/255)  Not charging  ·  wireless

$ ./viper-battery --json
{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}
```

The CLI reads once and exits. `charging` is `null` if only the battery query succeeded. Errors go to stderr, leaving stdout empty for scripts.

| Exit | Meaning |
| ---: | --- |
| 0 | Reading, help or version printed |
| 1 | Mouse asleep, busy, unavailable, access denied or invalid response |
| 2 | Neither a cable nor a receiver detected |
| 64 | Unsupported arguments or unreadable command line |

`rawLevel` ranges from 0 to 255. `percent` is rounded to the nearest integer. `connection` is `wired` or `wireless`. A working cable takes priority over a receiver.

Use `./viper-battery --help` or `-h` for help and `./viper-battery --version` for the version. These commands skip USB discovery.

[Verify a Mac download](mac.md#verify-a-download) · [Linux device access](linux.md#if-usb-access-is-denied) · [Back to ViperBar](../README.md)
