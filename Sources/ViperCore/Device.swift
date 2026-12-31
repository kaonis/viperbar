/// Discovery must filter by endpoint before opening a device. Each channel lives for one sample.
protocol USBDiscovery {
    associatedtype Device
    func devices(for endpoint: USBEndpoint) throws(ReadError) -> [Device]
    func open(_ device: Device, for endpoint: USBEndpoint) throws(ReadError) -> any FeatureChannel
}

public enum MouseDevice {
    /// Synchronous. Call on a worker queue, never on a UI thread.
    public static func read() -> Result<Battery, ReadError> {
        #if os(macOS)
            return read(using: MacUSB())
        #elseif os(Windows)
            return WindowsUSB.read()
        #elseif os(Linux)
            do {
                return read(using: try LinuxUSB())
            } catch {
                return .failure(error)
            }
        #else
            #error("No USB transport for this platform")
        #endif
    }

    static func read(using bus: some USBDiscovery) -> Result<Battery, ReadError> {
        var failure: ReadError = .disconnected
        for candidate in MouseCatalog.candidates {
            let endpoint = candidate.endpoint
            do {
                for device in try bus.devices(for: endpoint) {
                    do {
                        let channel = try bus.open(device, for: endpoint)
                        return .success(try candidate.read(using: channel))
                    } catch {
                        failure = error
                    }
                }
            } catch {
                failure = error
            }
        }
        return .failure(failure)
    }
}
