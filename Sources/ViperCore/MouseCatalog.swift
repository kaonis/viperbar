/// Register each verified model once. The reader and hot-plug observer both
/// use these endpoints. Unknown devices never receive a feature request.
enum MouseCatalog {
    static let profiles: [MouseProfile] = [
        .viperV4Pro
    ]

    static let candidates = orderedCandidates(in: profiles)

    static func orderedCandidates(in profiles: [MouseProfile]) -> [Candidate] {
        let all = profiles.flatMap { profile in
            profile.endpoints.map { Candidate(identity: profile.identity, endpoint: $0) }
        }
        // Never guess which protocol to use for a shared receiver ID.
        let groups = Dictionary(grouping: all, by: { $0.endpoint.id })
        let unique = all.filter { groups[$0.endpoint.id]?.count == 1 }
        return unique.filter { $0.endpoint.connection == .wired }
            + unique.filter { $0.endpoint.connection == .wireless }
    }
}

public struct MouseIdentity: Sendable, Equatable {
    public let id: String
    public let brand: String
    public let name: String
}

struct MouseProfile: Sendable {
    let identity: MouseIdentity
    let endpoints: [USBEndpoint]
}

struct USBEndpoint: Sendable {
    struct ID: Hashable, Sendable {
        let vendor: UInt16
        let product: UInt16
    }

    let vendor: UInt16
    let product: UInt16
    let connection: Connection
    let label: String
    let interface: UInt8
    let driver: any BatteryDriver

    var id: ID { ID(vendor: vendor, product: product) }
}

struct Candidate: Sendable {
    let identity: MouseIdentity
    let endpoint: USBEndpoint

    func read(using channel: any FeatureChannel) throws(ReadError) -> Battery {
        let value = try endpoint.driver.read(using: channel)
        return Battery(
            connection: endpoint.connection, rawLevel: value.level, charging: value.charging,
            model: identity, link: endpoint.label)
    }
}

/// Drivers normalize their level to 0...255. A missing charging flag is unknown.
struct BatteryValue: Sendable, Equatable {
    let level: UInt8
    let charging: Bool?
}

protocol BatteryDriver: Sendable {
    func read(using channel: any FeatureChannel) throws(ReadError) -> BatteryValue
}

/// One exchange on the matched USB interface. Passing nil performs Get_Report
/// only. Tests substitute a scripted channel and never need physical hardware.
protocol FeatureChannel {
    func exchange(reportID: UInt8, query: [UInt8]?, responseSize: Int, delayMS: UInt16)
        throws(ReadError) -> [UInt8]
}

enum FeatureLimits {
    static func validate(query: [UInt8]?, responseSize: Int, delayMS: UInt16) throws(ReadError) {
        guard (1...1024).contains(responseSize), (query?.count ?? 0) <= 1024, delayMS <= 500 else {
            throw .invalidReply
        }
    }
}
