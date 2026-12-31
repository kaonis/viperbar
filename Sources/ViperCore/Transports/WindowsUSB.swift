#if os(Windows)
    import WindowsHID

    struct WindowsUSB: USBDiscovery {
        // Ownership passes to the worker. On timeout it still owns the
        // connection, Swift buffers and mutex until synchronous I/O returns.
        private final class Sample {
            var result: Result<Battery, ReadError> = .failure(.unavailable)
        }

        static func read() -> Result<Battery, ReadError> {
            let sample = Sample()
            let status = viper_sample(
                { pointer, status in
                    let job = Unmanaged<Sample>.fromOpaque(pointer!).takeRetainedValue()
                    if status == VIPER_OK {
                        job.result = MouseDevice.read(using: WindowsUSB())
                    } else {
                        job.result = .failure(WindowsUSB.error(status))
                    }
                }, Unmanaged.passRetained(sample).toOpaque())
            guard status == VIPER_OK else { return .failure(error(status)) }
            return sample.result
        }

        static func error(_ status: Int32) -> ReadError {
            switch Int(status) {
            case VIPER_DENIED: .permissionDenied
            case VIPER_BUSY: .busy
            case VIPER_INVALID: .invalidReply
            default: .unavailable
            }
        }

        func devices(for endpoint: USBEndpoint) throws(ReadError) -> [Collection] {
            var handle: OpaquePointer?
            let status = viper_find(endpoint.vendor, endpoint.product, endpoint.interface, &handle)
            if status == VIPER_ABSENT { return [] }
            guard status == VIPER_OK, let handle else { throw Self.error(status) }
            return [Collection(handle, endpoint)]
        }

        func open(_ device: Collection, for endpoint: USBEndpoint) throws(ReadError) -> any FeatureChannel {
            guard device.endpoint.id == endpoint.id, device.endpoint.interface == endpoint.interface else {
                throw .unavailable
            }
            return HIDFeatureChannel(device: device)
        }

        final class Collection: HIDDevice {
            private let handle: OpaquePointer
            let endpoint: USBEndpoint

            init(_ handle: OpaquePointer, _ endpoint: USBEndpoint) {
                self.handle = handle
                self.endpoint = endpoint
            }

            deinit { viper_close(handle) }

            func setFeature(_ report: [UInt8]) throws(ReadError) -> Int {
                guard report.count == RazerQuery.size + 1,
                    [RazerQuery.level, .charging].contains(where: {
                        report == [0] + $0.request(transaction: 0x1F)
                    })
                else { throw .invalidReply }
                return try checked(viper_set(handle, report, UInt16(report.count)))
            }

            func getFeature(_ report: inout [UInt8]) throws(ReadError) -> Int {
                guard report.count == RazerQuery.size + 1 else { throw .invalidReply }
                let length = UInt16(report.count)
                return try checked(viper_get(handle, &report, length))
            }

            private func checked(_ result: Int32) throws(ReadError) -> Int {
                guard result >= 0 else { throw WindowsUSB.error(-result) }
                return Int(result)
            }
        }
    }
#endif
