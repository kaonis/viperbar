# Bring your mouse to ViperBar

You can help even if you have never written Swift. [Tell us which mouse you have](https://github.com/kaonis/viperbar/issues/new?template=mouse.yml) or [volunteer for a hardware test](https://github.com/kaonis/viperbar/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22mouse%20support%22).

## Start with the hardware

1. Open **System Information → USB** on your Mac or check the matching `lsusb` entry on Linux. Select the mouse, then its receiver if available.
2. Record the vendor ID and product ID for each connection separately. Include the exact generation and receiver type. Leave out serial numbers, location IDs, full system reports and unrelated devices.
3. Identify an independent battery reading to compare with ViperBar. Mention whether you can test charging, unplugging and reconnecting.

An ID identifies a USB product. It does not prove which command reads its battery. Cite vendor documentation or a compatible open-source implementation and include a sanitized response fixture. If several models share a receiver ID, open a design issue before adding it. The catalog skips ambiguous IDs rather than choosing an arbitrary driver.

## Add a model

The built-in transport covers USB cables and USB wireless receivers. A Bluetooth-only mouse needs a separate transport and connection observer. Discuss those changes first.

| Layer | Responsibility |
| --- | --- |
| [Catalog](../Sources/ViperCore/MouseCatalog.swift) | Identity, transport metadata, driver contracts, connection priority |
| [Models](../Sources/ViperCore/Models) | One profile per verified mouse, one endpoint per connection |
| [Drivers](../Sources/ViperCore/Drivers) | Build and validate battery queries, handle device-specific states |
| [USB discovery](../Sources/ViperCore/Device.swift) | Try matched endpoints in order and fall back if an attempt fails |
| [Transport](../Sources/ViperCore/Transports) | Match known IDs, scope access to the selected interface and close it after a sample |
| [Fixtures](../Tests/ViperCoreTests/CatalogTests.swift) | Scripted channel, catalog checks and a test-only device using an independent protocol |

### If the existing driver matches

Copy [ViperV4Pro.swift](../Sources/ViperCore/Models/ViperV4Pro.swift) into a file for the new model. Change the stable ID, brand and display name. Replace each endpoint with its verified vendor, product, connection, label, interface and transaction ID. Omit untested endpoints. Register the profile in `MouseCatalog.profiles`.

Only reuse `RazerBattery` if the device uses the same feature report format, command IDs, checksum, statuses and level scale. A different transaction byte alone is already configurable. The catalog drives both reads and USB notifications. The app and CLI use the identity returned by the reader.

On Linux, verify the hidraw interface separately. If a device needs access rules, narrow the [optional rule](../packaging/linux/70-viperbar.rules) to verified vendor, product and interface combinations. Keep the HID report-ID prefix out of protocol fixtures. The [channel](../Sources/ViperCore/Transports/HIDFeatureChannel.swift) adds and checks it where required.

### If the protocol is different

Implement `BatteryDriver` in a new file under `Drivers/`. [Meter in the catalog tests](../Tests/ViperCoreTests/CatalogTests.swift) demonstrates a one-byte, input-only report. It is intentionally absent from the production catalog.

- Use the supplied `FeatureChannel` with the device's report ID and response length. Pass `nil` for a Get_Report without a preceding query.
- Keep exchanges synchronous and bounded. The shared channel accepts up to 1,024 bytes in either direction and up to 500 ms between request and reply.
- Send only the documented battery queries to a matched device. Keep input capture, configuration changes, firmware updates, timers and UI code out of the driver.
- Check every response length before indexing and validate its layout. Normalize level to 0–255. Return `nil` for unknown charging state, and throw `ReadError.linkDown` for a sleeping or missing mouse.
- Keep the transport within the read call. The app schedules all reads and releases the connection between checks.

## Test and submit

Add a scripted success fixture and cover malformed, busy, offline and partial responses relevant to the device. Exercise every claimed connection. Confirm the cable wins if both paths are attached, and that unplugging never leaves an old percentage on screen. Compare real samples at more than one level if possible.

Run `swift test` first. The [contribution checklist](../CONTRIBUTING.md) covers packaging and energy checks. Update the supported-model table with the connections actually tested and link the hardware issue in the pull request. Keep synthetic fixtures out of the supported list.
