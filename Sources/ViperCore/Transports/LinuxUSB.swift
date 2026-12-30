#if os(Linux)
    #if canImport(Musl)
        import FoundationEssentials
        import Musl
    #else
        import Foundation
    #endif
    import USBTransport

    /// One sysfs snapshot per read, even when the catalog contains several endpoints.
    struct LinuxUSB: USBDiscovery {
        let nodes: [HIDNode]

        init(directory: URL = URL(fileURLWithPath: "/sys/class/hidraw")) throws(ReadError) {
            do {
                let entries = try FileManager.default.contentsOfDirectory(atPath: directory.path)
                nodes = entries.sorted().compactMap { HIDNode(directory.appendingPathComponent($0)) }
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
                nodes = []  // The hidraw module may not be loaded.
            } catch let error as CocoaError where error.code == .fileReadNoPermission {
                throw .permissionDenied
            } catch {
                throw .unavailable
            }
        }

        func devices(for endpoint: USBEndpoint) -> [HIDNode] {
            nodes.filter { $0.id == endpoint.id && $0.interface == endpoint.interface }
        }

        func open(_ node: HIDNode, for endpoint: USBEndpoint) throws(ReadError) -> any FeatureChannel {
            guard node.id == endpoint.id, node.interface == endpoint.interface else { throw .unavailable }
            let device = try RawHID(node)
            // A USB switch can reuse the same /dev/hidrawN for a different interface mid-scan.
            guard HIDNode(node.entry) == node else { throw .unavailable }
            return HIDFeatureChannel(device: device)
        }
    }

    struct HIDNode: Equatable {
        let entry: URL
        let path: URL
        let name: String
        let id: USBEndpoint.ID
        let interface: UInt8
        let major: UInt32
        let minor: UInt32

        init?(_ entry: URL) {
            let name = entry.lastPathComponent
            let suffix = name.dropFirst("hidraw".count)
            guard name.hasPrefix("hidraw"), !suffix.isEmpty,
                suffix.utf8.allSatisfy({ (48...57).contains($0) })
            else { return nil }
            let path = entry.resolvingSymlinksInPath()
            guard path.lastPathComponent == name,
                let numbers = Self.attribute("dev", at: path)?.split(
                    separator: ":", omittingEmptySubsequences: false),
                numbers.count == 2, let major = UInt32(numbers[0]), let minor = UInt32(numbers[1])
            else { return nil }

            // Walk to the nearest USB interface. Do not rely on a fixed HID directory depth.
            var parent = path.deletingLastPathComponent()
            while !parent.path.isEmpty && parent.path != "/" {
                if let value = Self.attribute("bInterfaceNumber", at: parent) {
                    let usb = parent.deletingLastPathComponent()
                    guard let interface = UInt8(value, radix: 16),
                        let vendorText = Self.attribute("idVendor", at: usb),
                        let productText = Self.attribute("idProduct", at: usb),
                        let vendor = UInt16(vendorText, radix: 16),
                        let product = UInt16(productText, radix: 16)
                    else { return nil }
                    self.entry = entry
                    self.path = path
                    self.name = name
                    self.id = USBEndpoint.ID(vendor: vendor, product: product)
                    self.interface = interface
                    self.major = major
                    self.minor = minor
                    return
                }
                parent.deleteLastPathComponent()
            }
            return nil
        }

        private static func attribute(_ name: String, at directory: URL) -> String? {
            let url = directory.appendingPathComponent(name)
            guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
            return raw.hasSuffix("\n") ? String(raw.dropLast()) : raw
        }
    }

    private final class RawHID: HIDDevice {
        private let fd: Int32

        init(_ node: HIDNode) throws(ReadError) {
            fd = try Self.checked(
                viper_hid_open("/dev/" + node.name, node.major, node.minor, node.id.vendor, node.id.product))
        }

        deinit { viper_hid_close(fd) }

        func setFeature(_ report: [UInt8]) throws(ReadError) -> Int {
            Int(try Self.checked(viper_hid_set(fd, report, UInt16(report.count))))
        }

        func getFeature(_ report: inout [UInt8]) throws(ReadError) -> Int {
            let length = UInt16(report.count)
            return Int(try Self.checked(viper_hid_get(fd, &report, length)))
        }

        private static func checked(_ result: Int32) throws(ReadError) -> Int32 {
            switch result {
            case -EACCES, -EPERM: throw .permissionDenied
            case -EBUSY: throw .busy
            case ..<0: throw .unavailable
            default: return result
            }
        }
    }
#endif
