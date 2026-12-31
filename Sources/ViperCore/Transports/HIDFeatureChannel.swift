#if canImport(Musl)
    import Musl
#elseif os(Linux)
    import Glibc
#elseif os(Windows)
    import WindowsHID
#else
    import Foundation
#endif

/// HID APIs that include the report ID in byte zero, even for an unnumbered report.
/// A successful transfer returns the count including that prefix.
protocol HIDDevice {
    func setFeature(_ report: [UInt8]) throws(ReadError) -> Int
    func getFeature(_ report: inout [UInt8]) throws(ReadError) -> Int
}

struct HIDFeatureChannel: FeatureChannel {
    let device: any HIDDevice

    func exchange(reportID: UInt8, query: [UInt8]?, responseSize: Int, delayMS: UInt16)
        throws(ReadError) -> [UInt8]
    {
        try FeatureLimits.validate(query: query, responseSize: responseSize, delayMS: delayMS)
        if let query, !query.isEmpty {
            let request = [reportID] + query
            guard try device.setFeature(request) == request.count else { throw .invalidReply }
        }
        if delayMS > 0 {
            #if os(Linux)
                guard usleep(UInt32(delayMS) * 1000) == 0 else { throw .unavailable }
            #elseif os(Windows)
                viper_delay(delayMS)
            #else
                Thread.sleep(forTimeInterval: Double(delayMS) / 1000)
            #endif
        }
        var response = [UInt8](repeating: 0, count: responseSize + 1)
        response[0] = reportID
        let count = try device.getFeature(&response)
        guard count == responseSize + 1, response.count == count, response[0] == reportID else {
            throw .invalidReply
        }
        return Array(response.dropFirst())
    }
}
