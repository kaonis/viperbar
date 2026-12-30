import Foundation
import IOKit
import USBTransport

public enum MouseDevice {
    static func match(_ endpoint: USBEndpoint) -> CFDictionary {
        let match = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary
        match[kIOPropertyMatchKey] = ["idVendor": Int(endpoint.vendor), "idProduct": Int(endpoint.product)]
        return match
    }

    /// Synchronous. Call on a worker queue, never on a UI thread.
    public static func read() -> Result<Battery, ReadError> {
        var error: ReadError = .disconnected
        // The cable takes priority when the receiver is also plugged in.
        for candidate in MouseCatalog.candidates {
            var iterator: io_iterator_t = 0
            guard
                IOServiceGetMatchingServices(
                    kIOMainPortDefault, match(candidate.endpoint), &iterator
                ) == KERN_SUCCESS
            else {
                error = .unavailable
                continue
            }
            defer { IOObjectRelease(iterator) }
            while case let service = IOIteratorNext(iterator), service != 0 {
                defer { IOObjectRelease(service) }
                guard let channel = USBChannel(service: service, interface: candidate.endpoint.interface)
                else {
                    error = .unavailable
                    continue
                }
                do {
                    return .success(try candidate.read(using: channel))
                } catch let failure {
                    error = failure
                }
            }
        }
        return .failure(error)
    }
}

private final class USBChannel: FeatureChannel {
    private let handle: OpaquePointer
    private let interface: UInt8

    init?(service: io_service_t, interface: UInt8) {
        guard let handle = viper_connect(service) else { return nil }
        self.handle = handle
        self.interface = interface
    }

    deinit { viper_disconnect(handle) }

    func exchange(reportID: UInt8, query: [UInt8]?, responseSize: Int, delayMS: UInt16)
        throws(ReadError) -> [UInt8]
    {
        let request = query ?? []
        guard (1...1024).contains(responseSize), request.count <= 1024, delayMS <= 500 else {
            throw .invalidReply
        }
        var reply = [UInt8](repeating: 0, count: responseSize)
        guard
            viper_exchange(
                handle, interface, reportID, request, UInt16(request.count),
                &reply, UInt16(responseSize), delayMS) == 0
        else {
            throw .unavailable
        }
        return reply
    }
}
