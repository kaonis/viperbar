#if os(Linux)
    import Foundation
    import Testing

    @testable import ViperCore

    /// Real symlinks and text attributes in a private directory. Never create or open a device node.
    private final class FakeSysfs {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        var hidraw: URL { root.appendingPathComponent("class/hidraw") }

        init() throws {
            try FileManager.default.createDirectory(at: hidraw, withIntermediateDirectories: true)
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        @discardableResult
        func add(
            _ name: String, vendor: String = "1532", product: String = "00e5",
            interface: String = "03", numbers: String = "241:5"
        ) throws -> URL {
            let usb = root.appendingPathComponent("devices/usb1/" + UUID().uuidString)
            let port = usb.appendingPathComponent("1-2:1.3")
            let node = port.appendingPathComponent("0003:1532:00E5.0023/hidraw/" + name)
            let entry = hidraw.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: node, withIntermediateDirectories: true)
            for (dir, key, value) in [
                (usb, "idVendor", vendor), (usb, "idProduct", product),
                (port, "bInterfaceNumber", interface), (node, "dev", numbers),
            ] {
                try (value + "\n").write(
                    to: dir.appendingPathComponent(key), atomically: true, encoding: .utf8)
            }
            try FileManager.default.createSymbolicLink(at: entry, withDestinationURL: node)
            return entry
        }
    }

    @Test func selectsOnlyTheRegisteredUSBInterface() throws {
        let fs = try FakeSysfs()
        try fs.add("hidraw0", interface: "02")
        try fs.add("hidraw1", product: "0020")
        try fs.add("hidraw2", vendor: "1234")
        try fs.add("hidraw3", product: "00E6", numbers: "241:3")
        try fs.add("hidraw4", product: "00e5", numbers: "241:4")
        let discovery = try LinuxUSB(directory: fs.hidraw)
        let endpoints = MouseProfile.viperV4Pro.endpoints
        let wired = discovery.devices(for: endpoints[0])
        let receiver = discovery.devices(for: endpoints[1])
        #expect(wired.map(\.name) == ["hidraw4"])
        #expect(receiver.map(\.name) == ["hidraw3"])
        #expect(receiver.first?.major == 241)
        #expect(receiver.first?.minor == 3)
        let wrong = try #require(receiver.first)
        #expect(throws: ReadError.unavailable) { try discovery.open(wrong, for: endpoints[0]) }
    }

    @Test func malformedAndDisappearingEntriesAreIgnored() throws {
        let fs = try FakeSysfs()
        try fs.add("hidraw")
        try fs.add("hidraw-1")
        try fs.add("hidraw1", vendor: "xyz")
        try fs.add("hidraw2", interface: "100")
        try fs.add("hidraw3", numbers: "241::3")
        try fs.add("hidraw4", product: "100e5")
        let stale = try fs.add("hidraw5")
        try FileManager.default.removeItem(at: stale.resolvingSymlinksInPath())
        let discovery = try LinuxUSB(directory: fs.hidraw)
        #expect(discovery.nodes.isEmpty)
        #expect(MouseDevice.read(using: discovery) == .failure(.disconnected))
    }

    @Test func reusedHidrawNumberDoesNotKeepItsOldIdentity() throws {
        let fs = try FakeSysfs()
        let entry = try fs.add("hidraw3")
        let first = try #require(HIDNode(entry))
        try FileManager.default.removeItem(at: entry)
        try fs.add("hidraw3", interface: "00")
        let replacement = try #require(HIDNode(entry))
        #expect(first != replacement)
        #expect(first.interface == 3)
        #expect(replacement.interface == 0)
    }

    @Test func missingHidrawClassActsLikeAnEmptyBus() throws {
        let fs = try FakeSysfs()
        let discovery = try LinuxUSB(directory: fs.root.appendingPathComponent("missing"))
        #expect(discovery.nodes.isEmpty)
    }
#endif
