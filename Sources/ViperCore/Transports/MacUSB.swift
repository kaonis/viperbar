#if os(macOS)
    import Foundation
    import IOKit
    import USBTransport

    struct MacUSB: USBDiscovery {
        final class Service {
            let handle: io_service_t
            init(_ handle: io_service_t) { self.handle = handle }
            deinit { IOObjectRelease(handle) }
        }

        static func match(_ endpoint: USBEndpoint) -> CFDictionary {
            let match = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary
            match[kIOPropertyMatchKey] = [
                "idVendor": Int(endpoint.vendor), "idProduct": Int(endpoint.product),
            ]
            return match
        }

        func devices(for endpoint: USBEndpoint) throws(ReadError) -> [Service] {
            var iterator: io_iterator_t = 0
            guard
                IOServiceGetMatchingServices(kIOMainPortDefault, Self.match(endpoint), &iterator)
                    == KERN_SUCCESS
            else { throw .unavailable }
            defer { IOObjectRelease(iterator) }
            var services: [Service] = []
            while case let service = IOIteratorNext(iterator), service != 0 {
                services.append(Service(service))
            }
            return services
        }

        func open(_ service: Service, for endpoint: USBEndpoint) throws(ReadError) -> any FeatureChannel {
            guard let channel = USBChannel(service: service.handle, interface: endpoint.interface) else {
                throw .unavailable
            }
            return channel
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
            try FeatureLimits.validate(query: query, responseSize: responseSize, delayMS: delayMS)
            let request = query ?? []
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
#endif
