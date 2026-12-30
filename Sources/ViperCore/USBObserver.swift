#if os(macOS)
    import Foundation
    import IOKit

    /// Register for only registered USB IDs. Never subscribe to pointer motion,
    /// individual HID reports, keyboard events or unrelated USB devices.
    @MainActor
    public final class USBObserver {
        private let port: IONotificationPortRef
        private var iterators: [io_iterator_t] = []
        private let onChange: () -> Void

        public init?(onChange: @escaping () -> Void) {
            guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return nil }
            self.port = port
            self.onChange = onChange
            IONotificationPortSetDispatchQueue(port, .main)
            for candidate in MouseCatalog.candidates {
                for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
                    var iterator: io_iterator_t = 0
                    let result = IOServiceAddMatchingNotification(
                        port, event, MacUSB.match(candidate.endpoint),
                        { context, iterator in
                            guard let context else { return }
                            let observer = Unmanaged<USBObserver>.fromOpaque(context).takeUnretainedValue()
                            MainActor.assumeIsolated {
                                if observer.drain(iterator) { observer.onChange() }
                            }
                        },
                        Unmanaged.passUnretained(self).toOpaque(), &iterator)
                    guard result == KERN_SUCCESS else {
                        stop()
                        return nil
                    }
                    iterators.append(iterator)
                    // Draining arms the notification. The caller does one initial read.
                    _ = drain(iterator)
                }
            }
        }

        private func drain(_ iterator: io_iterator_t) -> Bool {
            var changed = false
            while case let service = IOIteratorNext(iterator), service != 0 {
                changed = true
                IOObjectRelease(service)
            }
            return changed
        }

        public func stop() {
            guard !stopped else { return }
            stopped = true
            IONotificationPortSetDispatchQueue(port, nil)
            for iterator in iterators { IOObjectRelease(iterator) }
            iterators.removeAll()
            IONotificationPortDestroy(port)
        }

        private var stopped = false
    }
#endif
