# How ViperBar works

The desktop apps and CLI share one Swift reader. Each sample opens a short-lived connection, reads two values and releases all USB objects. The Mac app runs this work on a utility task. The Windows and Linux tray apps use a worker thread and return the result to the UI thread. The CLI reads once and exits.

## Adding another mouse

[MouseCatalog](../Sources/ViperCore/MouseCatalog.swift) is the single list of supported profiles. A profile identifies the model and lists its endpoints. Each endpoint selects a USB interface, connection label and battery driver. Plug detection and reads use the same catalog. Cable connections take priority, then registry order. Duplicate USB IDs are skipped and fail the catalog test.

Each driver receives a feature channel, never a menu or timer. [Adding a mouse](adding-a-mouse.md) walks through reusing a protocol and writing one from fixtures. The existing four-field CLI JSON stays compatible across profiles. Display names, connection labels and alert state follow the selected model.

## USB boundary

| Connection | Vendor | Product | Interface |
| --- | --- | --- | --- |
| USB cable | 1532 | 00E5 | 3 |
| HyperSpeed receiver | 1532 | 00E6 | 3 |

Identifiers are hexadecimal. [MouseDevice](../Sources/ViperCore/Device.swift) tries the cable first, then other eligible devices if discovery, opening or the query fails. The platform implements `USBDiscovery` to return only matching devices and open one scoped `FeatureChannel` at a time. This tool reports one mouse. It does not collect serial numbers or inspect pointer or keyboard events.

### macOS

[MacUSB](../Sources/ViperCore/Transports/MacUSB.swift) matches IOKit services by USB ID. [USBTransport](../Sources/USBTransport/USBTransport.c) bridges IOKit’s C plug-in interface. A HID Set_Report carries the query and a Get_Report returns the result. The request specifies the report ID in the USB control transfer and the interface in `wIndex`. These transfers do not claim the mouse exclusively or configure it. Each transfer has a 500 ms completion timeout.

### Linux and SteamOS

