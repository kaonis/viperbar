import Foundation
import IOKit
import USBTransport

public enum ViperDevice {
    static func match(_ connection: Connection) -> CFDictionary {
        let match = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary
        match[kIOPropertyMatchKey] = ["idVendor": 0x1532, "idProduct": connection.productID]
        return match
    }

    /// Synchronous. Call on a worker queue, never on a UI thread.
    public static func read() -> Result<Battery, ReadError> {
        var error: ReadError = .disconnected
        // The cable takes priority when the receiver is also plugged in.
        for connection in Connection.allCases {
            var iterator: io_iterator_t = 0
            guard
                IOServiceGetMatchingServices(
                    kIOMainPortDefault, match(connection), &iterator
                ) == KERN_SUCCESS
            else {
                error = .unavailable
                continue
            }
            defer { IOObjectRelease(iterator) }
            while case let service = IOIteratorNext(iterator), service != 0 {
                defer { IOObjectRelease(service) }
                guard let handle = viper_connect(service) else {
                    error = .unavailable
                    continue
                }
                defer { viper_disconnect(handle) }
                let reader = BatteryReader { query throws(ReadError) in
                    var reply = [UInt8](repeating: 0, count: Query.size)
                    guard viper_exchange(handle, query.request, &reply) == 0 else {
                        throw .unavailable
                    }
                    return reply
                }
                do {
                    return .success(try reader.sample(connection))
                } catch let failure {
                    error = failure
                }
            }
        }
        return .failure(error)
    }
}
