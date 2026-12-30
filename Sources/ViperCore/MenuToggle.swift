/// NSMenu tracks synchronously. A second status click can arrive inside that
/// tracking loop, or be forwarded by the system just after dismissal.
public struct MenuToggle {
    public enum Action: Equatable { case open, close, ignore }
    private var tracking = false
    private var closedAt: Double?

    public init() {}

    public mutating func click(at uptime: Double) -> Action {
        if tracking { return .close }
        if let closedAt, uptime - closedAt < 0.18 { return .ignore }
        tracking = true
        return .open
    }

    public mutating func dismissed(at uptime: Double) {
        tracking = false
        closedAt = uptime
    }
}
