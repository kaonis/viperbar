extension MouseProfile {
    static let viperV4Pro = MouseProfile(
        identity: MouseIdentity(id: "razer.viper-v4-pro", brand: "Razer", name: "Viper V4 Pro"),
        endpoints: [
            USBEndpoint(
                vendor: 0x1532, product: 0x00E5, connection: .wired, label: "USB",
                interface: 3, driver: RazerBattery(transaction: 0x1F)),
            USBEndpoint(
                vendor: 0x1532, product: 0x00E6, connection: .wireless, label: "HyperSpeed",
                interface: 3, driver: RazerBattery(transaction: 0x1F)),
        ]
    )
}
