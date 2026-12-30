# How ViperBar works

The app and CLI are separate SwiftPM executables. They share the same synchronous reader. Each sample opens a short-lived connection, reads two values and releases all USB objects. The app runs this work on a utility task. Rendering and preferences stay on the main actor.

## USB boundary

| Connection | Vendor | Product | Interface |
| --- | --- | --- | --- |
| USB cable | 1532 | 00E5 | 3 |
| HyperSpeed receiver | 1532 | 00E6 | 3 |

Identifiers are hexadecimal. [ViperDevice](../Sources/ViperCore/Device.swift) uses an IOKit property match and tries the cable first. This tool reports one mouse. It does not collect serial numbers or inspect pointer or keyboard events.

[USBTransport](../Sources/USBTransport/USBTransport.c) bridges IOKit’s C plug-in interface. A HID Set_Report carries the query and a Get_Report returns the result. These transfers do not claim the mouse exclusively or configure it. Each transfer has a 500 ms completion timeout. A worker waits 60 ms between request and response to allow the radio to settle.

[Report.swift](../Sources/ViperCore/Report.swift) defines two 90-byte queries, battery level (07/80) and charging (07/84). Replies must match the transaction, command, status, payload length and checksum. The decoder retries a busy report once and interprets a link timeout separately. It rounds the device’s 0–255 reading to a percentage. Failed power reads preserve a valid level and disable alert decisions for that sample.

## Scheduling

1. [USBObserver](../Sources/ViperCore/USBObserver.swift) arms arrival and termination notifications for each supported ID. The initial enumeration is drained before the first read.
2. [Monitor](../Sources/ViperBar/Monitor.swift) invalidates any stale reading on a USB change and gives the hardware one second to settle. A new USB event restarts that delay.
3. [ReadGate](../Sources/ViperCore/Policy.swift) permits one in-flight request. It discards results from before a switch or sleep. Multiple pending changes require at most one replacement read.
4. After a successful sample, a one-shot timer uses the selected interval and 15% [timer tolerance](https://developer.apple.com/documentation/foundation/timer/tolerance). No timer is armed after a disconnected result. A failed query with hardware still attached retries after 1, 5, 15 and then 30 minutes. Low Power Mode doubles these intervals.
5. Sleep, display power and user-session transitions are tracked separately. Automatic reads resume after the last pause ends. The menu uses a cached timestamp and has no periodic redraw.

The alert latch survives app restarts in UserDefaults. The user can opt into [Open at login](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) or local notifications. ViperBar registers no background helper.

## Scope of verification

The cable and receiver were tested on an Apple Silicon Mac. Both CLI slices were exercised there, including Intel under Rosetta. CI builds the two executables and verifies the extracted archives on Intel and Apple Silicon runners without a physical mouse. Unit tests cover the protocol, battery conversion, scheduling, alert hysteresis, stale results and menu click handling. Actual wakeups, Gatekeeper, login approval and notification delivery depend on the host. See the [manual checklist](../CONTRIBUTING.md).