The [Qt shell](../Sources/LinuxShell/Desktop.cpp) runs the same [Swift controller](../Sources/ViperTray/main.swift) and [monitor](../Sources/ViperCore/TrayMonitor.swift) as Windows. The [C interface](../Sources/TrayAPI/TrayAPI.h) passes UI events and the requested one-shot delay. The shell uses [QSystemTrayIcon](https://doc.qt.io/qt-6/qsystemtrayicon.html) with a standard context menu, a cached battery panel and a window fallback. A second launch contacts the existing session-bus owner. No periodic helper process runs.

[Desktop events](../Sources/LinuxShell/Events.cpp) watch hidraw via a socket notifier. The Swift catalog supplies the supported IDs and interfaces. A startup snapshot lets us recognize removal after the USB parent is gone. One second of quiet after a change triggers a fresh reading. The worker holds a nonblocking advisory lock on its descriptor for the whole sample so a concurrent ViperBar CLI invocation cannot consume a tray reply.

The shell listens for [logind](https://www.freedesktop.org/software/systemd/man/latest/org.freedesktop.login1.html) sleep, session and lock events, the desktop screensaver and [power profile changes](https://upower.pages.freedesktop.org/power-profiles-daemon/gdbus-org.freedesktop.UPower.PowerProfiles.html). The available signals depend on the desktop. Each pause source must clear before monitoring resumes. The manual power saver and the system setting share one flag.

[LinuxUSB](../Sources/ViperCore/Transports/LinuxUSB.swift) takes one snapshot under `/sys/class/hidraw`. It resolves sysfs links, walks to the USB interface, and matches the interface number and USB IDs. [HIDRaw.c](../Sources/USBTransport/HIDRaw.c) checks the opened character device's major and minor numbers and verifies the USB bus and IDs through `HIDIOCGRAWINFO`. A second identity check catches reused paths before the first feature request. No kernel driver is detached. Linux controls the synchronous ioctl timeout.

[HIDFeatureChannel](../Sources/ViperCore/Transports/HIDFeatureChannel.swift) adapts feature APIs with an explicit report-ID byte. The USB hidraw buffer for this model is 91 bytes. Byte zero holds the zero report ID. The remaining 90 bytes are the driver payload. The [Linux usbhid driver](https://github.com/torvalds/linux/blob/master/drivers/hid/usbhid/hid-core.c) counts the ID in the return length on both transfers. Reject a short read, a short write or a changed report ID. Other ports with the same framing can implement `HIDDevice` and reuse [the tests](../Tests/ViperCoreTests/HIDFeatureTests.swift).

### Windows

[WindowsUSB](../Sources/ViperCore/Transports/WindowsUSB.swift) reuses the same channel and catalog. The [Win32 bridge](../Sources/WindowsHID/WindowsHID.c) enumerates present HID interfaces with SetupAPI. The USB parent instance, open handle attributes, top-level collection and unnumbered feature value must agree. The measured feature-only Consumer Control collection has usage 000C/0001 and a single FF00/0002 value of 90 eight-bit elements. Both devices accepted shared opens with desired access zero. A successful HidD Boolean maps to 91 only under this contract.

A thread owns the named mutex across both queries, including delays and retries. The caller waits up to 3.5 seconds including at most one second for the mutex. After a timeout, cancellation is advisory. The worker retains its sample, buffers, mutex and handle through completion. Later opens cannot interleave with a stalled sample.

The Windows tray uses a hidden top-level window for HID interface announcements, power, session and Explorer messages. A path hint only triggers a fresh scan. [TrayMonitor](../Sources/ViperCore/TrayMonitor.swift) invalidates stale samples and resets a one-second settling timer. It shares the Mac refresh, read and alert policies. Menu opening uses the cached result. See the [Windows test matrix](windows.md#test-matrix).

### Shared protocol

[RazerBattery.swift](../Sources/ViperCore/Drivers/RazerBattery.swift) defines two 90-byte queries, battery level (07/80) and charging (07/84). A worker waits 60 ms after each request to allow the radio to settle. Replies must match the transaction, command, status, payload length and checksum. The decoder retries a busy report once and interprets a link timeout separately. It rounds the device’s 0–255 reading to a percentage. Failed power reads preserve a valid level and disable alert decisions for that sample.

## macOS scheduling

1. [USBObserver](../Sources/ViperCore/USBObserver.swift) arms arrival and termination notifications for each supported ID. The initial enumeration is drained before the first read.
2. [Monitor](../Sources/ViperBar/Monitor.swift) invalidates any stale reading on a USB change and gives the hardware one second to settle. A new USB event restarts that delay.
3. [ReadGate](../Sources/ViperCore/Policy.swift) permits one in-flight request. It discards results from before a switch or sleep. Multiple pending changes require at most one replacement read.
4. After a successful sample, a one-shot timer uses the selected interval and 15% [timer tolerance](https://developer.apple.com/documentation/foundation/timer/tolerance). No timer is armed after a disconnected result. A failed query with hardware still attached retries after 1, 5, 15 and then 30 minutes. Low Power Mode doubles these intervals.
5. Sleep, display power and user-session transitions are tracked separately. Automatic reads resume after the last pause ends. The menu uses a cached timestamp and has no periodic redraw.

The per-model alert latch survives app restarts in UserDefaults. The user can opt into [Open at login](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) or local notifications. ViperBar registers no background helper.

## Scope of verification

The cable and receiver were tested on an Apple Silicon Mac. Both CLI slices were exercised there, including Intel under Rosetta. CI builds the two executables and verifies the extracted archives on Intel and Apple Silicon runners without a physical mouse. Unit tests cover the protocol, battery conversion, scheduling, alert hysteresis, stale results and menu click handling. Actual wakeups, Gatekeeper, login approval and notification delivery depend on the host. See the [manual checklist](../CONTRIBUTING.md).

The x86-64 and ARM64 jobs test the Linux ioctl adapter and run the packaged CLI as an unprivileged user. [Qt tests](../Tests/LinuxShellTests/DesktopTests.cpp) cover the panel, shortcuts, settings, alerts and events. A [test tray host](../Tests/LinuxShellTests/tray_host.py) runs the extracted app on private X11 and Wayland displays. Separate test builds of the [CLI](../Tests/USBTransportTests/static-cli.sh) and [tray](../scripts/test-linux-tray.sh) use a simulated mouse to check charging, USB switching and unplugging. Only the original binaries ship. The [real-device checklist](linux.md#help-verify-hardware) is still open.
